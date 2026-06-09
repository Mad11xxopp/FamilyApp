-- Activities module for Family Hub production PostgreSQL.
-- Apply after 001_family_scope_schema.sql:
--   psql "$DATABASE_URL" -f backend/migrations/postgres/002_activities.sql

CREATE TABLE IF NOT EXISTS activities (
  id          BIGSERIAL PRIMARY KEY,
  family_id   BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  created_by  BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title       TEXT NOT NULL,
  description TEXT,
  category    TEXT NOT NULL DEFAULT 'family',
  status      TEXT NOT NULL DEFAULT 'upcoming'
              CHECK (status IN ('upcoming','in_progress','completed')),
  image_url   TEXT,
  date        TIMESTAMPTZ NOT NULL,
  visibility  TEXT NOT NULL DEFAULT 'family',
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_activities_family_status
  ON activities(family_id, status, date);

CREATE INDEX IF NOT EXISTS idx_activities_created_by
  ON activities(family_id, created_by);

CREATE INDEX IF NOT EXISTS idx_activities_visibility_status
  ON activities(visibility, status, date);
