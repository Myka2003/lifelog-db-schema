-- GitHub owned.v1: only reviewed repositories. Roles and public projections are separate releases.
BEGIN;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='15s';
CREATE SCHEMA IF NOT EXISTS engineering;
REVOKE ALL ON SCHEMA engineering FROM PUBLIC;
CREATE TABLE IF NOT EXISTS engineering.account (
  source text NOT NULL, account_id text NOT NULL,
  public_days boolean NOT NULL DEFAULT false,
  captured_at timestamptz, fetched_at timestamptz,
  PRIMARY KEY(source,account_id)
);
-- One profile at a time: never silently combine people in a public chart.
CREATE UNIQUE INDEX IF NOT EXISTS public_activity_profile ON engineering.account(source) WHERE public_days;
CREATE TABLE IF NOT EXISTS engineering.repository (
  source text NOT NULL, account_id text NOT NULL, repository_id text NOT NULL,
  approved boolean NOT NULL DEFAULT false,
  is_private boolean,
  raw_event_id bigint REFERENCES raw.external_event(id),
  PRIMARY KEY(source,repository_id),
  FOREIGN KEY(source,account_id) REFERENCES engineering.account(source,account_id)
);
-- Projects have their own identity, including hardware or projects without a repository.
CREATE TABLE IF NOT EXISTS engineering.project (
  id text PRIMARY KEY, title text NOT NULL, entity_id text UNIQUE REFERENCES core.entity(id)
);
CREATE TABLE IF NOT EXISTS engineering.project_repository (
  project_id text NOT NULL REFERENCES engineering.project(id), source text NOT NULL, repository_id text NOT NULL,
  PRIMARY KEY(project_id,source,repository_id),
  FOREIGN KEY(source,repository_id) REFERENCES engineering.repository(source,repository_id)
);
-- Sparse immutable facts for each distinct repository snapshot. Only the current FK is served.
CREATE TABLE IF NOT EXISTS engineering.contribution_day (
  raw_event_id bigint NOT NULL REFERENCES raw.external_event(id),
  local_date date NOT NULL,
  kind text NOT NULL CHECK(kind IN ('commit','issue','pr','review','repository')),
  contribution_count integer NOT NULL CHECK(contribution_count>0),
  PRIMARY KEY(raw_event_id,local_date,kind)
);
REVOKE ALL ON ALL TABLES IN SCHEMA engineering FROM PUBLIC;

CREATE OR REPLACE FUNCTION engineering.ingest_github(doc jsonb) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,pg_temp AS $$
DECLARE
  who text := doc->>'owner';
  started timestamptz := (doc->>'started')::timestamptz;
  previous timestamptz;
  approved_ids text[];
  repo jsonb;
  rid text;
  ext text;
  digest text;
  raw_id bigint;
BEGIN
  SELECT captured_at INTO previous FROM engineering.account
    WHERE source='github' AND account_id=who FOR UPDATE;
  IF NOT FOUND OR started IS NULL OR NOT isfinite(started) OR started < previous
      OR started > clock_timestamp()+interval '2 minutes' OR jsonb_typeof(doc->'repos') IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'unregistered, invalid or stale capture';
  END IF;
  SELECT array_agg(repository_id ORDER BY repository_id) INTO approved_ids
    FROM engineering.repository WHERE source='github' AND account_id=who AND approved;
  IF approved_ids IS NULL OR approved_ids IS DISTINCT FROM
      (SELECT array_agg(x->>'id' ORDER BY x->>'id') FROM jsonb_array_elements(doc->'repos') x) THEN
    RAISE EXCEPTION 'incomplete or unapproved repository set';
  END IF;
  FOR repo IN SELECT value FROM jsonb_array_elements(doc->'repos') LOOP
    rid := repo->>'id';
    IF jsonb_typeof(repo->'private') IS DISTINCT FROM 'boolean' OR repo - ARRAY['id','private','events'] <> '{}'::jsonb
        OR jsonb_typeof(repo->'events') IS DISTINCT FROM 'array' THEN RAISE EXCEPTION 'bad repository'; END IF;
    ext := who || '/' || rid;
    digest := encode(sha256(convert_to(repo::text,'UTF8')),'hex');
    INSERT INTO raw.external_event(source,kind,external_id,content_hash,payload)
      VALUES('github','owned.v1',ext,digest,repo)
      ON CONFLICT (source,kind,external_id,content_hash) DO NOTHING RETURNING id INTO raw_id;
    IF raw_id IS NULL THEN
      SELECT id INTO STRICT raw_id FROM raw.external_event WHERE source='github' AND kind='owned.v1'
        AND external_id=ext AND content_hash=digest;
    ELSE
      IF (SELECT count(*) FROM jsonb_array_elements(repo->'events') e WHERE e->>'kind'='repository')<>1
        OR EXISTS (SELECT FROM jsonb_array_elements(repo->'events') e WHERE
          e - ARRAY['kind','id','at'] <> '{}'::jsonb OR coalesce(e->>'id','')=''
          OR coalesce(e->>'kind','') NOT IN ('commit','issue','pr','review','repository')
          OR (e->>'kind'='repository' AND e->>'id'<>rid)
          OR coalesce(e->>'at','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:.]+Z$'
          OR (e->>'at')::timestamptz < '1970-01-01T00:00:00Z')
        OR EXISTS (SELECT FROM jsonb_array_elements(repo->'events') e GROUP BY e->>'kind',e->>'id' HAVING count(*)>1)
      THEN RAISE EXCEPTION 'invalid GitHub facts'; END IF;
      INSERT INTO engineering.contribution_day(raw_event_id,local_date,kind,contribution_count)
        SELECT raw_id, ((e->>'at')::timestamptz AT TIME ZONE 'Asia/Shanghai')::date, e->>'kind', count(*)::integer
        FROM jsonb_array_elements(repo->'events') e GROUP BY 2,3;
    END IF;
    UPDATE engineering.repository SET raw_event_id=raw_id, is_private=(repo->>'private')::boolean
      WHERE source='github' AND repository_id=rid AND account_id=who AND approved AND raw_event_id IS DISTINCT FROM raw_id;
  END LOOP;
  UPDATE engineering.account SET captured_at=started, fetched_at=clock_timestamp()
    WHERE source='github' AND account_id=who;
  RETURN cardinality(approved_ids);
END $$;
REVOKE ALL ON FUNCTION engineering.ingest_github(jsonb) FROM PUBLIC;
COMMIT;
