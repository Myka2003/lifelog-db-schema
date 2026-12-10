-- 最近活动列表（喂 glance-list-strip / track-vector 签名行）
-- 输出列: sid(会话ID) t(名称) o(类型) y(日期) dist_m dur_s avg_hr max_hr cal has_gps pts(轨迹点数)
-- 点列不在此查询：签名图由 track-thumb-recent/hr 按 sid 取（列表行点击→详情）
SELECT
  s.id AS sid,
  coalesce(nullif(split_part(s.activity_name, ' - ', 2), ''), s.activity_name, s.activity_type) AS t,
  s.activity_type AS o,
  s.local_date::text AS y,
  round(s.distance_m) AS dist_m,
  round(s.duration_s) AS dur_s,
  round(s.avg_hr) AS avg_hr,
  round(s.max_hr) AS max_hr,
  round(s.calories) AS cal,
  s.has_gps AS has_gps,
  (SELECT count(*) FROM geo.track_points tp WHERE tp.session_id = s.id) AS pts
FROM activity.session s
ORDER BY s.started_at DESC
LIMIT 30;
