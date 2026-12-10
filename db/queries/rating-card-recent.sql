-- 评分卡 recent+stats（喂 glance-rating-card 通用模板；改 medium 即可复用四媒介）
-- 封面走 serving 视图 LEFT JOIN，缺图为空串走模板占位块。
-- recent 输出列顺序即模板契约 t/o/y/cr/pf/s/cm/u/cov；stats 输出 total/avg。
SELECT e.title AS t,
       coalesce(e.original_title,'') AS o,
       coalesce(extract(year from e.release_date)::text,'') AS y,
       coalesce(e.creator,'') AS cr,
       coalesce(e.platform,'') AS pf,
       r.rating AS s,
       coalesce(r.comment,'') AS cm,
       e.url AS u,
       coalesce(w.cover_url,'') AS cov
FROM media.consume c
JOIN core.entity e ON e.id = c.subject_id
JOIN media.review r ON r.consume_id = c.id
LEFT JOIN serving.work_cover w ON w.entity_id = e.id
WHERE c.deleted_at IS NULL AND c.medium = 'film'   -- ← 改这里换媒介: film/music/game/book
ORDER BY c.local_date DESC, c.id DESC
LIMIT 5;

-- 头部统计（总数 + 平均分）
SELECT count(*) AS total, round(avg(r.rating),2) AS avg
FROM media.consume c
JOIN media.review r ON r.consume_id = c.id
WHERE c.deleted_at IS NULL AND c.medium = 'film';
