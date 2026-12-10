-- 活动详情·通用底座头信息: 最新一场 GPS 基本行(名称/类型/日期/距离/时长/心率/热量)
-- 与 activity-list-recent.sql 同口径(同一场时行一致); 无 GPS 活动列 has_gps=false
SELECT coalesce(nullif(split_part(activity_name, ' - ', 2), ''), activity_name, activity_type) AS t,
       activity_type AS o,
       local_date::text AS y,
       round(distance_m) AS dist_m,
       round(duration_s) AS dur_s,
       round(avg_hr) AS avg_hr,
       round(max_hr) AS max_hr,
       round(calories) AS cal,
       has_gps
FROM activity.session
WHERE has_gps
ORDER BY started_at DESC
LIMIT 1;
