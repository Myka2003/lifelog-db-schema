-- List 总览拼条（喂 glance-list-strip 通用模板；改 medium 即可复用四媒介）
-- 输出列顺序即模板契约: lt c0..c4 ln la lu（前 5 张封面各一列，LEFT JOIN 视图取序；无图为空串跳过该格）
SELECT r.doulist_title AS lt,
       (array_agg(w.cover_url ORDER BY r.rank))[1] AS c0,
       (array_agg(w.cover_url ORDER BY r.rank))[2] AS c1,
       (array_agg(w.cover_url ORDER BY r.rank))[3] AS c2,
       (array_agg(w.cover_url ORDER BY r.rank))[4] AS c3,
       (array_agg(w.cover_url ORDER BY r.rank))[5] AS c4,
       count(DISTINCT r.entity_id) AS ln,
       '' AS la,
       'https://movie.douban.com/doulist/' || r.doulist_id || '/' AS lu
FROM core.ranking r
LEFT JOIN serving.work_cover w ON w.entity_id = r.entity_id
WHERE r.medium = 'film'   -- ← 改这里换媒介: film/music/game/book
GROUP BY r.doulist_id, r.doulist_title
ORDER BY min(r.rank);
