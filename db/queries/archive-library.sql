-- Reconcile only already-published, visible projections. No new table, grant or preload.
WITH memberships AS (
  SELECT m.id, l->>0 AS list_id, (l->>2)::integer AS pos
  FROM serving.archive_media m CROSS JOIN LATERAL jsonb_array_elements(m.lists) l
), groups AS (
  SELECT list_id, count(*) AS n, count(DISTINCT id) AS items, count(DISTINCT pos) AS ranks
  FROM memberships GROUP BY list_id
)
SELECT count(*) AS lists, sum(n) AS links, bool_and(items=n AND ranks=n) AS unique_ranks FROM groups;

WITH visits AS (
  SELECT e->>0 AS day, (e->>1)::int AS score
  FROM serving.archive_media m CROSS JOIN LATERAL jsonb_array_elements(m.events) e
)
SELECT count(day) AS dated, count(*) FILTER (WHERE score BETWEEN 1 AND 5) AS rated,
       max(day) AS last_day FROM visits;
SELECT count(day) AS dated, count(*) FILTER (WHERE nullif(sig,'') IS NOT NULL) AS signed
FROM serving.archive_sport;
SELECT count(day) AS dated, count(*) FILTER (WHERE nullif(btrim(language),'') IS NOT NULL AND day IS NOT NULL) AS labeled
FROM serving.archive_engineering WHERE kind='repository';
