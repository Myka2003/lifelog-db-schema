-- Read-only reconciliation, not a new grant or query endpoint. Serving visibility is authoritative.
-- Full archive, independent of heatmap year. Replay counts each time; list-only works count zero.
WITH works AS (
  SELECT kind, jsonb_array_length(events) AS n,
         EXISTS (SELECT FROM jsonb_array_elements(events) e WHERE nullif(e->>2,'') IS NOT NULL) AS reviewed
  FROM serving.archive_media
)
SELECT coalesce(kind,'*') AS medium, sum(n) AS visits, count(*) FILTER (WHERE reviewed) AS reviewed_works
FROM works GROUP BY ROLLUP(kind) ORDER BY 1;

-- One row per published session, not per day, including activities without a track.
SELECT coalesce(kind,'*') AS category, count(*) AS sessions, count(DISTINCT day) AS days, count(DISTINCT kind) AS types
FROM serving.archive_sport GROUP BY ROLLUP(kind) ORDER BY 1;

-- Main language by repository count, never by lines, commits or projects. Include the long tail.
WITH repos AS (
  SELECT coalesce(nullif(btrim(language),''),'未标注') AS lang
  FROM serving.archive_engineering WHERE kind='repository'
)
SELECT coalesce(lang,'*') AS language, count(*) AS repositories
FROM repos GROUP BY ROLLUP(lang) ORDER BY 1;
