# say

A prediction exchange service built with [slang](https://github.com/dolphlabs/slang) and [zokor](https://github.com/dolphlabs/zokor).

See [`AGENTS.md`](AGENTS.md) for architecture rules, package layout, and coding conventions.

---

## Quick Start for AI Agents

Assuming `slangc` (`0.3.3`), `zokor`, `node`/`npm`, and Docker are installed:

```sh
slangc --version && zokor version
slangc get
cp .env.example .env
docker compose -f docker-compose.test.yml up -d --wait
MIGRATE_DATABASE_URL="postgres://say:say-test-only@127.0.0.1:55432/say_test?sslmode=disable" make migrate
make check && make test-integration
```

---

## 1. Prerequisites & Installing `slang` (`v0.3.3`)

### System dependencies

`slangc` compiles Slang to C and invokes your system C compiler, linking against OpenSSL and compression libraries.

**macOS (Homebrew):**

```sh
brew install openssl zstd brotli lz4 pkg-config
```

**Ubuntu / Debian:**

```sh
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  build-essential pkg-config libssl-dev libsqlite3-dev \
  zlib1g-dev libzstd-dev libbrotli-dev liblz4-dev
```

**Additional tools (for tests & frontend):**

- **Docker & Docker Compose** — throwaway Postgres 16 + Redis 7 stack (`make test-integration`)
- **Node.js & npm** — `packages/say-stream` tests (run by `make test`), `make seed`, and `apps/web`
- **Go & Python 3** — optional, only needed for `make test-exchange-smoke`, `make test-exchange`, and `make test-runtime`

### Install `slang` (`v0.3.3`)

**Option A — Prebuilt release tarball:**

Download the `v0.3.3` archive for your OS/architecture (Linux `x86_64`/`arm64`, macOS `arm64`/`x86_64`) from [dolphlabs/slang releases](https://github.com/dolphlabs/slang/releases/tag/v0.3.3), unpack it, and add its `bin/` directory to your `PATH`.

**Option B — Build and install from source:**

```sh
git clone --branch v0.3.3 --depth 1 https://github.com/dolphlabs/slang.git
cd slang

# macOS (Apple Silicon Homebrew prefix):
make PREFIX=/opt/homebrew install

# Linux (installs to /usr/local by default; use PREFIX=~/.local for user-local):
sudo make install
```

> On Linux with GCC 14+, if strict pointer checks fail, build with:
> `sudo make install CC="cc -Wno-error=incompatible-pointer-types"`

Verify the installation:

```sh
slangc --version
# expected: slangc 0.3.3
```

---

## 2. Installing `zokor` CLI

[`dolphlabs/zokor_cli`](https://github.com/dolphlabs/zokor_cli) provides `zokor check` (architecture & SQL linter) and `zokor migrate` (SQL migration runner).

**Quick install (requires `slangc`, `git`, `make`):**

```sh
curl -fsSL https://raw.githubusercontent.com/dolphlabs/zokor_cli/main/install.sh | sh
```

This installs `~/.local/bin/zokor` (set `PREFIX=/opt/homebrew` to install into Homebrew's bin directory, or ensure `~/.local/bin` is on your `PATH`).

**Or build from source:**

```sh
git clone https://github.com/dolphlabs/zokor_cli.git
cd zokor_cli
make install PREFIX=/opt/homebrew   # or PREFIX=~/.local / sudo make install
```

Verify:

```sh
zokor version
```

---

## 3. Fetching Slang Packages

From the `say` repository root, fetch all pinned dependencies declared in [`slang.project`](slang.project):

```sh
slangc get
```

Pinned packages in `slang.project`:

| Package   | Tag      | Repository                                |
| --------- | -------- | ----------------------------------------- |
| `zokor`   | `v0.3.3` | `https://github.com/dolphlabs/zokor.git`  |
| `jwt`     | `v0.2.0` | `https://github.com/dolphlabs/jwt.git`    |
| `argon`   | `v0.1.0` | `https://github.com/dolphlabs/argon.git`  |
| `secrets` | `v0.1.0` | `https://github.com/dolphlabs/secrets.git`|
| `image`   | `v0.1.0` | `https://github.com/dolphlabs/image.git`  |
| `push`    | `v0.1.0` | `https://github.com/dolphlabs/push.git`   |
| `queue`   | `v0.1.1` | `https://github.com/dolphlabs/queue.git`  |

---

## 4. Local Postgres 16, Redis 7, `.env` & Migrations

### One-Command Setup (Recommended)

```sh
make setup   # creates .env, fetches deps, starts Postgres 16 + Redis 7, runs all migrations
make dev     # live-reload dev server (`zokor watch`) — or `make start` (`zokor start`)
```

What `make setup` runs under the hood:
- `make env` — copies [`.env.example`](.env.example) to `.env` if not present (pre-configured for `docker-compose.yml`).
- `slangc get` — fetches pinned Slang packages.
- `make up` — starts persistent dev Postgres 16 (`127.0.0.1:5432`, `say_dev`, schema owner `say` / runtime role `say_api` in `say_app` via [`docker/dev-initdb/01-roles.sql`](docker/dev-initdb/01-roles.sql)) and Redis 7 (`127.0.0.1:6379`) from [`docker-compose.yml`](docker-compose.yml).
- `make migrate` — automatically loads `MIGRATE_DATABASE_URL` from `.env` and applies all SQL migrations in `migrations/`.

Other handy targets:
- `make down` — stop the dev containers (preserves data).
- `make reset-db` — wipe dev volumes, recreate roles, and re-run all migrations cleanly.
- `make seed` — seed sample markets through the admin API (see `tools/seed/README.md`).

> For throwaway integration tests, `make test-integration` uses the separate ephemeral stack in [`docker-compose.test.yml`](docker-compose.test.yml) (ports `55432` / `56379`).

Key variables in `.env` (process environment variables always override `.env`; `ZOKOR_PROFILE` layers `.env.<profile>` on top, defaulting to `dev`):

- `DATABASE_URL` — runtime Postgres URL (connects as `say_api`, member of `say_app`, which cannot rewrite the ledger journal)
- `MIGRATE_DATABASE_URL` — schema-owner Postgres URL (`say`) used by `make migrate`
- `REDIS_URL` — Redis connection URL
- `OTP_SECRET` — HMAC key for one-time codes and outbox seal (32+ random bytes)
- `PORT` — HTTP listen port (default `8080`)
- `APP_URL` — frontend base URL for OAuth redirects (default `http://localhost:3000`)

---

## 5. Building, Running & Testing

| Command | Description |
| --- | --- |
| `make build` | Compiles `src/main.sl` to `bin/say` |
| `make run` | Builds and runs `./bin/say` (loads `.env`) |
| `make test` | Runs every `*_test.sl` package under `src/` plus `npm --prefix packages/say-stream test` (Postgres/Redis tests skip when `TEST_DATABASE_URL`/`TEST_REDIS_URL` are unset) |
| `make test-integration` | Starts the Docker Compose Postgres 16 + Redis 7 stack (`make test-stack`) and runs the full test suite against it |
| `make check` | Runs `zokor check`, `make test`, and `make build` (run before finishing any change) |
| `make bot-tools` | Builds `bin/say-bots` (`apps/say-bots/main.sl`) and `bin/sim` (`tools/sim/main.sl`) |
| `make test-exchange-smoke` | Builds exchange tools (`bin/core-driver`, `bin/core-parallel`, `bin/go-ref`), runs exchange domain/service tests, Python oracle tests, Go reference tests, and a 10,000-command differential fuzz run (requires Go + Python 3) |

Other useful targets in [`Makefile`](Makefile):

- `make seed` — seeds sample markets via the admin API (`node tools/seed/seed-markets.mjs`)
- `make test-sim` — builds and runs `./bin/sim`
- `make test-exchange` — full exhaustive + parallel fuzz suite
- `make test-runtime` — runtime acceptance suite against the Docker test stack
- `./bin/say admin ...` — operator CLI commands (roles, issuance policies)

---

## 6. Optional Production Configuration & Frontend

### Secret Manager (`SECRETS_PROVIDER`)

By default secrets are read from `.env` / environment (`SECRETS_PROVIDER=env`). In production, set `SECRETS_PROVIDER` to `vault`, `aws`, or `gcp` to override `OTP_SECRET`, `SENDBYTE_API_KEY`, `GOOGLE_CLIENT_SECRET`, `CLOUDINARY_API_SECRET`, `METRICS_TOKEN`, and push keys at startup:

- **HashiCorp Vault (`SECRETS_PROVIDER=vault`):** `VAULT_ADDR`, `VAULT_TOKEN`, `VAULT_MOUNT` (default `secret`), `VAULT_NAMESPACE`, `SECRETS_CACHE_TTL_SEC`
- **AWS Secrets Manager (`SECRETS_PROVIDER=aws`):** `AWS_REGION`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `SECRETS_CACHE_TTL_SEC`
- **GCP Secret Manager (`SECRETS_PROVIDER=gcp`):** `GCP_SERVICE_ACCOUNT_JSON`, `SECRETS_CACHE_TTL_SEC`

### Push Notifications

All push channels are optional and disabled until configured:

- **APNs (iOS):** `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_BUNDLE_ID`, `APNS_PRIVATE_KEY_PEM`, `APNS_SANDBOX` (`true`/`false`)
- **FCM v1 (Android):** `FCM_SERVICE_ACCOUNT_JSON`
- **Web Push (VAPID):** `VAPID_SUBJECT`, `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY`

### Other Optional Services

- **Email (SendByte):** set `SENDBYTE_API_KEY` (and optionally `SENDBYTE_URL`, `EMAIL_FROM`). Without it, `dev`/`test` profiles fall back to `console` and print verification codes.
- **Google Sign-In:** `GOOGLE_CLIENT_ID`, `GOOGLE_CLIENT_SECRET`, `GOOGLE_REDIRECT_URI`
- **Profile Avatars (Cloudinary):** `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET`
- **Metrics & TLS:** `METRICS_TOKEN` (serves Prometheus text at `/metrics`), `TRUSTED_PROXIES`, `TLS_CERT_FILE`, `TLS_KEY_FILE`

See [`.env.example`](.env.example) for the complete list of settings and defaults.

### Web Frontend (`apps/web`)

The React + Vite + TypeScript frontend lives in `apps/web/`:

```sh
cd apps/web
npm install
npm run dev        # local Vite dev server
npm run typecheck  # tsc -b
npm run build      # production bundle
npm test           # node unit tests
npm run test:ui    # vitest jsdom UI tests
```
