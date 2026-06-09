-- Doctor role, verification, and child medical access workflow.

ALTER TABLE users
  ADD COLUMN IF NOT EXISTS doctor_status TEXT;

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'users_role_check'
  ) THEN
    ALTER TABLE users DROP CONSTRAINT users_role_check;
  END IF;
  ALTER TABLE users
    ADD CONSTRAINT users_role_check
    CHECK (role IN ('Parent','Child','Caregiver','Admin','Doctor'));

  IF EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'family_members_role_check'
  ) THEN
    ALTER TABLE family_members DROP CONSTRAINT family_members_role_check;
  END IF;
  ALTER TABLE family_members
    ADD CONSTRAINT family_members_role_check
    CHECK (role IN ('Parent','Child','Caregiver','Admin','Doctor'));
END $$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'users_doctor_status_check'
  ) THEN
    ALTER TABLE users
      ADD CONSTRAINT users_doctor_status_check
      CHECK (
        doctor_status IS NULL OR
        doctor_status IN ('pending_verification','approved','rejected','suspended')
      );
  END IF;
END $$;

CREATE TABLE IF NOT EXISTS doctor_profiles (
  user_id                 BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  full_name               TEXT NOT NULL,
  phone_number            TEXT,
  clinic_name             TEXT,
  specialization          TEXT,
  medical_license_number  TEXT UNIQUE NOT NULL,
  years_of_experience     INTEGER DEFAULT 0,
  city                    TEXT,
  country                 TEXT,
  status                  TEXT NOT NULL DEFAULT 'pending_verification'
                          CHECK (status IN ('pending_verification','approved','rejected','suspended')),
  rejection_reason        TEXT,
  created_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS doctor_verification_documents (
  id            BIGSERIAL PRIMARY KEY,
  doctor_id     BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  document_type TEXT NOT NULL,
  file_url      TEXT NOT NULL,
  status        TEXT NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending','approved','rejected')),
  uploaded_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS doctor_child_access (
  id                    BIGSERIAL PRIMARY KEY,
  doctor_id             BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_id              BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  family_id             BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  approved_by_parent_id BIGINT REFERENCES users(id) ON DELETE SET NULL,
  access_status         TEXT NOT NULL DEFAULT 'pending'
                        CHECK (access_status IN ('pending','approved','rejected','revoked','expired')),
  allowed_categories    JSONB NOT NULL DEFAULT '[]'::jsonb,
  expires_at            TIMESTAMPTZ,
  created_at            TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at            TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS doctor_notes (
  id                BIGSERIAL PRIMARY KEY,
  doctor_id         BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  child_id          BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  family_id         BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  appointment_id    BIGINT,
  title             TEXT NOT NULL,
  symptoms          TEXT,
  diagnosis         TEXT,
  treatment_plan    TEXT,
  prescriptions     TEXT,
  recommendations   TEXT,
  parent_response   TEXT,
  follow_up_date    TIMESTAMPTZ,
  attachments       JSONB NOT NULL DEFAULT '[]'::jsonb,
  encrypted_payload TEXT,
  created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at        TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS medical_files (
  id             BIGSERIAL PRIMARY KEY,
  family_id      BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  child_id       BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  uploaded_by    BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  file_name      TEXT NOT NULL,
  file_url       TEXT NOT NULL,
  file_type      TEXT,
  appointment_id BIGINT,
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS doctor_verification_logs (
  id          BIGSERIAL PRIMARY KEY,
  doctor_id   BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  admin_id    BIGINT REFERENCES users(id) ON DELETE SET NULL,
  action      TEXT NOT NULL,
  reason      TEXT,
  metadata    JSONB,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE doctor_notes
  ADD COLUMN IF NOT EXISTS parent_response TEXT;

CREATE INDEX IF NOT EXISTS idx_doctor_profiles_status
  ON doctor_profiles(status, specialization);
CREATE INDEX IF NOT EXISTS idx_doctor_access_doctor
  ON doctor_child_access(doctor_id, access_status, expires_at);
CREATE INDEX IF NOT EXISTS idx_doctor_access_family
  ON doctor_child_access(family_id, child_id, access_status);
CREATE INDEX IF NOT EXISTS idx_doctor_notes_child
  ON doctor_notes(family_id, child_id, created_at);
CREATE INDEX IF NOT EXISTS idx_medical_files_child
  ON medical_files(family_id, child_id, created_at);
