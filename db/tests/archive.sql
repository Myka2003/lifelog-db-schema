-- Contract tests on an isolated branch with production-like data. No mutations persist.
BEGIN;
DO $$
DECLARE n int; rid text; prior int;
BEGIN
 ASSERT NOT EXISTS(SELECT FROM pg_class c JOIN pg_namespace ns ON ns.oid=c.relnamespace
   WHERE (ns.nspname IN ('activity','geo','engineering','raw') OR c.relname='archive_entry') AND c.relkind IN ('r','v','m','p')
   AND has_any_column_privilege('glance_public',c.oid,'SELECT'));
 ASSERT NOT EXISTS(SELECT FROM serving.archive_media GROUP BY id HAVING count(*)>1);
 ASSERT (SELECT count(*) FROM serving.archive_sport)=(SELECT count(*) FROM activity.session);
 ASSERT (SELECT count(*) FROM serving.archive_sport)=(SELECT count(distinct id) FROM serving.archive_sport);
 ASSERT NOT EXISTS(SELECT FROM serving.archive_sport WHERE jsonb_array_length(samples)>64 OR length(sig)>520);
 ASSERT NOT EXISTS(SELECT FROM serving.archive_media WHERE jsonb_array_length(events)=0 AND jsonb_array_length(lists)=0);
 SELECT sum(jsonb_array_length(events)) INTO n FROM serving.archive_media;
 ASSERT n=(SELECT count(*) FROM media.consume WHERE deleted_at IS NULL);
 ASSERT (SELECT sum(jsonb_array_length(lists)) FROM serving.archive_media)=(SELECT count(*) FROM core.ranking);
 SELECT count(*) INTO prior FROM serving.archive_engineering WHERE kind='repository';
 ASSERT prior>0;
 SELECT repository_id INTO STRICT rid FROM engineering.repository_card WHERE slug='glance';
 UPDATE engineering.repository SET is_private=true WHERE repository_id=rid;
 ASSERT (SELECT count(*) FROM serving.archive_engineering WHERE kind='repository')=prior-1;
 ASSERT NOT EXISTS(SELECT FROM serving.archive_engineering t WHERE t.title='glance' OR t.related::text LIKE '%"glance"%');
 UPDATE serving.archive_entry SET visible=false;
 ASSERT NOT EXISTS(SELECT FROM serving.archive_media);
 ASSERT NOT EXISTS(SELECT FROM serving.archive_sport);
 ASSERT NOT EXISTS(SELECT FROM serving.archive_engineering);
END $$;
ROLLBACK;
