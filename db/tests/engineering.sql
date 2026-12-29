-- Run with psql -X -v ON_ERROR_STOP=1 on an isolated database only.
BEGIN;
INSERT INTO engineering.account (source,account_id,public_days) VALUES ('github','fixture',true);
INSERT INTO engineering.repository (source,account_id,repository_id,approved) VALUES
 ('github','fixture','r1',true),('github','fixture','r2',true),('github','fixture','excluded',false);
DO $$
DECLARE
  v jsonb := jsonb_build_object('owner','fixture','started',now() - interval '1 minute','repos',
   '[{"id":"r1","private":false,"events":[{"kind":"repository","id":"r1","at":"2024-02-28T16:00:00Z"},
     {"kind":"commit","id":"a","at":"2024-02-29T15:59:59Z"},{"kind":"issue","id":"b","at":"2024-03-01T08:00:00Z"}]},
     {"id":"r2","private":true,"events":[{"kind":"repository","id":"r2","at":"2024-03-03T00:00:00Z"}]}]'::jsonb);
  bad jsonb;
BEGIN
  PERFORM engineering.ingest_github(v);
  PERFORM engineering.ingest_github(v);
  ASSERT (SELECT count(*) FROM raw.external_event WHERE source='github' AND kind='owned.v1' AND external_id IN ('fixture/r1','fixture/r2'))=2;
  ASSERT (SELECT n FROM serving.engineering_github_heat WHERE d='2024-02-29')=2;
  ASSERT (SELECT n FROM serving.engineering_github_heat WHERE d='2024-03-02')=0;
  ASSERT NOT EXISTS (SELECT w FROM serving.engineering_github_heat GROUP BY w HAVING count(distinct left(d,4))>1);
  ASSERT (SELECT total=4 AND active=3 AND longest=2 FROM serving.engineering_github_years WHERE y='2024');
  FOR bad IN SELECT * FROM (VALUES (v #- '{repos,0}'),(jsonb_set(v,'{repos,0,id}','"excluded"')),
    (jsonb_set(v,'{repos,1,id}','"r1"')),(v #- '{repos,0,events,0}'),(v #- '{repos,0,events,1,at}'),
    (jsonb_set(v,'{repos,0,events,1,kind}','"unknown"')),(v #- '{repos,0,events,2,kind}'),
    (jsonb_set(v,'{repos,0,events,1}',v#>'{repos,0,events,0}'))) AS t(x)
  LOOP
    BEGIN
      PERFORM engineering.ingest_github(bad);
      ASSERT false,'invalid import accepted';
    EXCEPTION WHEN raise_exception THEN NULL;
    END;
  END LOOP;
  ASSERT (SELECT total FROM serving.engineering_github_years WHERE y='2024')=4;
  PERFORM engineering.ingest_github(jsonb_set(v #- '{repos,0,events,2}','{started}',to_jsonb(now())));
  ASSERT (SELECT total FROM serving.engineering_github_years WHERE y='2024')=3;
  ASSERT (SELECT count(*) FROM raw.external_event WHERE source='github' AND kind='owned.v1' AND external_id='fixture/r1')=2;
  BEGIN
    PERFORM engineering.ingest_github(v);
    ASSERT false,'stale import accepted';
  EXCEPTION WHEN raise_exception THEN NULL;
  END;
  UPDATE engineering.repository SET approved=false WHERE repository_id='r2';
  ASSERT (SELECT total FROM serving.engineering_github_years WHERE y='2024')=2;
  UPDATE engineering.account SET public_days=false WHERE account_id='fixture';
  ASSERT NOT EXISTS (SELECT FROM serving.engineering_github_heat);
END $$;
ROLLBACK;
