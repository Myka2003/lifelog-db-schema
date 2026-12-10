-- 文娱四系列日聚合（喂 glance-heatmap 通用模板；列序即颜色顺序：film/music/game/book）
-- 输出列: d w wd n(当日总量) s0(film) s1(music) s2(game) s3(book) lb(悬停明细, 按媒介分行)
-- 权重 s* = 当天各媒介条数（opacity 锚点）；窗口 = 全历史自然年（Jan1 周一 .. Dec31 周日），每年固定 53 周框架。
-- 模板按年份分面板渲染（lifelog-years）。通用模板见 Myka2003/glance-heatmap。
WITH win AS (
  SELECT (date_trunc('week', date_trunc('year', (SELECT min(local_date) FROM media.consume WHERE deleted_at IS NULL)))::date) AS start_d,
         ((date_trunc('week', date_trunc('year', CURRENT_DATE) + INTERVAL '1 year' - INTERVAL '1 day') + INTERVAL '6 days')::date) AS end_d
),
days AS (
  SELECT (w.start_d + g) AS d FROM win w, generate_series(0, 3000) g WHERE (w.start_d + g) <= w.end_d
),
agg AS (
  SELECT c.local_date AS d, c.medium, count(*) AS n,
         string_agg(e.title, chr(10) ORDER BY c.consumed_at) AS titles
  FROM media.consume c JOIN core.entity e ON e.id = c.subject_id
  WHERE c.deleted_at IS NULL AND c.local_date >= (SELECT start_d FROM win)
  GROUP BY c.local_date, c.medium
)
SELECT days.d::text AS d,
       floor(((days.d - (SELECT start_d FROM win))::int) / 7) AS w,
       (extract(isodow from days.d)::int - 1) AS wd,
       coalesce(sum(a.n), 0) AS n,
       coalesce(sum(a.n) FILTER (WHERE a.medium='film'),0) AS s0,
       coalesce(sum(a.n) FILTER (WHERE a.medium='music'),0) AS s1,
       coalesce(sum(a.n) FILTER (WHERE a.medium='game'),0) AS s2,
       coalesce(sum(a.n) FILTER (WHERE a.medium='book'),0) AS s3,
       coalesce(string_agg(CASE a.medium WHEN 'film' THEN '🎬 ' || a.titles WHEN 'music' THEN '🎵 ' || a.titles WHEN 'game' THEN '🎮 ' || a.titles WHEN 'book' THEN '📚 ' || a.titles END, chr(10)), '') AS lb
FROM days LEFT JOIN agg a ON a.d = days.d
GROUP BY days.d
ORDER BY days.d;
