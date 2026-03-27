import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/family.dart';
import '../models/family_member.dart';
import '../models/child.dart';
import '../repositories/child_repository.dart';

/// Service for creating/joining families and managing family membership.
///
/// Each user belongs to exactly one family. All shared data (schedule,
/// budget, health) is scoped to the family via `family_id`.
class FamilyService {
  final DBHelper _db;
  final ChildRepository _childRepo;

  FamilyService(this._db, this._childRepo);

  // ── Family CRUD ────────────────────────────────────────────────────────────

  /// Create a new family and assign the creator as a member.
  /// Returns the created [Family] with its generated id.
  Future<Family> createFamily({
    required String name,
    required String creatorUid,
  }) async {
    // Generate a unique code (retry on collision).
    String code;
    List<Map<String, dynamic>> existing;
    do {
      code = Family.generateCode();
      existing = await _db.queryAll(
        'families',
        where: 'family_code = ?',
        whereArgs: [code],
        limit: 1,
      );
    } while (existing.isNotEmpty);

    final family = Family(
      name: name,
      familyCode: code,
      createdBy: creatorUid,
    );
    final id = await _db.insert('families', family.toMap());
    final created = family.copyWith(id: id);

    // Link the creator to this family.
    await _assignFamilyToMember(creatorUid, id);

    return created;
  }

  /// Look up a family by its invite code.
  Future<Family?> findByCode(String code) async {
    final rows = await _db.queryAll(
      'families',
      where: 'family_code = ?',
      whereArgs: [code.toUpperCase().trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Family.fromMap(rows.first);
  }

  /// Join an existing family using an invite code.
  ///
  /// If the user's role is [FamilyRole.child], a [Child] profile is
  /// automatically created and linked to the user for the Health module.
  Future<Family?> joinFamily({
    required String code,
    required String uid,
    required FamilyRole role,
    required String userName,
  }) async {
    final family = await findByCode(code);
    if (family == null || family.id == null) return null;

    // Link the user to the family.
    await _assignFamilyToMember(uid, family.id!);

    // If joining as a child, auto-create a Child profile for health tracking.
    if (role == FamilyRole.child) {
      await _createChildProfileForUser(
        uid: uid,
        name: userName,
        familyId: family.id!,
      );
    }

    return family;
  }

  /// Get the family for a given user UID.
  Future<Family?> getFamilyForUser(String uid) async {
    final memberRows = await _db.queryAll(
      'family_members',
      where: 'uid = ?',
      whereArgs: [uid],
      limit: 1,
    );
    if (memberRows.isEmpty) return null;
    final familyId = memberRows.first['family_id'] as int?;
    if (familyId == null) return null;

    final familyRows = await _db.queryAll(
      'families',
      where: 'id = ?',
      whereArgs: [familyId],
      limit: 1,
    );
    if (familyRows.isEmpty) return null;
    return Family.fromMap(familyRows.first);
  }

  /// Get the family by its id.
  Future<Family?> getFamilyById(int id) async {
    final rows = await _db.queryAll(
      'families',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Family.fromMap(rows.first);
  }

  /// Get all members of a family.
  Future<List<FamilyMember>> getFamilyMembers(int familyId) async {
    final rows = await _db.queryAll(
      'family_members',
      where: 'family_id = ?',
      whereArgs: [familyId],
      orderBy: 'created_at',
    );
    return rows.map((r) => FamilyMember.fromMap(r)).toList();
  }

  /// Get the current user's family id (convenience).
  Future<int?> getFamilyIdForUser(String uid) async {
    final rows = await _db.queryAll(
      'family_members',
      where: 'uid = ?',
      whereArgs: [uid],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['family_id'] as int?;
  }

  /// Check whether the user already belongs to a family.
  Future<bool> userHasFamily(String uid) async {
    final id = await getFamilyIdForUser(uid);
    return id != null;
  }

  // ── Internal helpers ───────────────────────────────────────────────────────

  /// Update the `family_id` column on an existing family_members row.
  Future<void> _assignFamilyToMember(String uid, int familyId) async {
    final db = await _db.database;
    await db.rawUpdate(
      'UPDATE family_members SET family_id = ?, updated_at = ? WHERE uid = ?',
      [familyId, DateTime.now().toIso8601String(), uid],
    );
  }

  /// Create a Child profile linked to a user who joined with role = child.
  Future<void> _createChildProfileForUser({
    required String uid,
    required String name,
    required int familyId,
  }) async {
    // Avoid duplicate child profiles for the same user.
    final existing = await _db.queryAll(
      'children',
      where: 'linked_user_id = ?',
      whereArgs: [uid],
      limit: 1,
    );
    if (existing.isNotEmpty) return;

    final child = Child(
      name: name,
      age: 0, // To be updated by parents
      gender: 'Unknown',
      photoUrl: '',
      medications: [],
      illnesses: [],
      familyId: familyId,
      linkedUserId: uid,
    );
    await _childRepo.add(child);
  }
}
