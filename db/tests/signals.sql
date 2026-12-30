-- Isolated restored branch, after enrollment, profile and signals. No real account identifiers.
BEGIN;
DO $$
DECLARE before_id bigint; doc jsonb;
BEGIN
  SELECT profile_event_id INTO STRICT before_id FROM engineering.account WHERE public_days AND source='github';
  ASSERT before_id IS NOT NULL;
  ASSERT NOT EXISTS(SELECT FROM raw.external_event WHERE id=before_id AND payload-ARRAY['coverage','days']<>'{}');
  ASSERT (SELECT sum(n) FROM serving.engineering_github_heat) = (SELECT sum((d->>1)::int) FROM raw.external_event r,LATERAL jsonb_array_elements(payload->'days')d WHERE r.id=before_id);
  ASSERT NOT EXISTS(SELECT FROM serving.engineering_github_heat WHERE n<>s0 OR lb<>'' OR n<0);
  SELECT jsonb_build_object('owner',account_id,'started',now(),'repos','[]'::jsonb,'coverage',0,'days','[]'::jsonb) INTO doc FROM engineering.account WHERE profile_event_id=before_id;
  BEGIN
    PERFORM engineering.ingest_profile(doc);
    RAISE EXCEPTION 'accepted incomplete data';
  EXCEPTION WHEN raise_exception THEN
    IF SQLERRM <> 'profile incomplete or malformed' THEN RAISE; END IF;
  END;
  ASSERT (SELECT profile_event_id FROM engineering.account WHERE public_days)=before_id;
  ASSERT NOT has_table_privilege('glance_public','activity.signal_version','SELECT');
  ASSERT NOT has_table_privilege('engineering_ingest','activity.signal_version','SELECT');
  ASSERT NOT has_function_privilege('glance_public','engineering.ingest_profile(jsonb)','EXECUTE');
  ASSERT NOT EXISTS(SELECT FROM serving.archive_sport WHERE jsonb_array_length(samples)>64 OR (basis='recorded' AND jsonb_array_length(samples)<2));
  ASSERT NOT EXISTS(SELECT FROM serving.archive_sport s,LATERAL jsonb_array_elements(samples)p WHERE jsonb_array_length(p)<>5 OR (p->>0)::numeric<0 OR (p->>1)::int NOT BETWEEN 25 AND 245);
  ASSERT NOT EXISTS(SELECT FROM activity.signal_current c JOIN activity.signal_version v USING(session_id,fingerprint) JOIN activity.session s ON s.id=v.session_id WHERE v.summary_id IS NOT NULL AND s.activity_type NOT IN ('running','elliptical','walking'));
  UPDATE engineering.account SET public_days=false WHERE public_days;
  ASSERT NOT EXISTS(SELECT FROM serving.engineering_github_heat);
END $$;
ROLLBACK;
