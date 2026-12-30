-- Aggregate-only profile. The additional repository list and its event IDs never leave the collector.
BEGIN;
SET LOCAL lock_timeout='3s';
ALTER TABLE engineering.account ADD COLUMN IF NOT EXISTS profile_event_id bigint REFERENCES raw.external_event(id);
CREATE OR REPLACE FUNCTION engineering.ingest_profile(doc jsonb) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,pg_temp AS $$
DECLARE who text:=doc->>'owner'; started timestamptz:=(doc->>'started')::timestamptz;
  previous bigint; current_id bigint; legacy_count int; digest text; profile jsonb;
BEGIN
 SELECT profile_event_id INTO STRICT previous FROM engineering.account WHERE source='github' AND account_id=who FOR UPDATE;
 IF jsonb_typeof(doc->'coverage') IS DISTINCT FROM 'number' OR (doc->>'coverage')::int<jsonb_array_length(doc->'repos')
    OR (doc->>'coverage')::int < (SELECT (payload->>'coverage')::int FROM raw.external_event WHERE id=previous)
    OR jsonb_typeof(doc->'days') IS DISTINCT FROM 'array' OR jsonb_array_length(doc->'days') NOT BETWEEN 1 AND 20000
    OR EXISTS (SELECT FROM jsonb_array_elements(doc->'days') d WHERE jsonb_array_length(d)<>2
      OR jsonb_typeof(d->0)<>'string' OR (d->>0)!~'^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
      OR (d->>0)::date NOT BETWEEN date '2008-01-01' AND (started AT TIME ZONE 'Asia/Shanghai')::date
      OR jsonb_typeof(d->1)<>'number' OR (d->>1)!~'^[1-9][0-9]{0,6}$')
    OR EXISTS (SELECT FROM jsonb_array_elements(doc->'days') d GROUP BY d->>0 HAVING count(*)>1)
 THEN RAISE EXCEPTION 'profile incomplete or malformed'; END IF;
 legacy_count:=engineering.ingest_github(doc-ARRAY['days','coverage']);
 profile:=jsonb_build_object('coverage',doc->'coverage','days',doc->'days');
 digest:=encode(sha256(convert_to(profile::text,'UTF8')),'hex');
 INSERT INTO raw.external_event(source,kind,external_id,content_hash,payload)
 VALUES ('github','profile.v2',who,digest,profile) ON CONFLICT(source,kind,external_id,content_hash) DO NOTHING;
 SELECT id INTO STRICT current_id FROM raw.external_event WHERE source='github' AND kind='profile.v2' AND external_id=who AND content_hash=digest;
 UPDATE engineering.account SET profile_event_id=current_id WHERE source='github' AND account_id=who;
 RETURN legacy_count;
END $$;
REVOKE ALL ON FUNCTION engineering.ingest_profile(jsonb) FROM PUBLIC;
COMMIT;
