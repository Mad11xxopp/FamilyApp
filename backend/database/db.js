// database/db.js
// SQLite setup for the local/prototype backend.
// Production PostgreSQL schema lives in migrations/postgres.

const Database = require('better-sqlite3');
const path = require('path');

const DB_PATH = path.join(__dirname, '..', 'family_hub.db');
const DEFAULT_FAMILY_CODE = 'FAMILY-DEFAULT';

const db = new Database(DB_PATH);

db.pragma('journal_mode = WAL');
db.pragma('foreign_keys = ON');

function columnExists(table, column) {
  return db.prepare(`PRAGMA table_info(${table})`).all().some((c) => c.name === column);
}

function addColumn(table, column, definition) {
  if (!columnExists(table, column)) {
    db.exec(`ALTER TABLE ${table} ADD COLUMN ${column} ${definition}`);
  }
}

function createBaseTables() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS families (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      code        TEXT    UNIQUE NOT NULL,
      name        TEXT    NOT NULL DEFAULT 'Family',
      created_by  INTEGER,
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS users (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER,
      firebase_uid TEXT,
      email       TEXT    UNIQUE NOT NULL,
      password    TEXT    NOT NULL,
      name        TEXT    NOT NULL,
      first_name  TEXT,
      last_name   TEXT,
      birth_year  INTEGER,
      phone       TEXT,
      role        TEXT    NOT NULL DEFAULT 'Parent'
                          CHECK(role IN ('Parent','Child','Caregiver','Admin','Doctor')),
      doctor_status TEXT   DEFAULT NULL
                          CHECK(doctor_status IS NULL OR doctor_status IN ('pending_verification','approved','rejected','suspended')),
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS family_members (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER NOT NULL,
      user_id     INTEGER NOT NULL,
      role        TEXT    NOT NULL DEFAULT 'Parent'
                          CHECK(role IN ('Parent','Child','Caregiver','Admin','Doctor')),
      created_at  TEXT    DEFAULT (datetime('now')),
      UNIQUE(family_id, user_id),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS schedule (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id    INTEGER,
      user_id      INTEGER NOT NULL,
      title        TEXT    NOT NULL,
      description  TEXT,
      date         TEXT    NOT NULL,
      time         TEXT,
      category     TEXT,
      child_name   TEXT,
      participants TEXT,
      created_at   TEXT    DEFAULT (datetime('now')),
      updated_at   TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS budget (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER,
      user_id     INTEGER NOT NULL,
      name        TEXT    NOT NULL,
      category    TEXT,
      amount      REAL    NOT NULL DEFAULT 0,
      type        TEXT    NOT NULL DEFAULT 'expense'
                          CHECK(type IN ('expense','income','goal')),
      date        TEXT,
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS health (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER,
      user_id     INTEGER NOT NULL,
      child_name  TEXT    NOT NULL,
      record_type TEXT    NOT NULL
                          CHECK(record_type IN ('medication','illness','appointment','note',
                                                'allergy','vaccination','doctorNote')),
      title       TEXT    NOT NULL,
      description TEXT,
      date        TEXT,
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS chores (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id       INTEGER,
      parent_id       INTEGER NOT NULL,
      assigned_to_id  INTEGER,
      title           TEXT    NOT NULL,
      description     TEXT,
      frequency       TEXT    DEFAULT 'once'
                              CHECK(frequency IN ('once','daily','weekly','monthly')),
      due_date        TEXT,
      reward_amount   REAL    DEFAULT 0,
      is_completed    BOOLEAN DEFAULT 0,
      completed_at    TEXT,
      created_at      TEXT    DEFAULT (datetime('now')),
      updated_at      TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (parent_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (assigned_to_id) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS allowance (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id       INTEGER,
      child_id        INTEGER NOT NULL,
      parent_id       INTEGER NOT NULL,
      weekly_amount   REAL    DEFAULT 0,
      current_balance REAL    DEFAULT 0,
      month_earned    REAL    DEFAULT 0,
      month_spent     REAL    DEFAULT 0,
      last_credited   TEXT,
      created_at      TEXT    DEFAULT (datetime('now')),
      updated_at      TEXT    DEFAULT (datetime('now')),
      UNIQUE(family_id, child_id),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (child_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (parent_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS allowance_transactions (
      id                  INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id           INTEGER,
      allowance_id        INTEGER NOT NULL,
      type                TEXT    NOT NULL
                                  CHECK(type IN ('credit','debit','chore_completion')),
      amount              REAL    NOT NULL,
      description         TEXT,
      chore_id            INTEGER,
      transaction_date    TEXT    NOT NULL,
      created_at          TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (allowance_id) REFERENCES allowance(id) ON DELETE CASCADE,
      FOREIGN KEY (chore_id) REFERENCES chores(id) ON DELETE SET NULL
    );
  `);
}

function createNewFeatureTables() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS pickup_routes (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id     INTEGER NOT NULL,
      created_by    INTEGER NOT NULL,
      child_id      INTEGER,
      child_name    TEXT,
      title         TEXT    NOT NULL,
      origin        TEXT    NOT NULL,
      destination   TEXT    NOT NULL,
      pickup_time   TEXT,
      dropoff_time  TEXT,
      driver_name   TEXT,
      driver_phone  TEXT,
      days          TEXT,
      notes         TEXT,
      is_active     BOOLEAN DEFAULT 1,
      created_at    TEXT    DEFAULT (datetime('now')),
      updated_at    TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS activities (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER NOT NULL,
      created_by  INTEGER NOT NULL,
      title       TEXT    NOT NULL,
      description TEXT,
      category    TEXT    NOT NULL DEFAULT 'family',
      status      TEXT    NOT NULL DEFAULT 'upcoming'
                          CHECK(status IN ('upcoming','in_progress','completed')),
      image_url   TEXT,
      date        TEXT    NOT NULL,
      visibility  TEXT    NOT NULL DEFAULT 'family',
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS emergency_contacts (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id     INTEGER NOT NULL,
      created_by    INTEGER NOT NULL,
      child_id      INTEGER,
      child_name    TEXT,
      name          TEXT    NOT NULL,
      relationship  TEXT,
      phone         TEXT    NOT NULL,
      email         TEXT,
      notes         TEXT,
      priority      INTEGER DEFAULT 0,
      can_pickup    BOOLEAN DEFAULT 0,
      created_at    TEXT    DEFAULT (datetime('now')),
      updated_at    TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS audit_log (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id    INTEGER NOT NULL,
      actor_id     INTEGER,
      actor_role   TEXT,
      action       TEXT    NOT NULL,
      entity_type  TEXT    NOT NULL,
      entity_id    TEXT,
      metadata     TEXT,
      created_at   TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS allowance_limits (
      id                       INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id                INTEGER NOT NULL,
      child_id                 INTEGER NOT NULL,
      allowance_id             INTEGER,
      daily_limit              REAL,
      weekly_limit             REAL,
      monthly_limit            REAL,
      single_purchase_limit    REAL,
      blocked_categories       TEXT,
      requires_parent_approval BOOLEAN DEFAULT 0,
      created_at               TEXT    DEFAULT (datetime('now')),
      updated_at               TEXT    DEFAULT (datetime('now')),
      UNIQUE(family_id, child_id),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (child_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (allowance_id) REFERENCES allowance(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS encrypted_health_backups (
      id                INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id         INTEGER NOT NULL,
      created_by        INTEGER NOT NULL,
      child_id          INTEGER,
      child_name        TEXT,
      encrypted_payload TEXT    NOT NULL,
      payload_version   TEXT    DEFAULT 'enc:v1',
      key_id            TEXT,
      device_id         TEXT,
      created_at        TEXT    DEFAULT (datetime('now')),
      updated_at        TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS sync_items (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER NOT NULL,
      module      TEXT    NOT NULL,
      local_id    TEXT,
      remote_id   TEXT    NOT NULL,
      operation   TEXT    NOT NULL CHECK(operation IN ('create','update','delete','upsert')),
      payload     TEXT,
      actor_id    INTEGER,
      device_id   TEXT,
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now')),
      deleted_at  TEXT,
      UNIQUE(family_id, module, remote_id),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS documents (
      id             INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id      INTEGER NOT NULL,
      uploaded_by    INTEGER NOT NULL,
      child_id       INTEGER,
      member_name    TEXT,
      folder_name    TEXT,
      title          TEXT    NOT NULL,
      category       TEXT    NOT NULL DEFAULT 'other',
      file_name      TEXT    NOT NULL,
      file_type      TEXT    NOT NULL DEFAULT 'other'
                              CHECK(file_type IN ('pdf','photo','image','other')),
      storage_path   TEXT    NOT NULL,
      mime_type      TEXT,
      size_bytes     INTEGER,
      notes          TEXT,
      protected      BOOLEAN DEFAULT 1,
      sync_status    TEXT    NOT NULL DEFAULT 'pending',
      created_at     TEXT    DEFAULT (datetime('now')),
      updated_at     TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (uploaded_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS notification_reminders (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id       INTEGER NOT NULL,
      created_by      INTEGER NOT NULL,
      child_id        INTEGER,
      assigned_to_id  INTEGER,
      source_module   TEXT,
      source_id       TEXT,
      title           TEXT    NOT NULL,
      message         TEXT,
      reminder_type   TEXT    NOT NULL DEFAULT 'general',
      scheduled_at    TEXT    NOT NULL,
      lead_minutes    INTEGER NOT NULL DEFAULT 0,
      repeat_rule     TEXT    NOT NULL DEFAULT 'none'
                              CHECK(repeat_rule IN ('none','daily','weekly','monthly')),
      channel         TEXT    NOT NULL DEFAULT 'push'
                              CHECK(channel IN ('push','in_app','both')),
      is_enabled      BOOLEAN DEFAULT 1,
      last_sent_at    TEXT,
      created_at      TEXT    DEFAULT (datetime('now')),
      updated_at      TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (assigned_to_id) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS notification_tokens (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER NOT NULL,
      user_id     INTEGER NOT NULL,
      device_id   TEXT,
      fcm_token   TEXT    NOT NULL,
      platform    TEXT,
      is_active   BOOLEAN DEFAULT 1,
      last_seen_at TEXT    DEFAULT (datetime('now')),
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now')),
      UNIQUE(user_id, device_id),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS notifications (
      id                INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id         INTEGER NOT NULL,
      recipient_user_id INTEGER NOT NULL,
      created_by        INTEGER,
      title             TEXT    NOT NULL,
      body              TEXT,
      category          TEXT    NOT NULL DEFAULT 'general',
      source_module     TEXT,
      source_id         TEXT,
      payload           TEXT,
      read_at           TEXT,
      deleted_at        TEXT,
      sent_at           TEXT,
      created_at        TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (recipient_user_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL
    );
  `);
}

function createFinanceTables() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS family_wallets (
      id                 INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id          INTEGER NOT NULL,
      currency           TEXT    NOT NULL DEFAULT 'usd',
      balance_cents      INTEGER NOT NULL DEFAULT 0,
      pending_cents      INTEGER NOT NULL DEFAULT 0,
      stripe_customer_id TEXT,
      mode               TEXT    NOT NULL DEFAULT 'test',
      created_at         TEXT    DEFAULT (datetime('now')),
      updated_at         TEXT    DEFAULT (datetime('now')),
      UNIQUE(family_id, currency),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS payment_intents (
      id                       INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id                INTEGER NOT NULL,
      wallet_id                INTEGER NOT NULL,
      created_by               INTEGER NOT NULL,
      stripe_payment_intent_id  TEXT    UNIQUE NOT NULL,
      client_secret            TEXT,
      amount_cents             INTEGER NOT NULL,
      currency                 TEXT    NOT NULL DEFAULT 'usd',
      status                   TEXT    NOT NULL DEFAULT 'requires_payment_method',
      mode                     TEXT    NOT NULL DEFAULT 'test',
      idempotency_key          TEXT,
      metadata                 TEXT,
      created_at               TEXT    DEFAULT (datetime('now')),
      updated_at               TEXT    DEFAULT (datetime('now')),
      UNIQUE(family_id, idempotency_key),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (wallet_id) REFERENCES family_wallets(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS wallet_transactions (
      id                       INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id                INTEGER NOT NULL,
      wallet_id                INTEGER NOT NULL,
      actor_id                 INTEGER,
      child_id                 INTEGER,
      type                     TEXT    NOT NULL,
      amount_cents             INTEGER NOT NULL,
      currency                 TEXT    NOT NULL DEFAULT 'usd',
      status                   TEXT    NOT NULL DEFAULT 'posted',
      description              TEXT,
      source_module            TEXT,
      source_id                TEXT,
      stripe_payment_intent_id  TEXT,
      stripe_charge_id          TEXT,
      stripe_refund_id          TEXT,
      idempotency_key          TEXT,
      metadata                 TEXT,
      created_at               TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (wallet_id) REFERENCES family_wallets(id) ON DELETE CASCADE,
      FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE SET NULL,
      FOREIGN KEY (child_id) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS stripe_webhook_events (
      id           INTEGER PRIMARY KEY AUTOINCREMENT,
      event_id     TEXT UNIQUE NOT NULL,
      type         TEXT NOT NULL,
      livemode     BOOLEAN DEFAULT 0,
      payload      TEXT,
      processed_at TEXT,
      created_at   TEXT DEFAULT (datetime('now'))
    );

    CREATE TABLE IF NOT EXISTS card_setup_intents (
      id                      INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id               INTEGER NOT NULL,
      wallet_id               INTEGER NOT NULL,
      created_by              INTEGER NOT NULL,
      stripe_setup_intent_id   TEXT UNIQUE NOT NULL,
      client_secret           TEXT,
      status                  TEXT NOT NULL DEFAULT 'requires_payment_method',
      mode                    TEXT NOT NULL DEFAULT 'test',
      idempotency_key         TEXT,
      metadata                TEXT,
      created_at              TEXT DEFAULT (datetime('now')),
      updated_at              TEXT DEFAULT (datetime('now')),
      UNIQUE(family_id, idempotency_key),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (wallet_id) REFERENCES family_wallets(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS saved_payment_methods (
      id                      INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id               INTEGER NOT NULL,
      wallet_id               INTEGER NOT NULL,
      created_by              INTEGER,
      stripe_customer_id      TEXT NOT NULL,
      stripe_payment_method_id TEXT UNIQUE NOT NULL,
      brand                   TEXT,
      last4                   TEXT,
      exp_month               INTEGER,
      exp_year                INTEGER,
      country                 TEXT,
      funding                 TEXT,
      mode                    TEXT NOT NULL DEFAULT 'test',
      is_default              BOOLEAN DEFAULT 0,
      created_at              TEXT DEFAULT (datetime('now')),
      updated_at              TEXT DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (wallet_id) REFERENCES family_wallets(id) ON DELETE CASCADE,
      FOREIGN KEY (created_by) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS child_spending_requests (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id       INTEGER NOT NULL,
      child_id        INTEGER NOT NULL,
      requested_by    INTEGER,
      approved_by     INTEGER,
      amount_cents    INTEGER NOT NULL,
      currency        TEXT    NOT NULL DEFAULT 'usd',
      category        TEXT,
      description     TEXT,
      status          TEXT    NOT NULL DEFAULT 'pending'
                              CHECK(status IN ('pending','approved','rejected','cancelled')),
      decided_at      TEXT,
      created_at      TEXT    DEFAULT (datetime('now')),
      updated_at      TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (child_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (requested_by) REFERENCES users(id) ON DELETE SET NULL,
      FOREIGN KEY (approved_by) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS family_balance (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER NOT NULL UNIQUE,
      amount      REAL    NOT NULL DEFAULT 0,
      currency    TEXT    NOT NULL DEFAULT 'KZT',
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS balance_transactions (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id     INTEGER NOT NULL,
      actor_id      INTEGER,
      type          TEXT    NOT NULL
                    CHECK(type IN ('set','increase','decrease','allowance_payment')),
      amount        REAL    NOT NULL,
      balance_after REAL    NOT NULL,
      description   TEXT,
      created_at    TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (actor_id) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS expenses (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id   INTEGER NOT NULL,
      user_id     INTEGER,
      title       TEXT    NOT NULL,
      category    TEXT    NOT NULL DEFAULT 'other',
      amount      REAL    NOT NULL,
      date        TEXT    DEFAULT (datetime('now')),
      created_at  TEXT    DEFAULT (datetime('now')),
      updated_at  TEXT    DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS child_limits (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id     INTEGER NOT NULL,
      child_id      INTEGER NOT NULL,
      monthly_limit REAL    NOT NULL DEFAULT 0,
      used_amount   REAL    NOT NULL DEFAULT 0,
      created_at    TEXT    DEFAULT (datetime('now')),
      updated_at    TEXT    DEFAULT (datetime('now')),
      UNIQUE(family_id, child_id),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (child_id) REFERENCES users(id) ON DELETE CASCADE
    );
  `);

  addColumn('allowance_limits', 'category_limits', 'TEXT');
  addColumn('allowance_limits', 'warning_threshold_percent', 'INTEGER DEFAULT 80');
}

function createDoctorTables() {
  db.exec(`
    CREATE TABLE IF NOT EXISTS doctor_profiles (
      user_id                 INTEGER PRIMARY KEY,
      full_name               TEXT NOT NULL,
      phone_number            TEXT,
      clinic_name             TEXT,
      specialization          TEXT,
      medical_license_number  TEXT UNIQUE NOT NULL,
      years_of_experience     INTEGER DEFAULT 0,
      city                    TEXT,
      country                 TEXT,
      status                  TEXT NOT NULL DEFAULT 'pending_verification'
                              CHECK(status IN ('pending_verification','approved','rejected','suspended')),
      rejection_reason        TEXT,
      created_at              TEXT DEFAULT (datetime('now')),
      updated_at              TEXT DEFAULT (datetime('now')),
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS doctor_verification_documents (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      doctor_id     INTEGER NOT NULL,
      document_type TEXT NOT NULL,
      file_url      TEXT NOT NULL,
      status        TEXT NOT NULL DEFAULT 'pending'
                    CHECK(status IN ('pending','approved','rejected')),
      uploaded_at   TEXT DEFAULT (datetime('now')),
      FOREIGN KEY (doctor_id) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS doctor_child_access (
      id                    INTEGER PRIMARY KEY AUTOINCREMENT,
      doctor_id             INTEGER NOT NULL,
      child_id              INTEGER NOT NULL,
      family_id             INTEGER NOT NULL,
      approved_by_parent_id INTEGER,
      access_status         TEXT NOT NULL DEFAULT 'pending'
                            CHECK(access_status IN ('pending','approved','rejected','revoked','expired')),
      allowed_categories    TEXT NOT NULL DEFAULT '[]',
      expires_at            TEXT,
      created_at            TEXT DEFAULT (datetime('now')),
      updated_at            TEXT DEFAULT (datetime('now')),
      FOREIGN KEY (doctor_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (child_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (approved_by_parent_id) REFERENCES users(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS doctor_notes (
      id              INTEGER PRIMARY KEY AUTOINCREMENT,
      doctor_id       INTEGER NOT NULL,
      child_id        INTEGER NOT NULL,
      family_id       INTEGER NOT NULL,
      appointment_id  INTEGER,
      title           TEXT NOT NULL,
      symptoms        TEXT,
      diagnosis       TEXT,
      treatment_plan  TEXT,
      prescriptions   TEXT,
      recommendations TEXT,
      parent_response TEXT,
      follow_up_date  TEXT,
      attachments     TEXT DEFAULT '[]',
      encrypted_payload TEXT,
      created_at      TEXT DEFAULT (datetime('now')),
      updated_at      TEXT DEFAULT (datetime('now')),
      FOREIGN KEY (doctor_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (child_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS medical_files (
      id            INTEGER PRIMARY KEY AUTOINCREMENT,
      family_id     INTEGER NOT NULL,
      child_id      INTEGER NOT NULL,
      uploaded_by   INTEGER NOT NULL,
      file_name     TEXT NOT NULL,
      file_url      TEXT NOT NULL,
      file_type     TEXT,
      appointment_id INTEGER,
      created_at    TEXT DEFAULT (datetime('now')),
      FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
      FOREIGN KEY (child_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (uploaded_by) REFERENCES users(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS doctor_verification_logs (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
      doctor_id   INTEGER NOT NULL,
      admin_id    INTEGER,
      action      TEXT NOT NULL,
      reason      TEXT,
      metadata    TEXT,
      created_at  TEXT DEFAULT (datetime('now')),
      FOREIGN KEY (doctor_id) REFERENCES users(id) ON DELETE CASCADE,
      FOREIGN KEY (admin_id) REFERENCES users(id) ON DELETE SET NULL
    );
  `);

  addColumn('doctor_notes', 'parent_response', 'TEXT');
}

function migrateExistingTables() {
  const familyScopedTables = [
    'users',
    'schedule',
    'budget',
    'health',
    'chores',
    'allowance',
    'allowance_transactions',
  ];

  for (const table of familyScopedTables) {
    addColumn(table, 'family_id', 'INTEGER');
  }

  addColumn('schedule', 'participants', 'TEXT');
  addColumn('users', 'firebase_uid', 'TEXT');
  addColumn('users', 'first_name', 'TEXT');
  addColumn('users', 'last_name', 'TEXT');
  addColumn('users', 'birth_year', 'INTEGER');
  addColumn('users', 'phone', 'TEXT');
  addColumn('users', 'doctor_status', 'TEXT');
}

function migrateDoctorRoleConstraint() {
  const usersSql = db.prepare(
    "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'users'"
  ).get()?.sql || '';
  const membersSql = db.prepare(
    "SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'family_members'"
  ).get()?.sql || '';
  if (usersSql.includes("'Doctor'") && membersSql.includes("'Doctor'")) return;

  db.pragma('foreign_keys = OFF');
  db.exec('BEGIN');
  try {
    if (!usersSql.includes("'Doctor'")) {
      db.exec(`
        CREATE TABLE users_new (
          id          INTEGER PRIMARY KEY AUTOINCREMENT,
          family_id   INTEGER,
          firebase_uid TEXT,
          email       TEXT    UNIQUE NOT NULL,
          password    TEXT    NOT NULL,
          name        TEXT    NOT NULL,
          first_name  TEXT,
          last_name   TEXT,
          birth_year  INTEGER,
          phone       TEXT,
          role        TEXT    NOT NULL DEFAULT 'Parent'
                              CHECK(role IN ('Parent','Child','Caregiver','Admin','Doctor')),
          doctor_status TEXT DEFAULT NULL
                              CHECK(doctor_status IS NULL OR doctor_status IN ('pending_verification','approved','rejected','suspended')),
          created_at  TEXT    DEFAULT (datetime('now')),
          updated_at  TEXT    DEFAULT (datetime('now')),
          FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE SET NULL
        );
        INSERT INTO users_new (
          id, family_id, firebase_uid, email, password, name, first_name,
          last_name, birth_year, phone, role, doctor_status, created_at, updated_at
        )
        SELECT
          id, family_id, firebase_uid, email, password, name, first_name,
          last_name, birth_year, phone, role, doctor_status, created_at, updated_at
        FROM users;
        DROP TABLE users;
        ALTER TABLE users_new RENAME TO users;
      `);
    }

    if (!membersSql.includes("'Doctor'")) {
      db.exec(`
        CREATE TABLE family_members_new (
          id          INTEGER PRIMARY KEY AUTOINCREMENT,
          family_id   INTEGER NOT NULL,
          user_id     INTEGER NOT NULL,
          role        TEXT    NOT NULL DEFAULT 'Parent'
                              CHECK(role IN ('Parent','Child','Caregiver','Admin','Doctor')),
          created_at  TEXT    DEFAULT (datetime('now')),
          UNIQUE(family_id, user_id),
          FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
          FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
        );
        INSERT INTO family_members_new (id, family_id, user_id, role, created_at)
        SELECT id, family_id, user_id, role, created_at FROM family_members;
        DROP TABLE family_members;
        ALTER TABLE family_members_new RENAME TO family_members;
      `);
    }
    db.exec('COMMIT');
  } catch (error) {
    db.exec('ROLLBACK');
    throw error;
  } finally {
    db.pragma('foreign_keys = ON');
  }
}

function migrateNotificationTables() {
  addColumn('notification_reminders', 'source_module', 'TEXT');
  addColumn('notification_reminders', 'source_id', 'TEXT');
  addColumn('notification_tokens', 'last_seen_at', 'TEXT');
}

function migrateHealthConstraint() {
  try {
    db.exec("INSERT INTO health (family_id, user_id, child_name, record_type, title) VALUES (0, 0, '__probe__', 'allergy', '__probe__')");
    db.exec("DELETE FROM health WHERE child_name = '__probe__'");
  } catch {
    db.exec(`
      ALTER TABLE health RENAME TO health_old;
      CREATE TABLE health (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        family_id   INTEGER,
        user_id     INTEGER NOT NULL,
        child_name  TEXT    NOT NULL,
        record_type TEXT    NOT NULL
                            CHECK(record_type IN ('medication','illness','appointment','note',
                                                  'allergy','vaccination','doctorNote')),
        title       TEXT    NOT NULL,
        description TEXT,
        date        TEXT,
        created_at  TEXT    DEFAULT (datetime('now')),
        updated_at  TEXT    DEFAULT (datetime('now')),
        FOREIGN KEY (family_id) REFERENCES families(id) ON DELETE CASCADE,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      );
      INSERT INTO health
        (id, user_id, child_name, record_type, title, description, date, created_at, updated_at, family_id)
      SELECT
        id, user_id, child_name, record_type, title, description, date, created_at, updated_at, family_id
      FROM health_old;
      DROP TABLE health_old;
    `);
  }
}

function ensureDefaultFamily() {
  let family = db.prepare('SELECT * FROM families WHERE code = ?').get(DEFAULT_FAMILY_CODE);
  if (!family) {
    const result = db.prepare(
      'INSERT INTO families (code, name) VALUES (?, ?)'
    ).run(DEFAULT_FAMILY_CODE, 'Default Family');
    family = db.prepare('SELECT * FROM families WHERE id = ?').get(result.lastInsertRowid);
  }

  for (const table of [
    'users',
    'schedule',
    'budget',
    'health',
    'chores',
    'allowance',
    'allowance_transactions',
  ]) {
    db.prepare(`UPDATE ${table} SET family_id = ? WHERE family_id IS NULL`).run(family.id);
  }

  const users = db.prepare('SELECT id, role, family_id FROM users').all();
  const insertMember = db.prepare(`
    INSERT OR IGNORE INTO family_members (family_id, user_id, role)
    VALUES (?, ?, ?)
  `);
  for (const user of users) {
    insertMember.run(user.family_id || family.id, user.id, user.role);
  }
}

function createIndexes() {
  db.exec(`
    CREATE INDEX IF NOT EXISTS idx_users_family_id ON users(family_id);
    CREATE INDEX IF NOT EXISTS idx_users_firebase_uid ON users(firebase_uid);
    CREATE INDEX IF NOT EXISTS idx_family_members_family ON family_members(family_id);
    CREATE INDEX IF NOT EXISTS idx_schedule_family ON schedule(family_id, date);
    CREATE INDEX IF NOT EXISTS idx_budget_family ON budget(family_id, date);
    CREATE INDEX IF NOT EXISTS idx_health_family ON health(family_id, child_name);
    CREATE INDEX IF NOT EXISTS idx_chores_family ON chores(family_id, assigned_to_id);
    CREATE INDEX IF NOT EXISTS idx_allowance_family ON allowance(family_id, child_id);
    CREATE INDEX IF NOT EXISTS idx_allowance_transactions_family ON allowance_transactions(family_id, allowance_id);
    CREATE INDEX IF NOT EXISTS idx_pickup_routes_family ON pickup_routes(family_id, child_id);
    CREATE INDEX IF NOT EXISTS idx_activities_family_status ON activities(family_id, status, date);
    CREATE INDEX IF NOT EXISTS idx_activities_created_by ON activities(family_id, created_by);
    CREATE INDEX IF NOT EXISTS idx_activities_visibility_status ON activities(visibility, status, date);
    CREATE INDEX IF NOT EXISTS idx_emergency_contacts_family ON emergency_contacts(family_id, child_id);
    CREATE INDEX IF NOT EXISTS idx_audit_log_family ON audit_log(family_id, created_at);
    CREATE INDEX IF NOT EXISTS idx_allowance_limits_family ON allowance_limits(family_id, child_id);
    CREATE INDEX IF NOT EXISTS idx_encrypted_health_backups_family ON encrypted_health_backups(family_id, child_id);
    CREATE INDEX IF NOT EXISTS idx_sync_items_family ON sync_items(family_id, updated_at);
    CREATE INDEX IF NOT EXISTS idx_documents_family ON documents(family_id, child_id, folder_name);
    CREATE INDEX IF NOT EXISTS idx_notification_reminders_family ON notification_reminders(family_id, scheduled_at);
    CREATE INDEX IF NOT EXISTS idx_notification_tokens_family ON notification_tokens(family_id, user_id);
    CREATE INDEX IF NOT EXISTS idx_notification_tokens_token ON notification_tokens(fcm_token);
    CREATE INDEX IF NOT EXISTS idx_notifications_recipient ON notifications(family_id, recipient_user_id, created_at);
    CREATE INDEX IF NOT EXISTS idx_family_wallets_family ON family_wallets(family_id, currency);
    CREATE INDEX IF NOT EXISTS idx_payment_intents_family ON payment_intents(family_id, created_at);
    CREATE INDEX IF NOT EXISTS idx_wallet_transactions_family ON wallet_transactions(family_id, created_at);
    CREATE INDEX IF NOT EXISTS idx_wallet_transactions_child ON wallet_transactions(family_id, child_id, created_at);
    CREATE INDEX IF NOT EXISTS idx_card_setup_intents_family ON card_setup_intents(family_id, created_at);
    CREATE INDEX IF NOT EXISTS idx_saved_payment_methods_family ON saved_payment_methods(family_id, wallet_id);
    CREATE UNIQUE INDEX IF NOT EXISTS idx_wallet_transactions_payment_intent
      ON wallet_transactions(stripe_payment_intent_id)
      WHERE stripe_payment_intent_id IS NOT NULL;
    CREATE UNIQUE INDEX IF NOT EXISTS idx_wallet_transactions_refund
      ON wallet_transactions(stripe_refund_id)
      WHERE stripe_refund_id IS NOT NULL;
    CREATE UNIQUE INDEX IF NOT EXISTS idx_wallet_transactions_idempotency
      ON wallet_transactions(family_id, idempotency_key)
      WHERE idempotency_key IS NOT NULL;
    CREATE INDEX IF NOT EXISTS idx_child_spending_requests_family ON child_spending_requests(family_id, child_id, status);
    CREATE INDEX IF NOT EXISTS idx_family_balance_family ON family_balance(family_id);
    CREATE INDEX IF NOT EXISTS idx_balance_transactions_family ON balance_transactions(family_id, created_at);
    CREATE INDEX IF NOT EXISTS idx_expenses_family ON expenses(family_id, date);
    CREATE INDEX IF NOT EXISTS idx_child_limits_family ON child_limits(family_id, child_id);
    CREATE INDEX IF NOT EXISTS idx_doctor_profiles_status ON doctor_profiles(status, specialization);
    CREATE INDEX IF NOT EXISTS idx_doctor_access_doctor ON doctor_child_access(doctor_id, access_status, expires_at);
    CREATE INDEX IF NOT EXISTS idx_doctor_access_family ON doctor_child_access(family_id, child_id, access_status);
    CREATE INDEX IF NOT EXISTS idx_doctor_notes_child ON doctor_notes(family_id, child_id, created_at);
    CREATE INDEX IF NOT EXISTS idx_medical_files_child ON medical_files(family_id, child_id, created_at);
  `);
}

createBaseTables();
migrateExistingTables();
migrateDoctorRoleConstraint();
migrateHealthConstraint();
createNewFeatureTables();
createFinanceTables();
createDoctorTables();
migrateNotificationTables();
ensureDefaultFamily();
createIndexes();

module.exports = db;
module.exports.DEFAULT_FAMILY_CODE = DEFAULT_FAMILY_CODE;
