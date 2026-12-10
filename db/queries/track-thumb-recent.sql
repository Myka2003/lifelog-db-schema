-- 最近一场活动轨迹缩略（喂 glance-track-thumb 通用模板 gps 模式）
-- 输出列: v0(lon) v1(lat) breaks(1=新段起点, 首点恒 1)
-- 抽稀：按 row_number 每 N 点取 1（3635 点取满月≤300 点时 N=12；模板不关心点数）
-- 无 GPS 活动时返回空帧（模板走无轨迹占位）。
WITH picked AS (
  SELECT id FROM activity.session WHERE has_gps ORDER BY started_at DESC LIMIT 1
),
pts AS (
  SELECT lat, lon,
         row_number() OVER (ORDER BY observed_at) AS rn
  FROM geo.track_points
  WHERE session_id = (SELECT id FROM picked)
)
SELECT lon AS v0, lat AS v1,
       CASE WHEN rn % 12 = 1 THEN 1 ELSE 0 END AS breaks
FROM pts
WHERE rn % 12 = 1 OR rn = (SELECT max(rn) FROM pts)
ORDER BY rn;
