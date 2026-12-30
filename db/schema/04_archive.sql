-- Stable publication identities, not new IDs for the underlying domain records.
BEGIN;
SET LOCAL lock_timeout='3s';
CREATE SCHEMA IF NOT EXISTS serving;
CREATE TABLE IF NOT EXISTS serving.archive_entry (
  kind text NOT NULL CHECK(kind IN ('work','list','session','repository','project')),
  source_key text NOT NULL,
  public_id uuid NOT NULL UNIQUE DEFAULT gen_random_uuid(),
  visible boolean NOT NULL DEFAULT false,
  registered_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY(kind,source_key)
);
COMMENT ON TABLE serving.archive_entry IS 'Private publication registry. Never send source_key to a client. Keep tombstones to preserve public URLs.';
CREATE TABLE IF NOT EXISTS engineering.repository_card (
  source text NOT NULL CHECK(source='github'), repository_id text NOT NULL,
  slug text NOT NULL UNIQUE CHECK(slug ~ '^[a-zA-Z0-9_-]+$'),
  language text, created_on date NOT NULL, summary text NOT NULL,
  PRIMARY KEY(source,repository_id),
  FOREIGN KEY(source,repository_id) REFERENCES engineering.repository(source,repository_id)
);
ALTER TABLE engineering.project ADD COLUMN IF NOT EXISTS summary text;
REVOKE ALL ON serving.archive_entry, engineering.repository_card FROM PUBLIC;
COMMIT;
