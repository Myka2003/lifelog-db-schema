-- Only aggregate activity may cross the public boundary. No account/repo/visibility/type fields.
BEGIN;
SET LOCAL lock_timeout='3s';
SET LOCAL statement_timeout='15s';
CREATE OR REPLACE VIEW serving.engineering_github_heat WITH (security_barrier=true) AS
WITH scope AS (
  SELECT r.raw_event_id,(a.captured_at AT TIME ZONE 'Asia/Shanghai')::date AS through
  FROM engineering.account a JOIN engineering.repository r USING(source,account_id)
  WHERE a.source='github' AND a.public_days AND r.approved
), daily AS (
  SELECT c.local_date AS day, sum(c.contribution_count)::integer AS n
  FROM scope s JOIN engineering.contribution_day c USING(raw_event_id)
  WHERE c.local_date <= s.through GROUP BY c.local_date
), bounds AS (
  SELECT date_trunc('year',min(day)::timestamp)::date AS first_day,(SELECT min(through) FROM scope) AS last_day FROM daily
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
