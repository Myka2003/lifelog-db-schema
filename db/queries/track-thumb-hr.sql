-- 室内活动强度波形缩略（喂 glance-track-thumb 通用模板 hr 模式）
-- 输出列: v0(心率) v1(恒0) breaks(恒0, 首点 1)
-- 取最近一场无 GPS 活动的心率序列（track_points.hr 有值时）；无逐秒心率则为空帧。
WITH picked AS (
  SELECT id FROM activity.session
  WHERE NOT has_gps AND id IN (SELECT DISTINCT session_id FROM geo.track_points WHERE hr IS NOT NULL)
  ORDER BY started_at DESC LIMIT 1
),
pts AS (
  SELECT hr, row_number() OVER (ORDER BY observed_at) AS rn
  FROM geo.track_points
  WHERE session_id = (SELECT id FROM picked) AND hr IS NOT NULL
)
SELECT hr AS v0, 0.0::float8 AS v1, 0 AS breaks
FROM pts
ORDER BY rn;
