import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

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
  final FirebaseFirestore _firestore;

  static const _firestoreTimeout = Duration(seconds: 6);

  FamilyService(this._db, this._childRepo, {FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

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

    final family = Family(name: name, familyCode: code, createdBy: creatorUid);
    final id = await _db.insert('families', family.toMap());
    final created = family.copyWith(id: id);

    // Link the creator to this family.
    await _assignFamilyToMember(creatorUid, id);
    await ensureFirestoreBootstrap(uid: creatorUid, family: created);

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
    int? birthYear,
  }) async {
    final normalizedCode = code.toUpperCase().trim();
    final family =
        await findByCode(normalizedCode) ??
        await _joinRemoteFamilyByCode(
          code: normalizedCode,
          uid: uid,
          role: role,
          userName: userName,
          birthYear: birthYear,
        );
    if (family == null || family.id == null) return null;

    // Link the user to the family.
    await _assignFamilyToMember(uid, family.id!);
    await ensureFirestoreBootstrap(uid: uid, family: family);

    // If joining as a child, auto-create a Child profile for health tracking.
    if (role == FamilyRole.child) {
      await _createChildProfileForUser(
        uid: uid,
        name: userName,
        birthYear: birthYear,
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

  /// Restore the local family/member rows from Firestore on a fresh device.
  ///
  /// Firebase Auth knows the user, but SQLite is per-device. Without this
  /// restore step, a second phone looks like a new local user after login.
  Future<bool> restoreMembershipFromFirestore({
    required String uid,
    String? email,
  }) async {
    try {
      final memberQuery = await _firestore
          .collectionGroup('members')
          .where('uid', isEqualTo: uid)
          .limit(1)
          .get()
          .timeout(_firestoreTimeout);
      if (memberQuery.docs.isEmpty) return false;

      final memberDoc = memberQuery.docs.first;
      final familyRef = memberDoc.reference.parent.parent;
      if (familyRef == null) return false;

      final familySnapshot = await familyRef.get().timeout(_firestoreTimeout);
      if (!familySnapshot.exists) return false;

      final now = DateTime.now();
      final familyData = familySnapshot.data() ?? {};
      final memberData = memberDoc.data();
      final familyCode =
          (familyData['family_code'] ??
                  memberData['family_code'] ??
                  familyRef.id)
              .toString();
      final family = Family(
        name: familyData['name']?.toString() ?? 'Family $familyCode',
        familyCode: familyCode,
        createdBy: familyData['created_by']?.toString() ?? '',
        createdAt: _parseDate(familyData['created_at']) ?? now,
        updatedAt: _parseDate(familyData['updated_at']) ?? now,
      );
      final familyId = await _upsertLocalFamily(family);

      final member = FamilyMember(
        uid: uid,
        name:
            memberData['name']?.toString() ?? email?.split('@').first ?? 'User',
        firstName: memberData['first_name'] as String?,
        lastName: memberData['last_name'] as String?,
        birthYear: (memberData['birth_year'] as num?)?.toInt(),
        phone: memberData['phone'] as String?,
        role: parseRole(memberData['role']?.toString() ?? 'child'),
        email: memberData['email']?.toString() ?? email,
        avatarUrl: memberData['avatar_url'] as String?,
        familyId: familyId,
        createdAt: _parseDate(memberData['created_at']) ?? now,
        updatedAt: _parseDate(memberData['updated_at']) ?? now,
      );
      await _upsertLocalMember(member);

      if (member.role == FamilyRole.child) {
        await _createChildProfileForUser(
          uid: uid,
          name: member.name,
          birthYear: member.birthYear,
          familyId: familyId,
        );
      }

      return true;
    } on TimeoutException catch (error) {
      debugPrint('Firestore membership restore timed out for $uid: $error');
      return false;
    } on FirebaseException catch (error) {
      debugPrint(
        'Firestore membership restore failed for $uid: '
        '${error.code} ${error.message ?? ''}',
      );
      return false;
    } catch (error) {
      debugPrint('Firestore membership restore failed for $uid: $error');
      return false;
    }
  }

  /// Ensure the Firestore bootstrap documents exist for sync rules:
  /// `families/{familyCode}` and `families/{familyCode}/members/{uid}`.
  ///
  /// Firestore writes can fail when offline or when rules reject stale local
  /// state. Local SQLite remains the source of truth and this method is retried
  /// on later app launches.
  Future<void> ensureFirestoreBootstrap({
    required String uid,
    Family? family,
    FamilyMember? member,
  }) async {
    final localFamily = family ?? await getFamilyForUser(uid);
    if (localFamily == null) return;

    final localMember = member ?? await _memberForUid(uid);

    if (localFamily.createdBy == uid) {
      await _safeFirestoreWrite(
        description: 'family ${localFamily.familyCode}',
        action:
            () => _familyDoc(
              localFamily.familyCode,
            ).set(_familyFirestoreData(localFamily), SetOptions(merge: true)),
      );
    }

    if (localMember != null) {
      await _safeFirestoreWrite(
        description: 'family member ${localMember.uid}',
        action:
            () => _memberDoc(localFamily.familyCode, localMember.uid).set(
              _memberFirestoreData(localMember, localFamily),
              SetOptions(merge: true),
            ),
      );
    }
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

  Future<FamilyMember?> _memberForUid(String uid) async {
    final rows = await _db.queryAll(
      'family_members',
      where: 'uid = ?',
      whereArgs: [uid],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return FamilyMember.fromMap(rows.first);
  }

  Future<int> _upsertLocalFamily(Family family) async {
    final existing = await _db.queryAll(
      'families',
      where: 'family_code = ?',
      whereArgs: [family.familyCode],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final id = (existing.first['id'] as num).toInt();
      final db = await _db.database;
      await db.update(
        'families',
        family.copyWith(id: id).toMap(),
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    }
    return _db.insert('families', family.toMap());
  }

  Future<int> _upsertLocalMember(FamilyMember member) async {
    final existing = await _db.queryAll(
      'family_members',
      where: 'uid = ?',
      whereArgs: [member.uid],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      final id = (existing.first['id'] as num).toInt();
      final db = await _db.database;
      await db.update(
        'family_members',
        member.copyWith(id: id).toMap(),
        where: 'id = ?',
        whereArgs: [id],
      );
      return id;
    }
    return _db.insert('family_members', member.toMap());
  }

  DocumentReference<Map<String, dynamic>> _familyDoc(String familyCode) =>
      _firestore.collection('families').doc(familyCode);

  DocumentReference<Map<String, dynamic>> _memberDoc(
    String familyCode,
    String uid,
  ) => _familyDoc(familyCode).collection('members').doc(uid);

  Map<String, dynamic> _familyFirestoreData(Family family) => {
    'name': family.name,
    'family_code': family.familyCode,
    'created_by': family.createdBy,
    'local_id': family.id,
    'created_at': family.createdAt.toIso8601String(),
    'updated_at': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> _memberFirestoreData(
    FamilyMember member,
    Family family,
  ) => {
    'uid': member.uid,
    'name': member.name,
    'first_name': member.firstName,
    'last_name': member.lastName,
    'birth_year': member.birthYear,
    'phone': member.phone,
    'role': member.role.name,
    'email': member.email,
    'avatar_url': member.avatarUrl,
    'family_code': family.familyCode,
    'local_family_id': family.id,
    'local_member_id': member.id,
    'created_at': member.createdAt.toIso8601String(),
    'updated_at': FieldValue.serverTimestamp(),
  };

  Future<void> _safeFirestoreWrite({
    required String description,
    required Future<void> Function() action,
  }) async {
    try {
      await action().timeout(_firestoreTimeout);
    } on TimeoutException catch (error) {
      debugPrint('Firestore bootstrap timed out for $description: $error');
    } on FirebaseException catch (error) {
      debugPrint(
        'Firestore bootstrap skipped for $description: '
        '${error.code} ${error.message ?? ''}',
      );
    } catch (error) {
      debugPrint('Firestore bootstrap skipped for $description: $error');
    }
  }

  Future<Family?> _joinRemoteFamilyByCode({
    required String code,
    required String uid,
    required FamilyRole role,
    required String userName,
    int? birthYear,
  }) async {
    final now = DateTime.now();
    final provisionalFamily = Family(
      name: 'Family $code',
      familyCode: code,
      createdBy: '',
      createdAt: now,
      updatedAt: now,
    );
    final provisionalMember = FamilyMember(
      uid: uid,
      name: userName,
      birthYear: birthYear,
      role: role,
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _memberDoc(code, uid)
          .set(
            _memberFirestoreData(provisionalMember, provisionalFamily),
            SetOptions(merge: true),
          )
          .timeout(_firestoreTimeout);

      final snapshot = await _familyDoc(code).get().timeout(_firestoreTimeout);
      if (!snapshot.exists) return null;

      final data = snapshot.data() ?? {};
      final family = Family(
        name: data['name'] as String? ?? 'Family $code',
        familyCode: data['family_code'] as String? ?? code,
        createdBy: data['created_by'] as String? ?? '',
        createdAt: _parseDate(data['created_at']) ?? now,
        updatedAt: _parseDate(data['updated_at']) ?? now,
      );
      final id = await _db.insert('families', family.toMap());
      return family.copyWith(id: id);
    } on TimeoutException catch (error) {
      debugPrint('Remote family join timed out for $code: $error');
      return null;
    } on FirebaseException catch (error) {
      debugPrint(
        'Remote family join failed for $code: '
        '${error.code} ${error.message ?? ''}',
      );
      return null;
    } catch (error) {
      debugPrint('Remote family join failed for $code: $error');
      return null;
    }
  }

  DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  /// Create a Child profile linked to a user who joined with role = child.
  Future<void> _createChildProfileForUser({
    required String uid,
    required String name,
    int? birthYear,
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

    final age =
        birthYear == null
            ? 0
            : (DateTime.now().year - birthYear).clamp(0, 120).toInt();
    final child = Child(
      name: name,
      age: age,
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
