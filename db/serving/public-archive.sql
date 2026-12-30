-- Domain contracts. Never expose the publication registry or the underlying identities.
BEGIN;
SET LOCAL lock_timeout='3s';
CREATE OR REPLACE VIEW serving.archive_media WITH (security_barrier=true) AS
WITH log AS (
 SELECT c.subject_id, (array_agg(c.medium ORDER BY c.local_date DESC,c.id DESC))[1] AS medium,
   max(c.local_date) AS last_day,
   jsonb_agg(jsonb_build_array(to_char(c.local_date,'YYYY-MM-DD'),r.rating,nullif(r.comment,''))
      ORDER BY c.local_date DESC,c.id DESC) AS events
 FROM media.consume c LEFT JOIN media.review r ON r.consume_id=c.id AND r.subject_id=c.subject_id
 WHERE c.deleted_at IS NULL AND c.source='douban' GROUP BY c.subject_id
), membership AS (
 SELECT k.entity_id, min(k.medium) AS medium,
   jsonb_agg(jsonb_build_array(a.public_id,k.doulist_title,k.rank) ORDER BY k.rank,a.public_id) AS lists
 FROM core.ranking k JOIN serving.archive_entry a ON a.kind='list' AND a.visible AND a.source_key=k.doulist_id
 GROUP BY k.entity_id
)
SELECT p.public_id::text AS id,coalesce(l.medium,m.medium) AS kind,e.title,e.original_title AS original,
 to_char(e.release_date,'YYYY') AS year,e.creator,e.platform,e.url,w.cover_url AS cov,
 coalesce(l.events,'[]') AS events,coalesce(m.lists,'[]') AS lists
FROM serving.archive_entry p JOIN core.entity e ON p.source_key=e.id
LEFT JOIN log l ON l.subject_id=e.id LEFT JOIN membership m ON m.entity_id=e.id
LEFT JOIN serving.work_cover w ON w.entity_id=e.id
WHERE p.kind='work' AND p.visible AND (l.subject_id IS NOT NULL OR m.entity_id IS NOT NULL);

CREATE OR REPLACE VIEW serving.archive_sport WITH (security_barrier=true) AS
WITH visible AS (
 SELECT a.public_id,s.id,s.activity_type,s.started_at,s.local_date,s.distance_m,s.duration_s,s.avg_hr,s.max_hr,s.calories,
        sv.mean_hr,sv.peak_hr,sv.preview,sv.basis
 FROM activity.session s JOIN serving.archive_entry a ON a.kind='session' AND a.visible AND a.source_key=s.id::text
 LEFT JOIN activity.signal_current cur ON cur.session_id=s.id
 LEFT JOIN activity.signal_version sv ON sv.session_id=s.id AND sv.fingerprint=cur.fingerprint
   AND sv.source=s.source AND sv.original_id=s.external_id AND s.started_at=sv.started_at AND s.duration_s=sv.duration_s
), numbered AS (
 SELECT g.session_id,g.lon,g.lat,g.hr,g.speed_mps,g.elevation_m,g.distance_m,
   extract(epoch FROM g.observed_at-min(g.observed_at) OVER w) AS seconds,
   row_number() OVER(PARTITION BY g.session_id ORDER BY g.observed_at,g.id) AS rn, count(*) OVER w AS n
 FROM geo.track_points g JOIN visible v ON g.session_id=v.id
 WHERE g.hr IS NOT NULL OR g.speed_mps IS NOT NULL OR g.elevation_m IS NOT NULL OR (g.lon IS NOT NULL AND g.lat IS NOT NULL)
 WINDOW w AS (PARTITION BY g.session_id)
), sample AS MATERIALIZED (
 SELECT * FROM numbered WHERE (rn-1)%greatest(1,ceil((n-1)/63.0)::int)=0 OR rn=n
), series AS (
 SELECT session_id,jsonb_agg(jsonb_build_array(round(seconds/60,2),round(hr),
  CASE WHEN speed_mps>0 THEN round(1000.0/speed_mps/60,2) END,round(elevation_m),round(distance_m/1000.0,2))
  ORDER BY rn) FILTER(WHERE hr IS NOT NULL OR speed_mps>0 OR elevation_m IS NOT NULL) AS samples
 FROM sample GROUP BY session_id
), normalized AS (
 SELECT session_id,rn,lon,lat, min(lon) OVER w AS x0,max(lat) OVER w AS y0,
    max(lon) OVER w-min(lon) OVER w AS dx,max(lat) OVER w-min(lat) OVER w AS dy
 FROM sample WHERE lon IS NOT NULL AND lat IS NOT NULL
 WINDOW w AS (PARTITION BY session_id)
), paths AS (
 SELECT session_id,'M'||string_agg(
   round(126+216*(lon-x0-dx/2)/greatest(dx,dy))::int::text||','||
   round(126+216*(y0-lat-dy/2)/greatest(dx,dy))::int::text,'L' ORDER BY rn) AS sig
 FROM normalized WHERE greatest(dx,dy)>0 GROUP BY session_id HAVING count(*)>=2
)
SELECT v.public_id::text AS id,CASE v.activity_type
 WHEN 'running' THEN '跑步' WHEN 'treadmill_running' THEN '室内跑步' WHEN 'strength_training' THEN '力量训练'
 WHEN 'elliptical' THEN '椭圆机' WHEN 'walking' THEN '步行' WHEN 'cycling' THEN '骑行' WHEN 'swimming' THEN '游泳'
 WHEN 'stair_stepper' THEN '登阶' WHEN 'hiking' THEN '徒步' ELSE '运动' END AS kind,
 to_char(v.local_date,'YYYY-MM-DD') AS day, row_number() OVER(ORDER BY v.started_at DESC,v.id DESC)::int AS pos,
 round(v.distance_m)::int AS meters,round(v.duration_s)::int AS seconds,coalesce(round(v.avg_hr)::int,v.mean_hr) AS hr,
 coalesce(round(v.max_hr)::int,v.peak_hr) AS peak,round(v.calories)::int AS kcal,coalesce(p.sig,'') AS sig,
 coalesce(v.preview,s.samples,'[]') AS samples,v.basis
FROM visible v LEFT JOIN paths p ON p.session_id=v.id LEFT JOIN series s ON s.session_id=v.id;

CREATE OR REPLACE VIEW serving.archive_engineering WITH (security_barrier=true) AS
WITH repos AS (
 SELECT a.public_id::text AS id,c.slug,c.language,c.created_on,c.summary,c.source,c.repository_id
 FROM engineering.repository_card c JOIN engineering.repository r USING(source,repository_id)
 JOIN engineering.account u ON r.source=u.source AND r.account_id=u.account_id
 JOIN serving.archive_entry a ON a.kind='repository' AND a.source_key=c.repository_id AND a.visible
 WHERE r.approved AND r.is_private IS FALSE AND u.public_days AND c.source='github'
), projects AS (
 SELECT a.public_id::text AS id,p.id AS source_id,p.title,p.summary
 FROM engineering.project p JOIN serving.archive_entry a ON a.kind='project' AND a.source_key=p.id AND a.visible
), pairs AS (
 SELECT p.id AS project,p.title,r.id AS repo,r.slug,r.created_on
 FROM engineering.project_repository pr JOIN repos r USING(source,repository_id) JOIN projects p ON p.source_id=pr.project_id
)
SELECT id,'repository'::text AS kind,slug AS title,summary,language,to_char(created_on,'YYYY-MM-DD') AS day,
 'https://github.com/Myka2003/'||slug AS url,
 coalesce((SELECT jsonb_agg(jsonb_build_array(project,title) ORDER BY title) FROM pairs WHERE repo=r.id),'[]') AS related
FROM repos r
UNION ALL
SELECT p.id,'project',p.title,p.summary,NULL,NULL,NULL,
 (SELECT jsonb_agg(jsonb_build_array(repo,slug) ORDER BY slug) FROM pairs WHERE project=p.id)
FROM projects p WHERE EXISTS(SELECT FROM pairs WHERE project=p.id);
REVOKE ALL ON serving.archive_media,serving.archive_sport,serving.archive_engineering FROM PUBLIC;
GRANT SELECT ON serving.archive_media,serving.archive_sport,serving.archive_engineering TO glance_public;
COMMIT;
