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
        sync_status TEXT NOT NULL DEFAULT 'synced',
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE tasks (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        title       TEXT NOT NULL,
        is_done     INTEGER NOT NULL DEFAULT 0,
        assigned_to TEXT,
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
        created_at  TEXT NOT NULL,
        updated_at  TEXT NOT NULL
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
      CREATE TABLE sync_queue (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        module      TEXT    NOT NULL,
        operation   TEXT    NOT NULL,
        local_id    INTEGER NOT NULL,
        payload     TEXT,
        created_at  TEXT    NOT NULL
      )
    ''');
  }

  // ─── Generic CRUD helpers (sync-ready: every table uses the same pattern) ───

  // ─── Migrations ────────────────────────────────────────────────────────────

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // v2: add participants column to events table.
      await db.execute(
          'ALTER TABLE events ADD COLUMN participants TEXT');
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
      await db.execute(
        "UPDATE health_records SET sync_status = 'synced'",
      );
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
      await db.execute('ALTER TABLE family_members ADD COLUMN family_id INTEGER');
      await db.execute('ALTER TABLE children ADD COLUMN family_id INTEGER');
      await db.execute('ALTER TABLE children ADD COLUMN linked_user_id TEXT');
      await db.execute('ALTER TABLE events ADD COLUMN family_id INTEGER');
      await db.execute('ALTER TABLE budget_entries ADD COLUMN family_id INTEGER');
      await db.execute('ALTER TABLE health_records ADD COLUMN family_id INTEGER');
    }
  }


  Future<int> insert(String table, Map<String, dynamic> row) async {
    final db = await database;
    return db.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, dynamic>>> queryAll(String table,
      {String? where, List<dynamic>? whereArgs, String? orderBy, int? limit}) async {
    final db = await database;
    return db.query(table,
        where: where, whereArgs: whereArgs, orderBy: orderBy, limit: limit);
  }

  Future<int> update(String table, Map<String, dynamic> row,
      {required int id}) async {
    final db = await database;
    return db.update(table, row, where: 'id = ?', whereArgs: [id]);
  }

  Future<int> delete(String table, {required int id}) async {
    final db = await database;
    return db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  /// Returns rows updated after [since] — for sync purposes.
  Future<List<Map<String, dynamic>>> queryUpdatedSince(
      String table, DateTime since) async {
    final db = await database;
    return db.query(table,
        where: 'updated_at > ?', whereArgs: [since.toIso8601String()]);
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
    _db = null;
  }
}
