-- Local dev runtime login: the service connects as say_api, a member of
-- say_app (grants in migration 004); migrations run as the schema owner, say.
CREATE ROLE say_app NOLOGIN;
CREATE ROLE say_api LOGIN PASSWORD 'say-api-dev-password' IN ROLE say_app;
