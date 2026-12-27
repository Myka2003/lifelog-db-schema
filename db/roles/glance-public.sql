-- Explicit one-time administrator operation, not an automatic schema migration.
-- psql -X -v ON_ERROR_STOP=1 -f ... ; pipe one cryptographically random 64-hex line via stdin over verified TLS.
-- Neon requires a plaintext password value (not psql's pre-hashed verifier). Use COPY to avoid credentials in SQL text, history or command arguments.
-- Fail closed on existing role instead of broadening or rotating its permissions.
BEGIN;
SET LOCAL lock_timeout = '2s';
SET LOCAL statement_timeout = '8s';
CREATE ROLE glance_public NOLOGIN NOINHERIT NOCREATEDB NOCREATEROLE CONNECTION LIMIT 10;
ALTER ROLE glance_public SET statement_timeout = '3800ms';
ALTER ROLE glance_public SET default_transaction_read_only = on;
ALTER ROLE glance_public SET idle_in_transaction_session_timeout = '10s';
GRANT CONNECT ON DATABASE neondb TO glance_public;
GRANT USAGE ON SCHEMA core, media, serving TO glance_public;
GRANT SELECT (id, title, original_title, release_date, creator, platform, url) ON core.entity TO glance_public;
GRANT SELECT (doulist_id, doulist_title, entity_id, medium, rank) ON core.ranking TO glance_public;
GRANT SELECT (id, subject_id, medium, consumed_at, local_date, deleted_at) ON media.consume TO glance_public;
GRANT SELECT (consume_id, rating, comment) ON media.review TO glance_public;
GRANT SELECT (entity_id, cover_url) ON serving.work_cover TO glance_public;
DO $$
BEGIN
  IF EXISTS (
    SELECT FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname IN ('raw','activity','geo') AND c.relkind IN ('r','p','v','m','f')
    AND has_any_column_privilege('glance_public', c.oid, 'SELECT')
  ) OR has_any_column_privilege('glance_public','core.observation','SELECT') THEN
    RAISE EXCEPTION 'unexpected private grant';
  END IF;
END $$;
CREATE TEMP TABLE _glance_initial_secret(value text NOT NULL) ON COMMIT DROP;
\copy _glance_initial_secret FROM pstdin
DO $$
DECLARE secret text;
BEGIN
  SELECT value INTO STRICT secret FROM pg_temp._glance_initial_secret;
  IF secret !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'invalid generated password format'; END IF;
  EXECUTE format('ALTER ROLE glance_public LOGIN PASSWORD %L',secret);
EXCEPTION WHEN OTHERS THEN
  RAISE EXCEPTION 'role configuration failed: %',SQLSTATE;
END $$;
COMMIT;
