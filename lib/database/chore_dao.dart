import 'package:sqflite/sqflite.dart';
import '../models/chore.dart';

/// Data Access Object for Chore table
class ChoreDao {
  final Database _db;

  ChoreDao(this._db);

  /// Insert a new chore
  Future<int> insert(Chore chore, {bool includeId = false}) async {
    return await _db.insert(
      'chores',
      chore.toMap(includeId: includeId),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Query all chores
  Future<List<Chore>> queryAll() async {
    final maps = await _db.query(
      'chores',
      orderBy: 'due_date ASC, created_at DESC',
    );
    return maps.map((m) => Chore.fromMap(m)).toList();
  }

  /// Query chores assigned to a specific user
  Future<List<Chore>> queryByAssignedTo(int userId) async {
    final maps = await _db.query(
      'chores',
      where: 'assigned_to_id = ?',
      whereArgs: [userId],
      orderBy: 'due_date ASC, created_at DESC',
    );
    return maps.map((m) => Chore.fromMap(m)).toList();
  }

  /// Query incomplete chores
  Future<List<Chore>> queryIncomplete() async {
    final maps = await _db.query(
      'chores',
      where: 'is_completed = 0',
      orderBy: 'due_date ASC',
    );
    return maps.map((m) => Chore.fromMap(m)).toList();
  }

  /// Query incomplete chores for a user
  Future<List<Chore>> queryIncompleteForUser(int userId) async {
    final maps = await _db.query(
      'chores',
      where: 'is_completed = 0 AND assigned_to_id = ?',
      whereArgs: [userId],
      orderBy: 'due_date ASC',
    );
    return maps.map((m) => Chore.fromMap(m)).toList();
  }

  /// Query by ID
  Future<Chore?> queryById(int id) async {
    final maps = await _db.query('chores', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return Chore.fromMap(maps.first);
  }

  /// Update a chore
  Future<void> update(Chore chore) async {
    await _db.update(
      'chores',
      chore.toMap(includeId: true),
      where: 'id = ?',
      whereArgs: [chore.id],
    );
  }

  /// Delete a chore
  Future<void> delete(int id) async {
    await _db.delete('chores', where: 'id = ?', whereArgs: [id]);
  }

  /// Query updated chores since a given timestamp (for sync)
  Future<List<Chore>> queryUpdatedSince(DateTime since) async {
    final isoString = since.toIso8601String();
    final maps = await _db.query(
      'chores',
      where: 'updated_at > ?',
      whereArgs: [isoString],
      orderBy: 'updated_at DESC',
    );
    return maps.map((m) => Chore.fromMap(m)).toList();
  }

  /// Mark a chore as completed
  Future<void> markCompleted(int id) async {
    await _db.update(
      'chores',
      {
        'is_completed': 1,
        'completed_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Mark a child chore as completed and waiting for parent proof review.
  Future<void> submitProof(int id, String proofPhotoPath) async {
    final now = DateTime.now().toIso8601String();
    await _db.update(
      'chores',
      {
        'is_completed': 1,
        'completed_at': now,
        'proof_photo_path': proofPhotoPath,
        'proof_submitted_at': now,
        'proof_status': 'pending',
        'proof_reviewed_at': null,
        'proof_reviewed_by': null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Review a submitted proof.
  Future<void> reviewProof({
    required int id,
    required bool approved,
    required int reviewedBy,
  }) async {
    final now = DateTime.now().toIso8601String();
    await _db.update(
      'chores',
      {
        'proof_status': approved ? 'approved' : 'rejected',
        'proof_reviewed_at': now,
        'proof_reviewed_by': reviewedBy,
        'is_completed': approved ? 1 : 0,
        'completed_at': approved ? now : null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Mark a chore as incomplete
  Future<void> markIncomplete(int id) async {
    await _db.update(
      'chores',
      {
        'is_completed': 0,
        'completed_at': null,
        'proof_status': 'none',
        'proof_reviewed_at': null,
        'proof_reviewed_by': null,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Get chores with rewards (for sync with allowance)
  Future<List<Chore>> queryRewardChores() async {
    final maps = await _db.query(
      'chores',
      where: 'reward_amount > 0 AND is_completed = 1',
      orderBy: 'completed_at DESC',
    );
    return maps.map((m) => Chore.fromMap(m)).toList();
  }
}
