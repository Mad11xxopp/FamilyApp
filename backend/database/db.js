// database/db.js
// SQLite database setup and table initialization

const Database = require('better-sqlite3');
const path = require('path');

const DB_PATH = path.join(__dirname, '..', 'family_hub.db');

const db = new Database(DB_PATH);

// Enable WAL mode for better performance
db.pragma('journal_mode = WAL');
db.pragma('foreign_keys = ON');

// ── Create tables ──────────────────────────────────────────────

db.exec(`
  CREATE TABLE IF NOT EXISTS users (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    email       TEXT    UNIQUE NOT NULL,
    password    TEXT    NOT NULL,
    name        TEXT    NOT NULL,
    role        TEXT    NOT NULL DEFAULT 'Parent'
                        CHECK(role IN ('Parent','Child','Caregiver','Admin')),
    created_at  TEXT    DEFAULT (datetime('now')),
    updated_at  TEXT    DEFAULT (datetime('now'))
  );

  CREATE TABLE IF NOT EXISTS schedule (
    id           INTEGER PRIMARY KEY AUTOINCREMENT,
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
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
  );

  CREATE TABLE IF NOT EXISTS budget (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id     INTEGER NOT NULL,
    name        TEXT    NOT NULL,
    category    TEXT,
    amount      REAL    NOT NULL DEFAULT 0,
    type        TEXT    NOT NULL DEFAULT 'expense'
                        CHECK(type IN ('expense','income','goal')),
    date        TEXT,
    created_at  TEXT    DEFAULT (datetime('now')),
    updated_at  TEXT    DEFAULT (datetime('now')),
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
  );

  CREATE TABLE IF NOT EXISTS health (
    id          INTEGER PRIMARY KEY AUTOINCREMENT,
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
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
  );
`);

// ── Migrations ─────────────────────────────────────────────────
// Add participants column if it doesn't exist yet (safe for existing DBs)
const scheduleCols = db.prepare("PRAGMA table_info(schedule)").all().map(c => c.name);
if (!scheduleCols.includes('participants')) {
  db.exec("ALTER TABLE schedule ADD COLUMN participants TEXT");
}

// Migrate the health table CHECK constraint to accept all record types.
// SQLite cannot ALTER a CHECK, so we recreate the table if the old constraint rejects 'allergy'.
try {
  // Quick probe — if this throws, the old constraint is still in place
  db.exec("INSERT INTO health (user_id, child_name, record_type, title) VALUES (0, '__probe__', 'allergy', '__probe__')");
  db.exec("DELETE FROM health WHERE child_name = '__probe__'");
} catch {
  // Recreate with the expanded constraint
  db.exec(`
    ALTER TABLE health RENAME TO health_old;
    CREATE TABLE health (
      id          INTEGER PRIMARY KEY AUTOINCREMENT,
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
      FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
    );
    INSERT INTO health SELECT * FROM health_old;
    DROP TABLE health_old;
  `);
}

module.exports = db;
