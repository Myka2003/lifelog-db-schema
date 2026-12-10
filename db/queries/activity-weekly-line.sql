-- 周训练量折线（喂 glance-line 通用模板；单系列：周时长·小时）
-- 输出列: x(周一日期) s0(周时长·小时) lb(悬停明细)
-- 口径：按 started_at 的自然周（周一起）聚合 duration_s；x 取周一日期文本。
SELECT
  to_char(date_trunc('week', local_date::timestamp), 'YYYY-MM-DD') AS x,
  round(sum(duration_s) / 3600.0, 1) AS s0,
  (round(sum(duration_s) / 3600.0, 1)::text || ' 小时 · ' || count(*)::text || ' 场') AS lb
FROM activity.session
GROUP BY x
ORDER BY x;
