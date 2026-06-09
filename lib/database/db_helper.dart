import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../core/constants.dart';

/// Offline-first SQLite database for the Family Hub app.
/// All family data is stored locally first (privacy-by-design).
/// The schema is designed to be sync-ready: every row has created_at / updated_at
/// timestamps that a future SyncService can use to push deltas to a remote backend.
class DBHelper {
  DBHelper._();
  static final DBHelper instance = DBHelper._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDB();
    return _db!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, dbName);

    return openDatabase(
      path,
      version: dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE families (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        name        TEXT NOT NULL,
        family_code TEXT NOT NULL UNIQUE,
        created_by  TEXT NOT NULL,
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE family_members (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        uid         TEXT NOT NULL UNIQUE,
        name        TEXT NOT NULL,
        first_name  TEXT,
        last_name   TEXT,
        birth_year  INTEGER,
        phone       TEXT,
        role        TEXT NOT NULL,
        email       TEXT,
        avatar_url  TEXT,
        family_id   INTEGER,
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE children (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        name            TEXT NOT NULL,
        age             INTEGER NOT NULL,
        gender          TEXT NOT NULL,
        photo_url       TEXT NOT NULL,
        medications     TEXT NOT NULL DEFAULT '',
        illnesses       TEXT NOT NULL DEFAULT '',
        family_id       INTEGER,
        linked_user_id  TEXT,
        created_at      TEXT NOT NULL,
        updated_at      TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE events (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        title         TEXT NOT NULL,
        description   TEXT,
        date          TEXT NOT NULL,
        time          TEXT,
        child_name    TEXT,
        participants  TEXT,
        category      TEXT,
        family_id     INTEGER,
        created_at    TEXT NOT NULL,
        updated_at    TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        name        TEXT NOT NULL,
        category    TEXT NOT NULL,
        amount      REAL NOT NULL,
        date        TEXT NOT NULL,
        family_id   INTEGER,
        sync_status TEXT NOT NULL DEFAULT 'synced',
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE tasks (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        title       TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        is_done     INTEGER NOT NULL DEFAULT 0,
        assigned_to TEXT,
        status      TEXT NOT NULL DEFAULT 'waiting',
        task_type   TEXT NOT NULL DEFAULT 'general',
        amount      REAL,
        created_by  TEXT,
        due_date    TEXT,
        priority    INTEGER NOT NULL DEFAULT 1,
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE shopping_items (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        name        TEXT NOT NULL,
        is_done     INTEGER NOT NULL DEFAULT 0,
        added_by    TEXT,
        commodity   TEXT,
        category    TEXT,
        unit        TEXT,
        unit_price  REAL,
        quantity    REAL NOT NULL DEFAULT 1,
        market      TEXT,
        price_date  TEXT,
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE routines (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        day_of_week TEXT NOT NULL,
        activity    TEXT NOT NULL,
        child_name  TEXT,
        time        TEXT,
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE goals (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        name        TEXT NOT NULL,
        target      REAL NOT NULL,
        saved       REAL NOT NULL DEFAULT 0,
        family_id   INTEGER,
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE budget_entries (
        id                INTEGER PRIMARY KEY AUTOINCREMENT,
        title             TEXT NOT NULL,
        category          TEXT NOT NULL,
        allocated_amount  REAL NOT NULL,
        date              TEXT NOT NULL,
        notes             TEXT NOT NULL DEFAULT '',
        family_id         INTEGER,
        created_at        TEXT NOT NULL,
        updated_at        TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE health_records (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        child_id    INTEGER NOT NULL,
        type        TEXT NOT NULL,
        title       TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        date        TEXT,
        family_id   INTEGER,
        sync_status TEXT    NOT NULL DEFAULT 'pending',
        remote_id   TEXT,        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL,
        FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE CASCADE,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE chores (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        parent_id       INTEGER NOT NULL,
        assigned_to_id  INTEGER,
        title           TEXT NOT NULL,
        description     TEXT,
        frequency       TEXT DEFAULT 'once',
        due_date        TEXT,
        reward_amount   REAL NOT NULL DEFAULT 0,
        is_completed    INTEGER NOT NULL DEFAULT 0,
        completed_at    TEXT,
        proof_photo_path TEXT,
        proof_submitted_at TEXT,
        proof_status    TEXT NOT NULL DEFAULT 'none',
        proof_reviewed_at TEXT,
        proof_reviewed_by INTEGER,
        created_at      TEXT NOT NULL,
        updated_at      TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE allowance (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        child_id        INTEGER NOT NULL UNIQUE,
        parent_id       INTEGER NOT NULL,
        weekly_amount   REAL NOT NULL DEFAULT 0,
        monthly_spending_limit REAL NOT NULL DEFAULT 0,
        single_transaction_limit REAL NOT NULL DEFAULT 0,
        current_balance REAL NOT NULL DEFAULT 0,
        month_earned    REAL NOT NULL DEFAULT 0,
        month_spent     REAL NOT NULL DEFAULT 0,
        last_credited   TEXT,
        created_at      TEXT NOT NULL,
        updated_at      TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pickup_routes (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        title           TEXT NOT NULL,
        child_id        INTEGER,
        pickup_location TEXT NOT NULL,
        dropoff_location TEXT NOT NULL,
        driver_name     TEXT,
        vehicle         TEXT,
        departure_time  TEXT,
        return_time     TEXT,
        weekdays        TEXT,
        notes           TEXT,
        family_id       INTEGER,
        is_active       INTEGER NOT NULL DEFAULT 1,
        created_at      TEXT NOT NULL,
        updated_at      TEXT NOT NULL,
        FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE SET NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE emergency_contacts (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        child_id        INTEGER,
        name            TEXT NOT NULL,
        relation        TEXT NOT NULL,
        phone           TEXT NOT NULL,
        secondary_phone TEXT,
        notes           TEXT,
        can_pickup      INTEGER NOT NULL DEFAULT 0,
        is_primary      INTEGER NOT NULL DEFAULT 0,
        family_id       INTEGER,
        created_at      TEXT NOT NULL,
        updated_at      TEXT NOT NULL,
        FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE SET NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE audit_log (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        actor_uid   TEXT,
        actor_name  TEXT,
        action      TEXT NOT NULL,
        target_type TEXT NOT NULL,
        target_id   INTEGER,
        summary     TEXT NOT NULL,
        family_id   INTEGER,
        created_at  TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE allowance_transactions (
        id                  INTEGER PRIMARY KEY AUTOINCREMENT,
        family_id           INTEGER,
        allowance_id        INTEGER NOT NULL,
        type                TEXT NOT NULL
                            CHECK(type IN ('credit','debit','chore_completion')),
        amount              REAL NOT NULL,
        description         TEXT,
        chore_id            INTEGER,
        transaction_date    TEXT NOT NULL,
        created_at          TEXT NOT NULL
      )
    ''');

    await _createFamilyFinanceTables(db);

    await db.execute('''
      CREATE TABLE sync_queue (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        module      TEXT    NOT NULL,
        operation   TEXT    NOT NULL,
        local_id    INTEGER NOT NULL,
        payload     TEXT,
        created_at  TEXT    NOT NULL
      )
    ''');

    await _createDocumentsTable(db);
    await _createNotificationRemindersTable(db);
    await _createNotificationEventsTable(db);
    await _createLogisticsRoutePlansTable(db);
    await _createFamilyPreferenceProfilesTable(db);
  }

  // ─── Generic CRUD helpers (sync-ready: every table uses the same pattern) ───

  // ─── Migrations ────────────────────────────────────────────────────────────

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v2: add participants column to events table.
      await db.execute('ALTER TABLE events ADD COLUMN participants TEXT');
    }
    if (oldVersion < 3) {
      // v3: dedicated budget_entries table.
      await db.execute('''
        CREATE TABLE budget_entries (
          id                INTEGER PRIMARY KEY AUTOINCREMENT,
          title             TEXT NOT NULL,
          category          TEXT NOT NULL,
          allocated_amount  REAL NOT NULL,
          date              TEXT NOT NULL,
          notes             TEXT NOT NULL DEFAULT '',
          created_at        TEXT NOT NULL,
          updated_at        TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 4) {
      // v4: offline-first sync_status column on expenses.
      await db.execute(
        "ALTER TABLE expenses ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'synced'",
      );
    }
    if (oldVersion < 5) {
      // v5: health_records table for the child-health module.
      await db.execute('''
        CREATE TABLE health_records (
          id          INTEGER PRIMARY KEY AUTOINCREMENT,
          child_id    INTEGER NOT NULL,
          type        TEXT NOT NULL,
          title       TEXT NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          date        TEXT,
          sync_status TEXT    NOT NULL DEFAULT 'pending',
          remote_id   TEXT,
          created_at  TEXT    NOT NULL,
          updated_at  TEXT    NOT NULL,
          FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE CASCADE
        )
      ''');
    }
    if (oldVersion < 6) {
      // v6: offline-first sync columns for health_records.
      // Only ALTER if upgrading from v4 or earlier — the v5 CREATE TABLE
      // already includes sync_status and remote_id.
      if (oldVersion < 5) {
        await db.execute(
          "ALTER TABLE health_records ADD COLUMN sync_status TEXT NOT NULL DEFAULT 'pending'",
        );
        await db.execute(
          'ALTER TABLE health_records ADD COLUMN remote_id TEXT',
        );
      }
      // Mark all existing records as synced (they predate the sync feature).
      await db.execute("UPDATE health_records SET sync_status = 'synced'");
    }
    if (oldVersion < 7) {
      // v7: Rename 'caretaker' role to 'caregiver' for existing members.
      await db.execute(
        "UPDATE family_members SET role = 'caregiver' WHERE role = 'caretaker'",
      );
    }
    if (oldVersion < 8) {
      // v8: sync_queue table for offline-first sync across all modules.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS sync_queue (
          id          INTEGER PRIMARY KEY AUTOINCREMENT,
          module      TEXT    NOT NULL,
          operation   TEXT    NOT NULL,
          local_id    INTEGER NOT NULL,
          payload     TEXT,
          created_at  TEXT    NOT NULL
        )
      ''');
    }
    if (oldVersion < 9) {
      // v9: Family system — families table + family_id on related tables.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS families (
          id          INTEGER PRIMARY KEY AUTOINCREMENT,
          name        TEXT NOT NULL,
          family_code TEXT NOT NULL UNIQUE,
          created_by  TEXT NOT NULL,
          created_at  TEXT NOT NULL,
          updated_at  TEXT NOT NULL
        )
      ''');
      await db.execute(
        'ALTER TABLE family_members ADD COLUMN family_id INTEGER',
      );
      await db.execute('ALTER TABLE children ADD COLUMN family_id INTEGER');
      await db.execute('ALTER TABLE children ADD COLUMN linked_user_id TEXT');
      await db.execute('ALTER TABLE events ADD COLUMN family_id INTEGER');
      await db.execute(
        'ALTER TABLE budget_entries ADD COLUMN family_id INTEGER',
      );
      await db.execute(
        'ALTER TABLE health_records ADD COLUMN family_id INTEGER',
      );
    }
    if (oldVersion < 10) {
      // v10: Chores & Allowance system for household task management and pocket money.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS chores (
          id              INTEGER PRIMARY KEY AUTOINCREMENT,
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
          proof_photo_path TEXT,
          proof_submitted_at TEXT,
          proof_status    TEXT NOT NULL DEFAULT 'none',
          proof_reviewed_at TEXT,
          proof_reviewed_by INTEGER,
          created_at      TEXT    NOT NULL,
          updated_at      TEXT    NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS allowance (
          id              INTEGER PRIMARY KEY AUTOINCREMENT,
          child_id        INTEGER NOT NULL UNIQUE,
          parent_id       INTEGER NOT NULL,
          weekly_amount   REAL    DEFAULT 0,
          current_balance REAL    DEFAULT 0,
          month_earned    REAL    DEFAULT 0,
          month_spent     REAL    DEFAULT 0,
          last_credited   TEXT,
          created_at      TEXT    NOT NULL,
          updated_at      TEXT    NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS allowance_transactions (
          id                  INTEGER PRIMARY KEY AUTOINCREMENT,
          allowance_id        INTEGER NOT NULL,
          type                TEXT    NOT NULL
                                      CHECK(type IN ('credit','debit','chore_completion')),
          amount              REAL    NOT NULL,
          description         TEXT,
          chore_id            INTEGER,
          transaction_date    TEXT    NOT NULL,
          created_at          TEXT    NOT NULL
        )
      ''');
    }
    if (oldVersion < 11) {
      // v11: Ensure chores table exists (may have been skipped in v10)
      await db.execute('''
        CREATE TABLE IF NOT EXISTS chores (
          id              INTEGER PRIMARY KEY AUTOINCREMENT,
          parent_id       INTEGER NOT NULL,
          assigned_to_id  INTEGER,
          title           TEXT NOT NULL,
          description     TEXT,
          frequency       TEXT DEFAULT 'once',
          due_date        TEXT,
          reward_amount   REAL NOT NULL DEFAULT 0,
          is_completed    INTEGER NOT NULL DEFAULT 0,
          completed_at    TEXT,
          proof_photo_path TEXT,
          proof_submitted_at TEXT,
          proof_status    TEXT NOT NULL DEFAULT 'none',
          proof_reviewed_at TEXT,
          proof_reviewed_by INTEGER,
          created_at      TEXT NOT NULL,
          updated_at      TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 12) {
      // v12: Ensure allowance tables exist for fresh installs upgraded from v11.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS allowance (
          id              INTEGER PRIMARY KEY AUTOINCREMENT,
          child_id        INTEGER NOT NULL UNIQUE,
          parent_id       INTEGER NOT NULL,
          weekly_amount   REAL NOT NULL DEFAULT 0,
          current_balance REAL NOT NULL DEFAULT 0,
          month_earned    REAL NOT NULL DEFAULT 0,
          month_spent     REAL NOT NULL DEFAULT 0,
          last_credited   TEXT,
          created_at      TEXT NOT NULL,
          updated_at      TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS allowance_transactions (
          id                  INTEGER PRIMARY KEY AUTOINCREMENT,
          allowance_id        INTEGER NOT NULL,
          type                TEXT NOT NULL
                              CHECK(type IN ('credit','debit','chore_completion')),
          amount              REAL NOT NULL,
          description         TEXT,
          chore_id            INTEGER,
          transaction_date    TEXT NOT NULL,
          created_at          TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 13) {
      await db.execute(
        'ALTER TABLE allowance ADD COLUMN monthly_spending_limit REAL NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE allowance ADD COLUMN single_transaction_limit REAL NOT NULL DEFAULT 0',
      );
      await db.execute('''
        CREATE TABLE IF NOT EXISTS pickup_routes (
          id              INTEGER PRIMARY KEY AUTOINCREMENT,
          title           TEXT NOT NULL,
          child_id        INTEGER,
          pickup_location TEXT NOT NULL,
          dropoff_location TEXT NOT NULL,
          driver_name     TEXT,
          vehicle         TEXT,
          departure_time  TEXT,
          return_time     TEXT,
          weekdays        TEXT,
          notes           TEXT,
          family_id       INTEGER,
          is_active       INTEGER NOT NULL DEFAULT 1,
          created_at      TEXT NOT NULL,
          updated_at      TEXT NOT NULL,
          FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE SET NULL,
          FOREIGN KEY (family_id) REFERENCES families(id)
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS audit_log (
          id          INTEGER PRIMARY KEY AUTOINCREMENT,
          actor_uid   TEXT,
          actor_name  TEXT,
          action      TEXT NOT NULL,
          target_type TEXT NOT NULL,
          target_id   INTEGER,
          summary     TEXT NOT NULL,
          family_id   INTEGER,
          created_at  TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 14) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS emergency_contacts (
          id              INTEGER PRIMARY KEY AUTOINCREMENT,
          child_id        INTEGER,
          name            TEXT NOT NULL,
          relation        TEXT NOT NULL,
          phone           TEXT NOT NULL,
          secondary_phone TEXT,
          notes           TEXT,
          can_pickup      INTEGER NOT NULL DEFAULT 0,
          is_primary      INTEGER NOT NULL DEFAULT 0,
          family_id       INTEGER,
          created_at      TEXT NOT NULL,
          updated_at      TEXT NOT NULL,
          FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE SET NULL,
          FOREIGN KEY (family_id) REFERENCES families(id)
        )
      ''');
    }
    if (oldVersion < 15) {
      await _createDocumentsTable(db);
      await _createNotificationRemindersTable(db);
    }
    if (oldVersion < 16) {
      await _addColumnIfMissing(
        db,
        'notification_reminders',
        'source_module',
        'TEXT',
      );
      await _addColumnIfMissing(
        db,
        'notification_reminders',
        'source_id',
        'INTEGER',
      );
      await _createNotificationEventsTable(db);
    }
    if (oldVersion < 17) {
      await _addColumnIfMissing(db, 'family_members', 'first_name', 'TEXT');
      await _addColumnIfMissing(db, 'family_members', 'last_name', 'TEXT');
      await _addColumnIfMissing(db, 'family_members', 'birth_year', 'INTEGER');
      await _addColumnIfMissing(db, 'family_members', 'phone', 'TEXT');
    }
    if (oldVersion < 18) {
      await _createLogisticsRoutePlansTable(db);
    }
    if (oldVersion < 19) {
      await _addColumnIfMissing(db, 'expenses', 'family_id', 'INTEGER');
      await _addColumnIfMissing(db, 'goals', 'family_id', 'INTEGER');
      await _addColumnIfMissing(
        db,
        'allowance_transactions',
        'family_id',
        'INTEGER',
      );
      await _createFamilyFinanceTables(db);
    }
    if (oldVersion < 20) {
      await _addColumnIfMissing(db, 'goals', 'family_id', 'INTEGER');
      await _createFamilyFinanceTables(db);
      await _ensureFamilyFinanceColumns(db);
    }
    if (oldVersion < 21) {
      await _createFamilyPreferenceProfilesTable(db);
    }
    if (oldVersion < 22) {
      await _ensureChoreProofColumns(db);
    }
    if (oldVersion < 23) {
      await _ensureShoppingPriceColumns(db);
    }
    if (oldVersion < 24) {
      await _ensureTaskOrderColumns(db);
    }
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String table,
    String column,
    String definition,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _createDocumentsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS documents (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        title         TEXT NOT NULL,
        category      TEXT NOT NULL DEFAULT 'other',
        child_id      INTEGER,
        member_name   TEXT,
        folder_name   TEXT,
        file_name     TEXT NOT NULL,
        file_type     TEXT NOT NULL DEFAULT 'other',
        file_path     TEXT NOT NULL,
        mime_type     TEXT,
        notes         TEXT,
        protected     INTEGER NOT NULL DEFAULT 1,
        sync_status   TEXT NOT NULL DEFAULT 'pending',
        family_id     INTEGER,
        created_at    TEXT NOT NULL,
        updated_at    TEXT NOT NULL,
        FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE SET NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');
  }

  Future<void> _createNotificationRemindersTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notification_reminders (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        title           TEXT NOT NULL,
        message         TEXT,
        reminder_type   TEXT NOT NULL DEFAULT 'general',
        scheduled_at    TEXT NOT NULL,
        lead_minutes    INTEGER NOT NULL DEFAULT 0,
        repeat_rule     TEXT NOT NULL DEFAULT 'none',
        assigned_to     TEXT,
        child_id        INTEGER,
        source_module   TEXT,
        source_id       INTEGER,
        channel         TEXT NOT NULL DEFAULT 'push',
        is_enabled      INTEGER NOT NULL DEFAULT 1,
        last_triggered_at TEXT,
        family_id       INTEGER,
        created_at      TEXT NOT NULL,
        updated_at      TEXT NOT NULL,
        FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE SET NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');
  }

  Future<void> _createNotificationEventsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS notification_events (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        reminder_id   INTEGER,
        title         TEXT NOT NULL,
        message       TEXT,
        category      TEXT NOT NULL DEFAULT 'general',
        source_module TEXT,
        source_id     INTEGER,
        read_at       TEXT,
        dismissed_at  TEXT,
        family_id     INTEGER,
        created_at    TEXT NOT NULL,
        FOREIGN KEY (reminder_id) REFERENCES notification_reminders(id) ON DELETE SET NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');
  }

  Future<void> _createLogisticsRoutePlansTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS logistics_route_plans (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        title       TEXT NOT NULL,
        payload     TEXT NOT NULL,
        family_id   INTEGER,
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');
  }

  Future<void> _createFamilyPreferenceProfilesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS family_preference_profiles (
        uid                         TEXT PRIMARY KEY,
        values_json                 TEXT NOT NULL DEFAULT '[]',
        focus_areas_json            TEXT NOT NULL DEFAULT '[]',
        pressure_point              TEXT NOT NULL DEFAULT '',
        module_scores_json          TEXT NOT NULL DEFAULT '{}',
        starter_suggestion_ids_json TEXT NOT NULL DEFAULT '[]',
        created_at                  TEXT NOT NULL,
        updated_at                  TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createFamilyFinanceTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS family_balance (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        family_id   INTEGER NOT NULL UNIQUE,
        amount      REAL NOT NULL DEFAULT 0,
        currency    TEXT NOT NULL DEFAULT 'KZT',
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS balance_transactions (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        family_id     INTEGER NOT NULL,
        type          TEXT NOT NULL
                      CHECK(type IN ('set','increase','decrease','allowance_payment')),
        amount        REAL NOT NULL,
        balance_after REAL NOT NULL,
        description   TEXT,
        created_at    TEXT NOT NULL,
        FOREIGN KEY (family_id) REFERENCES families(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS child_limits (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        family_id     INTEGER NOT NULL,
        child_id      INTEGER NOT NULL,
        monthly_limit REAL NOT NULL DEFAULT 0,
        used_amount   REAL NOT NULL DEFAULT 0,
        created_at    TEXT NOT NULL,
        updated_at    TEXT NOT NULL,
        UNIQUE(family_id, child_id),
        FOREIGN KEY (family_id) REFERENCES families(id),
        FOREIGN KEY (child_id) REFERENCES children(id) ON DELETE CASCADE
      )
    ''');
  }

  // ─── Generic CRUD helpers ───

  Future<void> _ensureFamilyFinanceColumns(Database db) async {
    await _addColumnIfMissing(db, 'family_balance', 'family_id', 'INTEGER');
    await _addColumnIfMissing(
      db,
      'family_balance',
      'amount',
      'REAL NOT NULL DEFAULT 0',
    );
    await _addColumnIfMissing(
      db,
      'family_balance',
      'currency',
      "TEXT NOT NULL DEFAULT 'KZT'",
    );
    await _addColumnIfMissing(
      db,
      'family_balance',
      'created_at',
      "TEXT NOT NULL DEFAULT ''",
    );
    await _addColumnIfMissing(
      db,
      'family_balance',
      'updated_at',
      "TEXT NOT NULL DEFAULT ''",
    );
    await _addColumnIfMissing(
      db,
      'balance_transactions',
      'family_id',
      'INTEGER',
    );
    await _addColumnIfMissing(db, 'balance_transactions', 'type', 'TEXT');
    await _addColumnIfMissing(
      db,
      'balance_transactions',
      'amount',
      'REAL NOT NULL DEFAULT 0',
    );
    await _addColumnIfMissing(
      db,
      'balance_transactions',
      'balance_after',
      'REAL NOT NULL DEFAULT 0',
    );
    await _addColumnIfMissing(
      db,
      'balance_transactions',
      'description',
      'TEXT',
    );
    await _addColumnIfMissing(
      db,
      'balance_transactions',
      'created_at',
      "TEXT NOT NULL DEFAULT ''",
    );
  }

  Future<void> _ensureChoreProofColumns(Database db) async {
    await _addColumnIfMissing(db, 'chores', 'proof_photo_path', 'TEXT');
    await _addColumnIfMissing(db, 'chores', 'proof_submitted_at', 'TEXT');
    await _addColumnIfMissing(
      db,
      'chores',
      'proof_status',
      "TEXT NOT NULL DEFAULT 'none'",
    );
    await _addColumnIfMissing(db, 'chores', 'proof_reviewed_at', 'TEXT');
    await _addColumnIfMissing(db, 'chores', 'proof_reviewed_by', 'INTEGER');
  }

  Future<void> _ensureShoppingPriceColumns(Database db) async {
    await _addColumnIfMissing(db, 'shopping_items', 'commodity', 'TEXT');
    await _addColumnIfMissing(db, 'shopping_items', 'category', 'TEXT');
    await _addColumnIfMissing(db, 'shopping_items', 'unit', 'TEXT');
    await _addColumnIfMissing(db, 'shopping_items', 'unit_price', 'REAL');
    await _addColumnIfMissing(
      db,
      'shopping_items',
      'quantity',
      'REAL NOT NULL DEFAULT 1',
    );
    await _addColumnIfMissing(db, 'shopping_items', 'market', 'TEXT');
    await _addColumnIfMissing(db, 'shopping_items', 'price_date', 'TEXT');
  }

  Future<void> _ensureTaskOrderColumns(Database db) async {
    await _addColumnIfMissing(
      db,
      'tasks',
      'description',
      "TEXT NOT NULL DEFAULT ''",
    );
    await _addColumnIfMissing(
      db,
      'tasks',
      'status',
      "TEXT NOT NULL DEFAULT 'waiting'",
    );
    await _addColumnIfMissing(
      db,
      'tasks',
      'task_type',
      "TEXT NOT NULL DEFAULT 'general'",
    );
    await _addColumnIfMissing(db, 'tasks', 'amount', 'REAL');
    await _addColumnIfMissing(db, 'tasks', 'created_by', 'TEXT');
  }

  Future<int> insert(String table, Map<String, dynamic> row) async {
    final db = await database;
    return db.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> queryAll(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
    String? orderBy,
    int? limit,
  }) async {
    final db = await database;
    return db.query(
      table,
      where: where,
      whereArgs: whereArgs,
      orderBy: orderBy,
      limit: limit,
    );
  }

  Future<int> update(
    String table,
    Map<String, dynamic> row, {
    required int id,
  }) async {
    final db = await database;
    return db.update(table, row, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> delete(String table, {required int id}) async {
    final db = await database;
    return db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  /// Returns rows updated after [since] — for sync purposes.
  Future<List<Map<String, dynamic>>> queryUpdatedSince(
    String table,
    DateTime since,
  ) async {
    final db = await database;
    return db.query(
      table,
      where: 'updated_at > ?',
      whereArgs: [since.toIso8601String()],
    );
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
    _db = null;
  }
}
