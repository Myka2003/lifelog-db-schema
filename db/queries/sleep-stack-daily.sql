-- 睡眠分期堆叠柱（喂 glance-stackbar 通用模板；列序：deep/shallow/rem）
-- 输出列: x(睡眠日期) s0(深睡分钟) s1(浅睡分钟) s2(REM分钟) lb(悬停明细)
-- 数据源：raw.external_event 中 zepp sleep 整表 payload（派生层只读，不落新表前先用此查询）
-- 口径：仅保留总时长 > 0 的夜晚；x 为睡眠归属日期（date 列，本地日期冻结）。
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
