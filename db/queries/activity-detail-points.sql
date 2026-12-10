WITH picked AS (
  SELECT id FROM activity.session WHERE has_gps ORDER BY started_at DESC LIMIT 1
),
pts AS (
  SELECT lat, lon, hr,
         row_number() OVER (ORDER BY observed_at) AS rn,
         CASE WHEN row_number() OVER (ORDER BY observed_at) = 1 THEN 1 ELSE 0 END AS brk
  FROM geo.track_points
  WHERE session_id = (SELECT id FROM picked)
)
SELECT lon AS v0, lat AS v1, brk AS breaks,
       CASE WHEN hr IS NULL THEN '#8b949e' WHEN hr < 130 THEN '#58a6ff' WHEN hr < 150 THEN '#3fb950' WHEN hr < 165 THEN '#d29922' ELSE '#ff7b72' END AS c0
FROM pts
WHERE rn % 30 = 1
ORDER BY rn;
