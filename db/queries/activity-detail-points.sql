-- 活动详情·通用主图点列: 最新一场有点的活动, 按时间序抽稀(~1100个有效点)
-- 列: t(分钟, 从起点), hr(bpm), pace(min/km, 由 speed_mps 换算), elev(m), dist(km, 累计)
-- 渲染层(Glance)拼装: 心率主图(绝对视觉重心)读 t/hr; 配速/海拔子带读同一 t
-- 有氧/无 GPS 活动共用同一契约的点列形状(心率恒有, 配速/海拔有则画)
-- 注意: Garmin 原始约每 2 秒才有一行带 hr/speed, 必须先过滤有效行再抽稀, 否则奇步长会采到隔行空值
WITH picked AS (
  SELECT id FROM activity.session s
  WHERE EXISTS (SELECT 1 FROM geo.track_points tp WHERE tp.session_id = s.id)
  ORDER BY s.started_at DESC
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
