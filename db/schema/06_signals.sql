-- Immutable, non-geographic sensor series. Raw payloads and activity.session are not rewritten.
BEGIN;
SET LOCAL lock_timeout='3s';
CREATE SCHEMA IF NOT EXISTS activity;
CREATE TABLE IF NOT EXISTS activity.signal_version(
  session_id bigint NOT NULL, fingerprint text NOT NULL, source text NOT NULL,
  original_id text NOT NULL, started_at timestamptz NOT NULL, duration_s numeric,
  raw_id bigint REFERENCES raw.external_event(id),summary_id bigint REFERENCES raw.external_event(id),
  basis text NOT NULL CHECK(basis IN ('recorded','linked','observed','linked_observed')),
  mean_hr integer, peak_hr integer,
  readings jsonb NOT NULL CHECK(jsonb_typeof(readings)='array'),
  preview jsonb NOT NULL CHECK(jsonb_array_length(preview)<=64),
  created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  PRIMARY KEY(session_id,fingerprint)
);
CREATE TABLE IF NOT EXISTS activity.signal_current(
  session_id bigint PRIMARY KEY, fingerprint text NOT NULL,
  FOREIGN KEY(session_id,fingerprint) REFERENCES activity.signal_version(session_id,fingerprint)
);
REVOKE ALL ON activity.signal_current,activity.signal_version FROM PUBLIC;
COMMENT ON COLUMN activity.signal_version.readings IS 'v1: [elapsed seconds, heart rate bpm, speed m/s, elevation m, cumulative distance m]; missing stays null';
COMMIT;
