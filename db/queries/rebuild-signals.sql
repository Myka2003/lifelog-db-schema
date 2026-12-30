-- Owner-only offline transformation, never run on the public request path.
BEGIN ISOLATION LEVEL REPEATABLE READ;
SET LOCAL lock_timeout='3s'; SET LOCAL statement_timeout='110s';
SET LOCAL jit=off;
CREATE TEMP TABLE readings (sid bigint,src bigint,sec numeric,bpm int,speed numeric,elev numeric,dist numeric,cap int) ON COMMIT DROP;
-- Garmin: descriptors vary by activity. Resolve keys per document; use time deltas, not wall time.
WITH docs AS MATERIALIZED (
 SELECT s.id sid,r.id src,r.payload#>'{details,activityDetailMetrics}' a,
   (SELECT jsonb_object_agg(k->>'key',(k->>'metricsIndex')::int) FROM jsonb_array_elements(r.payload#>'{details,metricDescriptors}')k) idx,
   s.elapsed_s span
 FROM activity.session s JOIN LATERAL (SELECT id,payload FROM raw.external_event
   WHERE source='garmin' AND kind='activity_full' AND payload->>'activityId'=s.external_id
   ORDER BY fetched_at DESC,id DESC LIMIT 1) r ON true WHERE s.source='garmin'
), pts AS MATERIALIZED (
 SELECT sid,src,span,(m->'metrics'->>(idx->>'directTimestamp')::int)::numeric stamp,
   round((m->'metrics'->>(idx->>'directHeartRate')::int)::numeric)::int bpm,
   (m->'metrics'->>(idx->>'directSpeed')::int)::numeric speed,
   (m->'metrics'->>(idx->>'directElevation')::int)::numeric elev,
   (m->'metrics'->>(idx->>'sumDistance')::int)::numeric dist
 FROM docs,LATERAL jsonb_array_elements(a)m
), normalized AS (
 SELECT *, (stamp-min(stamp) OVER(PARTITION BY sid))/1000 AS sec FROM pts WHERE stamp IS NOT NULL
)
INSERT INTO readings
 SELECT DISTINCT ON (sid,sec) sid,src,round(sec,3),bpm,CASE WHEN speed>0 THEN round(speed,3) END,round(elev,2),round(dist,2),64
 FROM normalized WHERE bpm BETWEEN 25 AND 245 AND sec BETWEEN 0 AND span+10 ORDER BY sid,sec,bpm DESC;

-- Zepp: interior minutes only. No manual HR, no extrapolation and no ambiguous/overlapping windows.
WITH auto AS MATERIALIZED (
 SELECT r.id src, ((p->>'date')||' '||(p->>'time'))::timestamp AS t,(p->>'heartRate')::int AS bpm
 FROM (SELECT id,payload FROM raw.external_event WHERE source='zepp' AND kind='heartrate_auto'
       ORDER BY fetched_at DESC,id DESC LIMIT 1) r,LATERAL jsonb_array_elements(r.payload->'rows')p
 WHERE (p->>'heartRate')~'^[0-9]{1,3}$'
), heart AS MATERIALIZED (
 SELECT src,t,min(bpm) bpm FROM auto WHERE bpm BETWEEN 25 AND 245 GROUP BY src,t HAVING count(*)=1
), sessions AS (
 SELECT id,started_at AT TIME ZONE 'Asia/Shanghai' AS ts,duration_s AS dur FROM activity.session s
 WHERE source='zepp' AND duration_s BETWEEN 1 AND 86400
   AND NOT EXISTS (SELECT FROM activity.session b WHERE b.id<>s.id AND b.source=s.source
      AND s.started_at<b.started_at+b.duration_s*interval '1 second' AND b.started_at<s.started_at+s.duration_s*interval '1 second')
), expected AS (
 SELECT id,ts,generate_series(date_trunc('minute',ts)+interval '1 minute',ts+dur*interval '1 second'-interval '1 minute',interval '1 minute') AS t FROM sessions
), joined AS (
 SELECT id,ts,t,src,bpm,count(bpm) OVER w AS n,count(*) OVER w AS expected FROM expected LEFT JOIN heart USING(t) WINDOW w AS (PARTITION BY id)
)
INSERT INTO readings SELECT id,src,extract(epoch FROM t-ts),bpm,NULL,NULL,NULL,20 FROM joined
 WHERE n>=2 AND n>=0.8*expected AND bpm IS NOT NULL;

-- Summary links only for exact, unique origin, start, compatible activity class and credible timing.
-- Never reinterpret VirtualRun as elliptical, nor Ride as stair stepper.
CREATE TEMP TABLE candidates ON COMMIT DROP AS
WITH imported AS (
 SELECT id,(payload->>'start_date')::timestamptz t,(payload->>'elapsed_time')::numeric elapsed,
   (payload->>'average_heartrate')::numeric avg,(payload->>'max_heartrate')::numeric peak,
   CASE payload->>'type' WHEN 'Run' THEN 'running' WHEN 'Walk' THEN 'walking' WHEN 'Elliptical' THEN 'elliptical' END typ
 FROM raw.external_event WHERE source='intervals' AND kind='activity_full' AND payload->>'source'='ZEPP'
), matched AS (
 SELECT s.id sid,i.id src,i.avg,i.peak,count(*) OVER(PARTITION BY s.id) hits,count(*) OVER(PARTITION BY i.id) owners
 FROM imported i JOIN activity.session s ON s.source='zepp' AND i.t=s.started_at AND s.activity_type=i.typ
 WHERE i.avg BETWEEN 25 AND 245 AND i.peak BETWEEN i.avg AND 245 AND abs(i.elapsed-s.duration_s)<=greatest(60,0.05*s.duration_s)
), ordered AS (
 SELECT *,row_number() OVER w AS rn,count(*) OVER(PARTITION BY sid) AS n,lag(sec) OVER w AS prior
 FROM readings WINDOW w AS (PARTITION BY sid ORDER BY sec)
), series AS (
 SELECT sid,src,round(avg(bpm))::int mean,max(bpm) peak,
   jsonb_agg(jsonb_build_array(sec,bpm,speed,elev,dist) ORDER BY rn) AS full_series,
   jsonb_agg(jsonb_build_array(round(sec/60,2),bpm,CASE WHEN speed>0 THEN round(1000/speed/60,2) END,round(elev),round(dist/1000,2)) ORDER BY rn)
     FILTER (WHERE n<=cap OR rn=n OR (rn-1)%ceil((n-1)::numeric/(cap-1))::int=0) AS preview,
   max(sec-prior) AS gap
 FROM ordered GROUP BY sid,src HAVING count(*)>=2
), combined AS (
 SELECT s.id sid,s.source,s.external_id,s.started_at,s.duration_s,v.src raw_id,m.src summary_id,
   CASE WHEN s.source='garmin' THEN 'recorded' WHEN v.src IS NULL THEN 'linked'
        WHEN m.src IS NOT NULL THEN 'linked_observed' ELSE 'observed' END AS basis,
   coalesce(round(m.avg)::int,v.mean) mean_hr,coalesce(round(m.peak)::int,v.peak) peak_hr,
   coalesce(v.full_series,'[]') AS readings,coalesce(v.preview,'[]') AS preview
 FROM activity.session s LEFT JOIN series v ON s.id=v.sid AND (s.source='garmin' OR v.gap<=120)
 LEFT JOIN matched m ON s.id=m.sid AND m.hits=1 AND m.owners=1 AND (v.mean IS NULL OR abs(v.mean-m.avg)<=15)
 WHERE v.src IS NOT NULL OR m.src IS NOT NULL
)
SELECT *,encode(sha256(convert_to(to_jsonb(c)::text,'UTF8')),'hex') AS digest FROM combined c;
DO $$BEGIN
 IF EXISTS(SELECT FROM activity.session s LEFT JOIN candidates c ON c.sid=s.id WHERE s.source='garmin' AND c.sid IS NULL)
   OR EXISTS(SELECT FROM activity.signal_current cur LEFT JOIN candidates c ON c.sid=cur.session_id WHERE c.sid IS NULL)
   OR NOT EXISTS(SELECT FROM candidates WHERE source='zepp') THEN RAISE EXCEPTION 'missing signal coverage'; END IF;
END$$;
INSERT INTO activity.signal_version(session_id,fingerprint,source,original_id,started_at,duration_s,raw_id,summary_id,basis,mean_hr,peak_hr,readings,preview)
SELECT sid,digest,source,external_id,started_at,duration_s,raw_id,summary_id,basis,mean_hr,peak_hr,readings,preview FROM candidates ON CONFLICT DO NOTHING;
INSERT INTO activity.signal_current(session_id,fingerprint) SELECT sid,digest FROM candidates
ON CONFLICT(session_id) DO UPDATE SET fingerprint=excluded.fingerprint WHERE activity.signal_current.fingerprint<>excluded.fingerprint;
SELECT basis,count(*),sum(jsonb_array_length(readings)),sum(jsonb_array_length(preview)) FROM candidates GROUP BY 1;
COMMIT;
