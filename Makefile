SLANGC ?= slangc
ZOKOR ?= zokor
DEV_COMPOSE ?= docker compose
COMPOSE ?= docker compose -f docker-compose.test.yml
TEST_DATABASE_URL ?= postgres://say:say-test-only@127.0.0.1:55432/say_test?sslmode=disable
TEST_APP_DATABASE_URL ?= postgresql://say_api:say-api-test-only@127.0.0.1:55432/say_test?sslmode=disable
TEST_REDIS_URL ?= redis://127.0.0.1:56379

.PHONY: env up down reset-db setup dev start test test-stream test-integration test-stack build run check load migrate seed

# Local development stack (Postgres 16 with say/say_api roles + Redis 7).
env:
	@if [ ! -f .env ]; then cp .env.example .env && echo "created .env from .env.example"; else echo ".env already exists"; fi

up:
	$(DEV_COMPOSE) up -d --wait

down:
	$(DEV_COMPOSE) down

reset-db:
	$(DEV_COMPOSE) down -v
	$(MAKE) up
	$(MAKE) migrate

# One-command local bootstrap: create .env, fetch Slang deps, start DB+Redis, run migrations.
setup: env
	$(SLANGC) get
	$(MAKE) up
	$(MAKE) migrate

# Fast local dev loops (SLANG_DEV=1 with live build progress).
dev:
	$(ZOKOR) watch

start:
	$(ZOKOR) start

# Every package with tests, found rather than listed, so a new one is
# never left out. Without TEST_DATABASE_URL/TEST_REDIS_URL the Postgres
# and Redis tests skip; `make test-integration` runs them.
test:
	@set -e; for d in $$(find src -name '*_test.sl' | xargs -n1 dirname | sort -u); do \
		$(SLANGC) test $$d; \
	done
	$(MAKE) test-stream

test-stream:
	npm --prefix packages/say-stream test

test-stack:
	$(COMPOSE) up -d --wait

# The same suite against a throwaway Postgres 16 and Redis 7.
test-integration: test-stack
	TEST_DATABASE_URL='$(TEST_DATABASE_URL)' TEST_APP_DATABASE_URL='$(TEST_APP_DATABASE_URL)' \
	TEST_REDIS_URL='$(TEST_REDIS_URL)' $(MAKE) test

# Migrations run as the schema owner (MIGRATE_DATABASE_URL); the service
# connects as a member of say_app (DATABASE_URL), which cannot rewrite the
# journal. Reads MIGRATE_DATABASE_URL from .env safely (without sourcing)
# when not already set in the environment.
migrate:
	@set -eu; \
	url="$${MIGRATE_DATABASE_URL:-}"; \
	if [ -z "$$url" ] && [ -f .env ]; then \
		url="$$(sed -n 's/^MIGRATE_DATABASE_URL=//p' .env | tail -1 | tr -d '"' | tr -d "'")"; \
	fi; \
	if [ -z "$$url" ]; then \
		echo "error: MIGRATE_DATABASE_URL is not set (run 'make env' or export MIGRATE_DATABASE_URL)" >&2; \
		exit 1; \
	fi; \
	DATABASE_URL="$$url" $(ZOKOR) migrate migrations

build:
	mkdir -p bin
	$(SLANGC) src/main.sl -o bin/say

run: build
	./bin/say

# 500 concurrent logins against a running server, with a probe on an
# unrelated endpoint; see loadtest/README.md.
load:
	sh loadtest/run.sh

# Sample markets through the admin API; see tools/seed/README.md.
seed:
	node tools/seed/seed-markets.mjs

# The layering, SQL, config and auth rules in AGENTS.md, then tests.
check:
	$(ZOKOR) check
	$(MAKE) test build

GO ?= go
EXCHANGE_FUZZ_COMMANDS ?= 1000000
EXCHANGE_SEED ?= 874392

.PHONY: exchange-tools test-exchange test-exchange-smoke bench-exchange

exchange-tools:
	mkdir -p bin
	$(SLANGC) tools/core/main.sl -o bin/core-driver
	$(SLANGC) tools/core/parallel/main.sl -o bin/core-parallel
	$(GO) -C bench/go-ref build -o ../../bin/go-ref .

test-exchange-smoke: exchange-tools
	$(SLANGC) test src/exchange/domain
	$(SLANGC) test src/exchange/service
	python3 -m unittest discover -s tools/oracle -v
	$(GO) -C bench/go-ref test ./...
	python3 tools/oracle/differential.py --binary bin/core-driver --commands 10000

test-exchange: test-exchange-smoke
	python3 tools/oracle/exhaustive.py --binary bin/core-parallel --alphabet reduced --depth 4
	python3 tools/oracle/parallel.py --binary bin/core-parallel --commands $(EXCHANGE_FUZZ_COMMANDS) --seed $(EXCHANGE_SEED) --trace-length 10000

bench-exchange:
	python3 bench/run.py --go $(GO)

RUNTIME_PYTHON ?= python3
RUNTIME_COMMANDS ?= 100000

.PHONY: runtime-tools test-runtime test-runtime-differential bench-runtime

runtime-tools: build
	$(SLANGC) tools/runtime/fixture/main.sl -o bin/runtime-fixture

test-runtime: runtime-tools test-stack
	$(RUNTIME_PYTHON) tools/runtime/acceptance.py

test-runtime-differential: runtime-tools test-stack
	$(RUNTIME_PYTHON) tools/runtime/differential.py --commands $(RUNTIME_COMMANDS)

bench-runtime: runtime-tools test-stack
	$(RUNTIME_PYTHON) tools/runtime/load.py

.PHONY: bot-tools test-sim

bot-tools:
	mkdir -p bin
	$(SLANGC) apps/say-bots/main.sl -o bin/say-bots
	$(SLANGC) tools/sim/main.sl -o bin/sim

test-sim: bot-tools
	./bin/sim
