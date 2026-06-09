import '../core/constants.dart';
import '../models/family_member.dart';
import '../database/db_helper.dart';

/// Role-Based Access Control service.
/// Checks permissions for the currently active family member.
class RoleService {
  final DBHelper _db;
  FamilyMember? _currentMember;

  RoleService(this._db);

  FamilyMember? get currentMember => _currentMember;
  FamilyRole? get currentRole => _currentMember?.role;

  /// Load member from DB by Firebase UID (called after login).
  Future<void> loadMember(String uid) async {
    final rows = await _db.queryAll(
      'family_members',
      where: 'uid = ?',
      whereArgs: [uid],
    );
    if (rows.isNotEmpty) {
      _currentMember = FamilyMember.fromMap(rows.first);
    }
  }

  /// Returns true if no family members exist yet (first user scenario).
  Future<bool> isFirstUser() async {
    final rows = await _db.queryAll('family_members', limit: 1);
    return rows.isEmpty;
  }

  /// Register a new family member.
  Future<FamilyMember> registerMember({
    required String uid,
    required String name,
    required FamilyRole role,
    String? firstName,
    String? lastName,
    int? birthYear,
    String? phone,
    String? email,
  }) async {
    final member = FamilyMember(
      uid: uid,
      name: name,
      firstName: firstName,
      lastName: lastName,
      birthYear: birthYear,
      phone: phone,
      role: role,
      email: email,
    );
    final id = await _db.insert('family_members', member.toMap());
    _currentMember = member.copyWith(id: id);
    return _currentMember!;
  }

  /// Load or check if member exists. Returns true if member already registered.
  Future<bool> ensureMemberLoaded({required String uid}) async {
    await loadMember(uid);
    return _currentMember != null;
  }

  /// Get all family members (for admin role management screen).
  Future<List<FamilyMember>> getAllMembers() async {
    final rows = await _db.queryAll('family_members', orderBy: 'created_at');
    return rows.map((r) => FamilyMember.fromMap(r)).toList();
  }

  /// Update a member's role (admin only).
  Future<void> updateMemberRole(int memberId, FamilyRole newRole) async {
    await _db.update('family_members', {
      'role': newRole.name,
      'updated_at': DateTime.now().toIso8601String(),
    }, id: memberId);
    // Refresh current member if it was changed.
    if (_currentMember?.id == memberId) {
      _currentMember = _currentMember!.copyWith(role: newRole);
    }
  }

  bool can(Permission permission) =>
      _currentMember?.hasPermission(permission) ?? false;

  void clear() => _currentMember = null;
}
