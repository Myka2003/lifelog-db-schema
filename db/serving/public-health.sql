-- Public chart contracts only. Requires activity, geo, raw and the existing restricted reader.
-- Apply separately after branch verification. No direct reader grants to the underlying tables.
BEGIN;
SET LOCAL lock_timeout = '3s';
SET LOCAL statement_timeout = '15s';

CREATE OR REPLACE VIEW serving.sport_heat WITH (security_barrier = true) AS
WITH win AS (
  SELECT (date_trunc('week', date_trunc('year', (SELECT min(local_date) FROM activity.session)))::date) AS start_d,
         ((date_trunc('week', date_trunc('year', CURRENT_DATE) + INTERVAL '1 year' - INTERVAL '1 day') + INTERVAL '6 days')::date) AS end_d
),
days AS (
  SELECT (w.start_d + g) AS d FROM win w, generate_series(0, w.end_d - w.start_d) g
)
SELECT days.d::text AS d,
       floor(((days.d - (SELECT start_d FROM win))::int) / 7) AS w,
       (extract(isodow FROM days.d)::int - 1) AS wd,
       coalesce(cnt.n, 0) AS n,
       coalesce(cnt.running, 0) AS s0,
       coalesce(cnt.treadmill, 0) AS s1,
       coalesce(cnt.strength, 0) AS s2,
       coalesce(cnt.elliptical, 0) AS s3,
       coalesce(cnt.other, 0) AS s4,
       coalesce(meta.label, '') AS lb
FROM days
LEFT JOIN (
  SELECT local_date,
    count(*) AS n,
    coalesce(sum(duration_s) FILTER (WHERE activity_type = 'running') / 60.0, 0) AS running,
    coalesce(sum(duration_s) FILTER (WHERE activity_type = 'treadmill_running') / 60.0, 0) AS treadmill,
    coalesce(sum(duration_s) FILTER (WHERE activity_type = 'strength_training') / 60.0, 0) AS strength,
    coalesce(sum(duration_s) FILTER (WHERE activity_type = 'elliptical') / 60.0, 0) AS elliptical,
    coalesce(sum(duration_s) FILTER (WHERE activity_type NOT IN ('running','treadmill_running','strength_training','elliptical')) / 60.0, 0) AS other
  FROM activity.session GROUP BY local_date
) cnt ON cnt.local_date = days.d
LEFT JOIN (
  SELECT s.local_date,
         string_agg(concat_ws('  ', CASE s.activity_type
           WHEN 'running' THEN '跑步'
           WHEN 'treadmill_running' THEN '室内跑步'
           WHEN 'strength_training' THEN '力量训练'
           WHEN 'elliptical' THEN '椭圆机'
           WHEN 'walking' THEN '步行'
           WHEN 'cycling' THEN '骑行'
           WHEN 'swimming' THEN '游泳'
           ELSE '运动' END,
           CASE WHEN s.distance_m > 0 THEN round(s.distance_m / 1000.0, 1)::text || ' km' END,
           CASE WHEN s.duration_s > 0 THEN round(s.duration_s/60)::text || ' 分钟' END,
           CASE WHEN s.avg_hr > 0 THEN '♥ ' || round(s.avg_hr)::text END), chr(10) ORDER BY s.started_at) AS label
  FROM activity.session s
  GROUP BY s.local_date
) meta ON meta.local_date = days.d
ORDER BY days.d;

CREATE OR REPLACE VIEW serving.sport_years WITH (security_barrier = true) AS
SELECT DISTINCT to_char(local_date, 'YYYY') AS y FROM activity.session ORDER BY y DESC;

CREATE OR REPLACE VIEW serving.sport_wall WITH (security_barrier = true) AS
WITH recent AS (
  SELECT s.id AS sid,
         CASE s.activity_type
           WHEN 'running' THEN '跑步'
           WHEN 'treadmill_running' THEN '室内跑步'
           WHEN 'strength_training' THEN '力量训练'
           WHEN 'elliptical' THEN '椭圆机'
           WHEN 'walking' THEN '步行'
           WHEN 'cycling' THEN '骑行'
           WHEN 'swimming' THEN '游泳'
           ELSE '运动' END AS t,
         ''::text AS o,
         row_number() OVER (ORDER BY s.started_at DESC, s.id DESC) AS pos,
         to_char(s.local_date,'YYYY-MM-DD') AS y,
         round(s.distance_m) AS dist_m,
         round(s.duration_s) AS dur_s,
         round(s.avg_hr) AS avg_hr,
         round(s.max_hr) AS max_hr,
         round(s.calories) AS cal,
         s.has_gps AS gps
  FROM activity.session s
  ORDER BY s.started_at DESC, s.id DESC
  LIMIT 30
),
pts AS (
  SELECT tp.session_id, tp.lon, tp.lat, tp.hr, tp.observed_at,
         count(tp.lon) OVER (PARTITION BY tp.session_id) AS n_lon,
         count(tp.hr) OVER (PARTITION BY tp.session_id) AS n_hr,
         min(tp.lon) OVER (PARTITION BY tp.session_id) AS min_lo,
         max(tp.lon) OVER (PARTITION BY tp.session_id) AS max_lo,
         min(tp.lat) OVER (PARTITION BY tp.session_id) AS min_la,
         max(tp.lat) OVER (PARTITION BY tp.session_id) AS max_la,
         min(tp.hr) OVER (PARTITION BY tp.session_id) AS min_hr,
         max(tp.hr) OVER (PARTITION BY tp.session_id) AS max_hr,
         row_number() OVER (PARTITION BY tp.session_id ORDER BY tp.observed_at) AS rn_all
  FROM geo.track_points tp
  JOIN recent r ON r.sid = tp.session_id
),
picked AS (
  SELECT session_id, lon, lat, hr, observed_at, min_lo, max_lo, min_la, max_la, min_hr, max_hr,
         CASE WHEN n_lon >= 2 THEN 'gps' ELSE 'hr' END AS mode,
         CASE WHEN n_lon >= 2 THEN n_lon ELSE n_hr END AS tot,
         rn_all
  FROM pts
  WHERE (n_lon >= 2 AND lon IS NOT NULL AND lat IS NOT NULL)
     OR (n_lon < 2 AND hr IS NOT NULL)
),
sampled AS (
  SELECT *, row_number() OVER (PARTITION BY session_id ORDER BY observed_at) AS qrn,
         count(*) OVER (PARTITION BY session_id) AS qcnt
  FROM picked
  WHERE ((rn_all - 1) % GREATEST(1, ceil(tot / 40.0)::int)) = 0 OR rn_all = tot
),
agg AS (
  SELECT session_id, mode,
         string_agg(
           CASE WHEN qrn = 1 THEN 'M' ELSE 'L' END ||
           CASE WHEN mode = 'gps' THEN
             round((252 - least(252.0, greatest(0.0, (max_lo-min_lo) * least(216.0/nullif(max_lo-min_lo,0), 216.0/nullif(max_la-min_la,0))))) / 2.0 + (lon-min_lo) * least(216.0/nullif(max_lo-min_lo,0), 216.0/nullif(max_la-min_la,0)))::int::text
             || ',' ||
             round((252 - least(252.0, greatest(0.0, (max_la-min_la) * least(216.0/nullif(max_lo-min_lo,0), 216.0/nullif(max_la-min_la,0))))) / 2.0 + (max_la-lat) * least(216.0/nullif(max_lo-min_lo,0), 216.0/nullif(max_la-min_la,0)))::int::text
           ELSE
             round(18 + CASE WHEN qcnt > 1 THEN (qrn - 1) * 216.0 / (qcnt - 1) ELSE 108.0 END)::int::text
             || ',' ||
             round(CASE WHEN max_hr > min_hr THEN 234 - (hr - min_hr) * 216.0 / (max_hr - min_hr) ELSE 126 END)::int::text
           END,
           ' ' ORDER BY observed_at) AS sigpath
  FROM sampled
  GROUP BY session_id, mode
)
SELECT r.pos, r.t, r.o, r.y, r.dist_m, r.dur_s, r.avg_hr, r.max_hr, r.cal, r.gps,
       coalesce(a.mode,'none') AS mode,
       coalesce(a.sigpath,'') AS sig
FROM recent r
LEFT JOIN agg a ON a.session_id = r.sid
ORDER BY r.pos;

CREATE OR REPLACE VIEW serving.sport_points WITH (security_barrier = true) AS
WITH picked AS (
  SELECT id FROM activity.session s
  WHERE EXISTS (SELECT 1 FROM geo.track_points tp WHERE tp.session_id = s.id)
  ORDER BY s.started_at DESC, s.id DESC
  LIMIT 1
),
pts AS (
  SELECT hr, speed_mps, elevation_m, distance_m, observed_at,
         row_number() OVER (ORDER BY observed_at) AS rn,
         extract(epoch FROM observed_at - min(observed_at) OVER ()) / 60.0 AS tmin
  FROM geo.track_points
  WHERE session_id = (SELECT id FROM picked)
    AND (hr IS NOT NULL OR speed_mps IS NOT NULL OR elevation_m IS NOT NULL)
),
tot AS (
  SELECT count(*) AS n FROM pts
)
SELECT round(tmin::numeric, 1) AS t,
       hr AS hr,
       CASE WHEN speed_mps IS NULL OR speed_mps = 0 THEN NULL ELSE round((1000.0 / speed_mps / 60.0)::numeric, 2) END AS pace,
       elevation_m AS elev,
       CASE WHEN distance_m IS NULL THEN NULL ELSE round((distance_m / 1000.0)::numeric, 2) END AS dist
FROM pts, tot
WHERE ((rn - 1) % GREATEST(1, ceil(tot.n / 1100.0)::int)) = 0
   OR rn = tot.n
ORDER BY rn;

CREATE OR REPLACE VIEW serving.sport_latest WITH (security_barrier = true) AS
SELECT CASE s.activity_type
           WHEN 'running' THEN '跑步'
           WHEN 'treadmill_running' THEN '室内跑步'
           WHEN 'strength_training' THEN '力量训练'
           WHEN 'elliptical' THEN '椭圆机'
           WHEN 'walking' THEN '步行'
           WHEN 'cycling' THEN '骑行'
           WHEN 'swimming' THEN '游泳'
           ELSE '运动' END AS t, ''::text AS o,
       s.local_date::text AS y, round(s.distance_m) AS dist_m, round(s.duration_s) AS dur_s,
       round(s.avg_hr) AS avg_hr, round(s.max_hr) AS max_hr, round(s.calories) AS cal,
       s.has_gps
FROM activity.session s
WHERE EXISTS (SELECT 1 FROM geo.track_points tp WHERE tp.session_id = s.id)
ORDER BY s.started_at DESC, s.id DESC LIMIT 1;

CREATE OR REPLACE VIEW serving.sport_weeks WITH (security_barrier = true) AS
SELECT
  to_char(date_trunc('week', local_date::timestamp), 'YYYY-MM-DD') AS x,
  round(sum(duration_s) / 3600.0, 1) AS s0,
  (round(sum(duration_s) / 3600.0, 1)::text || ' 小时 · ' || count(*)::text || ' 场') AS lb
FROM activity.session
GROUP BY x
ORDER BY x;

CREATE OR REPLACE VIEW serving.sport_sleep WITH (security_barrier = true) AS
WITH s AS (
  SELECT (payload->'rows') AS rows
  FROM raw.external_event
  WHERE source = 'zepp' AND kind = 'sleep'
),
r AS (
  SELECT
    (value->>'date')::date AS d,
    coalesce(nullif(value->>'deepSleepTime','')::numeric, 0) AS deep_m,
    coalesce(nullif(value->>'shallowSleepTime','')::numeric, 0) AS shal_m,
    coalesce(nullif(value->>'REMTime','')::numeric, 0) AS rem_m
  FROM s, jsonb_array_elements(s.rows) AS value
)
SELECT
  d::text AS x,
  deep_m AS s0,
  shal_m AS s1,
  rem_m AS s2,
  ('深 ' || deep_m::int::text || ' · 浅 ' || shal_m::int::text || ' · REM ' || rem_m::int::text || ' · 合计 ' || (deep_m+shal_m+rem_m)::int::text || ' 分钟') AS lb
FROM r
WHERE deep_m + shal_m + rem_m > 0
ORDER BY d;

REVOKE ALL ON serving.sport_heat FROM PUBLIC;
GRANT SELECT ON serving.sport_heat TO glance_public;
REVOKE ALL ON serving.sport_years FROM PUBLIC;
GRANT SELECT ON serving.sport_years TO glance_public;
REVOKE ALL ON serving.sport_wall FROM PUBLIC;
GRANT SELECT ON serving.sport_wall TO glance_public;
REVOKE ALL ON serving.sport_points FROM PUBLIC;
GRANT SELECT ON serving.sport_points TO glance_public;
REVOKE ALL ON serving.sport_latest FROM PUBLIC;
GRANT SELECT ON serving.sport_latest TO glance_public;
REVOKE ALL ON serving.sport_weeks FROM PUBLIC;
GRANT SELECT ON serving.sport_weeks TO glance_public;
REVOKE ALL ON serving.sport_sleep FROM PUBLIC;
GRANT SELECT ON serving.sport_sleep TO glance_public;
COMMIT;
