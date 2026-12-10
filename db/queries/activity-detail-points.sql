-- 活动详情·通用底座点列: 最新一场 GPS 的轨迹点(v0=lon,v1=lat,breaks,c0 逐点色) + 有氧子模块列(t/hr/pace/elev)
-- 抽稀 rn % 30 = 1 (~120 点); pace 由 speed_mps 换算 min/km, 无速点为 NULL
-- 渲染层(Glance)按模块拼装: 轨迹大图读 v0/v1/breaks/c0; 长曲线子模块读 t + hr/pace/elev(哪列有数哪列出)
WITH picked AS (
  SELECT id FROM activity.session WHERE has_gps ORDER BY started_at DESC LIMIT 1
),
pts AS (
  SELECT lat, lon, hr, speed_mps, elevation_m, observed_at,
         row_number() OVER (ORDER BY observed_at) AS rn,
         extract(epoch FROM observed_at - min(observed_at) OVER ()) / 60.0 AS tmin
  FROM geo.track_points
  WHERE session_id = (SELECT id FROM picked)
)
SELECT lon AS v0, lat AS v1,
       CASE WHEN rn = 1 THEN 1 ELSE 0 END AS breaks,
       CASE WHEN hr IS NULL THEN '#8b949e' WHEN hr < 130 THEN '#58a6ff' WHEN hr < 150 THEN '#3fb950' WHEN hr < 165 THEN '#d29922' ELSE '#ff7b72' END AS c0,
       round(tmin::numeric, 1) AS t,
       hr AS hr,
       CASE WHEN speed_mps IS NULL OR speed_mps = 0 THEN NULL ELSE round((1000.0 / speed_mps / 60.0)::numeric, 2) END AS pace,
       elevation_m AS elev
FROM pts
WHERE rn % 30 = 1
ORDER BY rn;
