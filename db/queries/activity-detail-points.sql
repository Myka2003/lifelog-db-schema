-- 单场详情点列（喂 glance-track-thumb gps 模式；参数化 session_id 由 Grafana 变量/URL 透传）
-- 输出列: v0(lon) v1(lat) breaks(1=新段起点, 首点恒1) c0(该点颜色, HEX)
-- 颜色规则在数据层决定（模板不认识业务色）: 按心率分档
--   hr<130 #58a6ff / 130-149 #3fb950 / 150-164 #d29922 / >=165 #ff7b72 / 无心率 #8b949e
-- 抽稀在 SQL 做（row_number % k，建议 ≤300 点），模板只做等比缩放拼接。
WITH pts AS (
  SELECT lat, lon, hr, row_number() OVER (ORDER BY observed_at) AS rn, count(*) OVER () AS total
  FROM geo.track_points
  WHERE session_id = (SELECT id FROM activity.session WHERE has_gps ORDER BY started_at DESC LIMIT 1)  -- 默认最新场；渲染层传参时替换此子查询为 session_id = <id>
),
picked AS (
  SELECT lat, lon, hr, rn,
         CASE WHEN rn % 12 = 1 OR rn = (SELECT max(rn) FROM pts) THEN 1 ELSE 0 END AS brk
  FROM pts
  WHERE rn % 12 = 1 OR rn = (SELECT max(rn) FROM pts)
)
SELECT lon AS v0, lat AS v1, brk AS breaks,
       CASE WHEN hr IS NULL THEN '#8b949e'
            WHEN hr < 130 THEN '#58a6ff'
            WHEN hr < 150 THEN '#3fb950'
            WHEN hr < 165 THEN '#d29922'
            ELSE '#ff7b72' END AS c0
FROM picked
ORDER BY rn;
