-- Owner-only initial enrollment. Input: a single approved, compact JSON line from stdin.
-- {"owner":"<user node ID>","repos":["<repository node ID>", ...]}
-- New repositories and public release require independent owner actions.
BEGIN;
CREATE TEMP TABLE _eng_scope(scope jsonb NOT NULL) ON COMMIT DROP;
\copy _eng_scope FROM pstdin
DO $$
DECLARE d jsonb;
BEGIN
  SELECT scope INTO STRICT d FROM pg_temp._eng_scope;
  IF coalesce(d->>'owner','') !~ '^U_[a-zA-Z0-9_-]+$' OR coalesce(jsonb_array_length(d->'repos'),0)=0
    OR EXISTS (SELECT FROM jsonb_array_elements_text(d->'repos') s WHERE coalesce(s,'') !~ '^R_[a-zA-Z0-9_-]+$')
  THEN RAISE EXCEPTION 'invalid scope'; END IF;
  INSERT INTO engineering.account(source,account_id) VALUES ('github',d->>'owner');
  INSERT INTO engineering.repository(source,account_id,repository_id,approved)
    SELECT 'github',d->>'owner',s,true FROM jsonb_array_elements_text(d->'repos') s;
END $$;
COMMIT;
