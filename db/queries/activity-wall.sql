-- 最近活动墙（喂 glance-site 活动墙模板）: 头信息 + 每场签名 path 打包成一行
-- 输出列: sid,t,o,y,dist_m,dur_s,avg_hr,max_hr,cal,gps,mode(gps/hr/none),sig(SQL生成的SVG path,252逻辑画布整数坐标)
-- 签名规则: 有>=2个坐标点走 gps 路线形; 否则有心率点走 hr 波形; 都没有 mode=none、sig 空
-- 每场约 40 点 (先过滤有效行再均匀抽稀)；ORDER BY started_at DESC LIMIT 30, sid DESC 仅组内排序键
WITH recent AS (
  SELECT s.id AS sid,
         coalesce(nullif(split_part(s.activity_name,' - ',2),''), s.activity_name, s.activity_type) AS t,
         s.activity_type AS o,
         to_char(s.local_date,'YYYY-MM-DD') AS y,
         round(s.distance_m) AS dist_m,
         round(s.duration_s) AS dur_s,
         round(s.avg_hr) AS avg_hr,
         round(s.max_hr) AS max_hr,
         round(s.calories) AS cal,
         s.has_gps AS gps
  FROM activity.session s
  ORDER BY s.started_at DESC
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
SELECT r.sid, r.t, r.o, r.y, r.dist_m, r.dur_s, r.avg_hr, r.max_hr, r.cal, r.gps,
       coalesce(a.mode,'none') AS mode,
       coalesce(a.sigpath,'') AS sig
FROM recent r
LEFT JOIN agg a ON a.session_id = r.sid
ORDER BY r.sid DESC;
