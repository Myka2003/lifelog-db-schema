-- Supersedes the approved-subset heatmap only. No change to repository publication.
BEGIN;
SET LOCAL lock_timeout='3s';
GRANT EXECUTE ON FUNCTION engineering.ingest_profile(jsonb) TO engineering_ingest;
CREATE OR REPLACE VIEW serving.engineering_github_heat WITH (security_barrier=true) AS
WITH profile AS (
 SELECT e.payload,(a.captured_at AT TIME ZONE 'Asia/Shanghai')::date AS through
 FROM engineering.account a JOIN raw.external_event e ON e.id=a.profile_event_id AND e.source=a.source
    AND e.kind='profile.v2' AND e.external_id=a.account_id WHERE a.source='github' AND a.public_days
),daily AS (
 SELECT (d->>0)::date AS day,(d->>1)::int AS n FROM profile,LATERAL jsonb_array_elements(payload->'days') d
), bounds AS (
 SELECT date_trunc('year',min(day)::timestamp)::date AS first_day,(SELECT through FROM profile) AS last_day FROM daily
), days AS (
  SELECT first_day+i AS day FROM bounds,generate_series(0,last_day-first_day) i
)
-- Reserve 54 distinct weeks per calendar year to avoid adjacent-year cells in partial weeks.
SELECT to_char(day,'YYYY-MM-DD') AS d,
       (extract(year FROM day)::int-1970)*54 + (day-date_trunc('week',date_trunc('year',day::timestamp))::date)/7 AS w,
       extract(isodow FROM day)::int-1 AS wd,
  coalesce(n,0) AS n,coalesce(n,0) AS s0,''::text AS lb
FROM days LEFT JOIN daily USING(day);

CREATE OR REPLACE VIEW serving.engineering_github_years WITH (security_barrier=true) AS
WITH numbered AS (
  SELECT left(d,4) AS y,d,n,sum((n=0)::int) OVER (PARTITION BY left(d,4) ORDER BY d) AS run
  FROM serving.engineering_github_heat
), runs AS (
  SELECT y,run,sum(n) AS total,count(*) FILTER(WHERE n>0) AS active,max(d) AS through FROM numbered GROUP BY y,run
)
SELECT y,sum(total)::int AS total,sum(active)::int AS active,max(active)::int AS longest,max(through) AS through
FROM runs GROUP BY y;
REVOKE ALL ON serving.engineering_github_heat,serving.engineering_github_years FROM PUBLIC;
GRANT SELECT ON serving.engineering_github_heat,serving.engineering_github_years TO glance_public;
COMMIT;
