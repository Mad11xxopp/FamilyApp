-- Family Hub production schema for PostgreSQL.
-- Apply with:
--   psql "$DATABASE_URL" -f backend/migrations/postgres/001_family_scope_schema.sql

CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS families (
  id          BIGSERIAL PRIMARY KEY,
  code        TEXT UNIQUE NOT NULL,
  name        TEXT NOT NULL DEFAULT 'Family',
  created_by  BIGINT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS users (
  id          BIGSERIAL PRIMARY KEY,
  family_id   BIGINT REFERENCES families(id) ON DELETE SET NULL,
  email       TEXT UNIQUE NOT NULL,
  firebase_uid TEXT,
  password    TEXT NOT NULL,
  name        TEXT NOT NULL,
  first_name  TEXT,
  last_name   TEXT,
  birth_year  INTEGER,
  phone       TEXT,
  role        TEXT NOT NULL DEFAULT 'Parent'
              CHECK (role IN ('Parent','Child','Caregiver','Admin')),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'families_created_by_fk'
  ) THEN
    ALTER TABLE families
      ADD CONSTRAINT families_created_by_fk
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL;
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS family_members (
  id          BIGSERIAL PRIMARY KEY,
  family_id   BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role        TEXT NOT NULL DEFAULT 'Parent'
              CHECK (role IN ('Parent','Child','Caregiver','Admin')),
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (family_id, user_id)
);

CREATE TABLE IF NOT EXISTS schedule (
  id           BIGSERIAL PRIMARY KEY,
  family_id    BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  user_id      BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title        TEXT NOT NULL,
  description  TEXT,
  date         TEXT NOT NULL,
  time         TEXT,
  category     TEXT,
  child_name   TEXT,
  participants TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS budget (
  id          BIGSERIAL PRIMARY KEY,
  family_id   BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name        TEXT NOT NULL,
  category    TEXT,
  amount      NUMERIC(12, 2) NOT NULL DEFAULT 0,
  type        TEXT NOT NULL DEFAULT 'expense'
              CHECK (type IN ('expense','income','goal')),
  date        TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS health (
  id          BIGSERIAL PRIMARY KEY,
  family_id   BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_name  TEXT NOT NULL,
  record_type TEXT NOT NULL
              CHECK (record_type IN ('medication','illness','appointment','note',
                                     'allergy','vaccination','doctorNote')),
  title       TEXT NOT NULL,
  description TEXT,
  date        TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS chores (
  id              BIGSERIAL PRIMARY KEY,
  family_id       BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  parent_id       BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  assigned_to_id  BIGINT REFERENCES users(id) ON DELETE SET NULL,
  title           TEXT NOT NULL,
  description     TEXT,
  frequency       TEXT DEFAULT 'once'
                  CHECK (frequency IN ('once','daily','weekly','monthly')),
  due_date        TEXT,
  reward_amount   NUMERIC(12, 2) DEFAULT 0,
  is_completed    BOOLEAN DEFAULT false,
  completed_at    TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS allowance (
  id              BIGSERIAL PRIMARY KEY,
  family_id       BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  child_id        BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  parent_id       BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  weekly_amount   NUMERIC(12, 2) DEFAULT 0,
  current_balance NUMERIC(12, 2) DEFAULT 0,
  month_earned    NUMERIC(12, 2) DEFAULT 0,
  month_spent     NUMERIC(12, 2) DEFAULT 0,
  last_credited   TEXT,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (family_id, child_id)
);

CREATE TABLE IF NOT EXISTS allowance_transactions (
  id                  BIGSERIAL PRIMARY KEY,
  family_id           BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  allowance_id        BIGINT NOT NULL REFERENCES allowance(id) ON DELETE CASCADE,
  type                TEXT NOT NULL CHECK (type IN ('credit','debit','chore_completion')),
  amount              NUMERIC(12, 2) NOT NULL,
  description         TEXT,
  chore_id            BIGINT REFERENCES chores(id) ON DELETE SET NULL,
  transaction_date    TEXT NOT NULL,
  created_at          TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS pickup_routes (
  id            BIGSERIAL PRIMARY KEY,
  family_id     BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  created_by    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_id      BIGINT,
  child_name    TEXT,
  title         TEXT NOT NULL,
  origin        TEXT NOT NULL,
  destination   TEXT NOT NULL,
  pickup_time   TEXT,
  dropoff_time  TEXT,
  driver_name   TEXT,
  driver_phone  TEXT,
  days          TEXT,
  notes         TEXT,
  is_active     BOOLEAN DEFAULT true,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS emergency_contacts (
  id            BIGSERIAL PRIMARY KEY,
  family_id     BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  created_by    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_id      BIGINT,
  child_name    TEXT,
  name          TEXT NOT NULL,
  relationship  TEXT,
  phone         TEXT NOT NULL,
  email         TEXT,
  notes         TEXT,
  priority      INTEGER DEFAULT 0,
  can_pickup    BOOLEAN DEFAULT false,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS audit_log (
  id           BIGSERIAL PRIMARY KEY,
  family_id    BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  actor_id     BIGINT REFERENCES users(id) ON DELETE SET NULL,
  actor_role   TEXT,
  action       TEXT NOT NULL,
  entity_type  TEXT NOT NULL,
  entity_id    TEXT,
  metadata     JSONB,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS allowance_limits (
  id                       BIGSERIAL PRIMARY KEY,
  family_id                BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  child_id                 BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  allowance_id             BIGINT REFERENCES allowance(id) ON DELETE SET NULL,
  daily_limit              NUMERIC(12, 2),
  weekly_limit             NUMERIC(12, 2),
  monthly_limit            NUMERIC(12, 2),
  single_purchase_limit    NUMERIC(12, 2),
  blocked_categories       TEXT,
  requires_parent_approval BOOLEAN DEFAULT false,
  created_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (family_id, child_id)
);

CREATE TABLE IF NOT EXISTS encrypted_health_backups (
  id                BIGSERIAL PRIMARY KEY,
  family_id         BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  created_by        BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_id          BIGINT,
  child_name        TEXT,
  encrypted_payload TEXT NOT NULL,
  payload_version   TEXT DEFAULT 'enc:v1',
  key_id            TEXT,
  device_id         TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS sync_items (
  id          BIGSERIAL PRIMARY KEY,
  family_id   BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  module      TEXT NOT NULL,
  local_id    TEXT,
  remote_id   TEXT NOT NULL,
  operation   TEXT NOT NULL CHECK (operation IN ('create','update','delete','upsert')),
  payload     JSONB,
  actor_id    BIGINT REFERENCES users(id) ON DELETE SET NULL,
  device_id   TEXT,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  deleted_at  TIMESTAMPTZ,
  UNIQUE (family_id, module, remote_id)
);

CREATE TABLE IF NOT EXISTS documents (
  id             BIGSERIAL PRIMARY KEY,
  family_id      BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  uploaded_by    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_id       BIGINT,
  member_name    TEXT,
  folder_name    TEXT,
  title          TEXT NOT NULL,
  category       TEXT NOT NULL DEFAULT 'other',
  file_name      TEXT NOT NULL,
  file_type      TEXT NOT NULL DEFAULT 'other'
                 CHECK (file_type IN ('pdf','photo','image','other')),
  storage_path   TEXT NOT NULL,
  mime_type      TEXT,
  size_bytes     BIGINT,
  notes          TEXT,
  protected      BOOLEAN DEFAULT true,
  sync_status    TEXT NOT NULL DEFAULT 'pending',
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS notification_reminders (
  id              BIGSERIAL PRIMARY KEY,
  family_id       BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  created_by      BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_id        BIGINT,
  assigned_to_id  BIGINT REFERENCES users(id) ON DELETE SET NULL,
  title           TEXT NOT NULL,
  message         TEXT,
  reminder_type   TEXT NOT NULL DEFAULT 'general',
  scheduled_at    TIMESTAMPTZ NOT NULL,
  lead_minutes    INTEGER NOT NULL DEFAULT 0,
  repeat_rule     TEXT NOT NULL DEFAULT 'none'
                  CHECK (repeat_rule IN ('none','daily','weekly','monthly')),
  channel         TEXT NOT NULL DEFAULT 'push'
                  CHECK (channel IN ('push','in_app','both')),
  is_enabled      BOOLEAN DEFAULT true,
  last_sent_at    TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS notification_tokens (
  id          BIGSERIAL PRIMARY KEY,
  family_id   BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  user_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_id   TEXT,
  fcm_token   TEXT NOT NULL,
  platform    TEXT,
  is_active   BOOLEAN DEFAULT true,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, device_id)
);

CREATE INDEX IF NOT EXISTS idx_users_family_id ON users(family_id);
CREATE INDEX IF NOT EXISTS idx_family_members_family ON family_members(family_id);
CREATE INDEX IF NOT EXISTS idx_users_firebase_uid ON users(firebase_uid);
CREATE INDEX IF NOT EXISTS idx_schedule_family ON schedule(family_id, date);
CREATE INDEX IF NOT EXISTS idx_budget_family ON budget(family_id, date);
CREATE INDEX IF NOT EXISTS idx_health_family ON health(family_id, child_name);
CREATE INDEX IF NOT EXISTS idx_chores_family ON chores(family_id, assigned_to_id);
CREATE INDEX IF NOT EXISTS idx_allowance_family ON allowance(family_id, child_id);
CREATE INDEX IF NOT EXISTS idx_allowance_transactions_family ON allowance_transactions(family_id, allowance_id);
CREATE INDEX IF NOT EXISTS idx_pickup_routes_family ON pickup_routes(family_id, child_id);
CREATE INDEX IF NOT EXISTS idx_emergency_contacts_family ON emergency_contacts(family_id, child_id);
CREATE INDEX IF NOT EXISTS idx_audit_log_family ON audit_log(family_id, created_at);
CREATE INDEX IF NOT EXISTS idx_allowance_limits_family ON allowance_limits(family_id, child_id);
CREATE INDEX IF NOT EXISTS idx_health_backups_family ON encrypted_health_backups(family_id, child_id);
CREATE INDEX IF NOT EXISTS idx_sync_items_family ON sync_items(family_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_documents_family ON documents(family_id, child_id, folder_name);
CREATE INDEX IF NOT EXISTS idx_notification_reminders_family ON notification_reminders(family_id, scheduled_at);
CREATE INDEX IF NOT EXISTS idx_notification_tokens_family ON notification_tokens(family_id, user_id);
