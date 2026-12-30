-- Explicit owner action. Re-running will never re-publish hidden entries.
BEGIN;
INSERT INTO serving.archive_entry(kind,source_key,visible)
SELECT 'work',subject_id,true FROM media.consume WHERE deleted_at IS NULL AND source='douban'
UNION SELECT 'work',entity_id,true FROM core.ranking
UNION SELECT 'list',doulist_id,true FROM core.ranking
UNION SELECT 'session',id::text,true FROM activity.session
UNION SELECT 'repository',repository_id,true FROM engineering.repository_card
UNION SELECT 'project',id,true FROM engineering.project WHERE id IN ('project:lifelog','project:grid-hero','project:diypresso')
ON CONFLICT (kind,source_key) DO NOTHING;
COMMIT;
