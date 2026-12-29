-- One time only. Use psql -X -v ON_ERROR_STOP=1 -f ... < protected-64-hex-line
BEGIN;
SET LOCAL lock_timeout='3s';
CREATE ROLE engineering_ingest NOLOGIN NOINHERIT NOCREATEDB NOCREATEROLE CONNECTION LIMIT 2;
ALTER ROLE engineering_ingest SET statement_timeout='12s';
ALTER ROLE engineering_ingest SET idle_in_transaction_session_timeout='15s';
GRANT CONNECT,TEMP ON DATABASE neondb TO engineering_ingest;
GRANT USAGE ON SCHEMA engineering TO engineering_ingest;
GRANT EXECUTE ON FUNCTION engineering.ingest_github(jsonb) TO engineering_ingest;
DO $$
BEGIN
  IF EXISTS(SELECT FROM pg_class c JOIN pg_namespace n ON c.relnamespace=n.oid
    WHERE n.nspname IN ('raw','engineering','media','core','activity','geo','serving')
      AND c.relkind IN ('r','v','p','m','f')
      AND has_any_column_privilege('engineering_ingest',c.oid,'SELECT,INSERT,UPDATE,REFERENCES')) THEN
    RAISE EXCEPTION 'unexpected role access';
  END IF;
END $$;
CREATE TEMP TABLE _eng_secret(value text NOT NULL) ON COMMIT DROP;
\copy _eng_secret FROM pstdin
DO $$
DECLARE secret text;
BEGIN
  SELECT value INTO STRICT secret FROM pg_temp._eng_secret;
  IF secret !~ '^[0-9a-f]{64}$' THEN RAISE EXCEPTION 'invalid password format'; END IF;
  EXECUTE format('ALTER ROLE engineering_ingest LOGIN PASSWORD %L',secret);
EXCEPTION WHEN OTHERS THEN RAISE EXCEPTION 'role setup failed: %',SQLSTATE;
END $$;
COMMIT;
