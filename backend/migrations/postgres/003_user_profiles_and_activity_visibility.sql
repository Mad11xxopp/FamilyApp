-- Adds richer registration profile fields and indexes for public activities.
-- Apply after 002_activities.sql:
--   psql "$DATABASE_URL" -f backend/migrations/postgres/003_user_profiles_and_activity_visibility.sql

ALTER TABLE users ADD COLUMN IF NOT EXISTS firebase_uid TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS first_name TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS last_name TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS birth_year INTEGER;
ALTER TABLE users ADD COLUMN IF NOT EXISTS phone TEXT;

CREATE INDEX IF NOT EXISTS idx_users_firebase_uid
  ON users(firebase_uid);

CREATE INDEX IF NOT EXISTS idx_activities_visibility_status
  ON activities(visibility, status, date);
