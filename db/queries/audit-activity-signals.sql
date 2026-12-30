-- Operator-only, aggregate diagnostics. Never add to a public role or a web manifest.
-- No INSERT or merge: verify raw coverage separately from summarized and published data.
BEGIN READ ONLY;
SELECT s.source, s.activity_type, count(*) AS sessions, count(s.avg_hr) AS avg_hr,
       count(s.max_hr) AS max_hr, count(*) FILTER (WHERE p.samples>=2) AS hr_tracks
FROM activity.session s
LEFT JOIN (SELECT session_id,count(hr) AS samples FROM geo.track_points GROUP BY session_id) p
  ON p.session_id=s.id
GROUP BY 1,2 ORDER BY 1,2;

-- Key lookup per payload: descriptor order is not a schema. No coordinates exported.
WITH raw_sessions AS MATERIALIZED (
  SELECT s.id,s.activity_type,r.payload#>'{details,activityDetailMetrics}' AS samples,
         (SELECT (d->>'metricsIndex')::integer
            FROM jsonb_array_elements(r.payload#>'{details,metricDescriptors}') d
           WHERE d->>'key'='directHeartRate') AS hr_index
  FROM raw.external_event r JOIN activity.session s
    ON s.source='garmin' AND s.external_id=r.payload->>'activityId'
  WHERE r.source='garmin' AND r.kind='activity_full'
), sampled AS (
  SELECT id,activity_type,count(*) FILTER (WHERE (m->'metrics'->>hr_index)::numeric>0) AS n
  FROM raw_sessions CROSS JOIN LATERAL jsonb_array_elements(samples) m
  GROUP BY 1,2
)
SELECT activity_type,count(*) AS seen,count(*) FILTER (WHERE n>=2) AS multiple_hr,sum(n) AS samples
FROM sampled GROUP BY 1;

-- Candidate windows only. Assumes device-local Asia/Shanghai, whole interior minutes,
-- one observation per minute and a coarse sanity bound. Neither a proven source association
-- nor an authoritative activity average or peak. Do not fill gaps or manufacture peaks.
WITH h AS MATERIALIZED (
 SELECT ((p->>'date')||' '||(p->>'time'))::timestamp AS t,count(*) as samples FROM raw.external_event,LATERAL jsonb_array_elements(payload->'rows') p WHERE source='zepp' and kind='heartrate_auto' AND (p->>'heartRate')~'^[0-9]+$' AND (p->>'heartRate')::int between 25 and 245 group by 1
), sessions AS (
 SELECT id,activity_type,started_at at time zone 'Asia/Shanghai' AS t, duration_s AS dur FROM activity.session WHERE source='zepp'
), minutes AS (
 SELECT id,generate_series(date_trunc('minute',t)+interval '1 minute',t+dur*interval '1 second'-interval '1 minute',interval '1 minute') AS t FROM sessions
), nn AS (
 SELECT id,count(*) filter(where samples=1) observed,count(*) AS expected FROM minutes LEFT JOIN h USING(t) GROUP BY id
) SELECT activity_type,count(*),count(*) FILTER(WHERE observed>=2),count(*) FILTER(WHERE observed>=2 AND observed>=expected*0.8) FROM sessions LEFT JOIN nn USING(id) GROUP BY 1;

-- Same timestamp alone is not identity; compare source type, elapsed time and provenance.
WITH source_rows AS (
  SELECT payload->>'type' AS kind,(payload->>'start_date')::timestamptz AS t,
    (payload->>'elapsed_time')::numeric AS elapsed,(payload->>'average_heartrate')::numeric AS avg,
    (payload->>'max_heartrate')::numeric AS peak
  FROM raw.external_event WHERE source='intervals' AND kind='activity_full'
)
SELECT s.activity_type,f.kind,count(*) AS pairs,count(DISTINCT s.id) AS sessions,
       count(*) FILTER (WHERE f.avg>0 AND f.peak>=f.avg) AS with_hr,
       count(*) FILTER (WHERE abs(s.duration_s-f.elapsed)<=5) AS duration_matches
FROM activity.session s JOIN source_rows f ON s.started_at=f.t
WHERE s.source='zepp' GROUP BY 1,2 ORDER BY 3 DESC;

SELECT kind,count(*) AS visible,count(*) FILTER (WHERE hr>0) AS summaries,
       count(*) FILTER (WHERE jsonb_array_length(samples)>1) AS curves
FROM serving.archive_sport GROUP BY 1 ORDER BY 2 DESC;
ROLLBACK;
