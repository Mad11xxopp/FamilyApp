import '../database/emergency_contact_dao.dart';
import '../models/emergency_contact.dart';
import 'audit_log_service.dart';
import 'role_service.dart';

class EmergencyContactService {
  final EmergencyContactDao _dao;
  final RoleService _roles;
  final AuditLogService? _audit;

  EmergencyContactService({
    required EmergencyContactDao dao,
    required RoleService roles,
    AuditLogService? audit,
  }) : _dao = dao,
       _roles = roles,
       _audit = audit;

  Future<List<EmergencyContact>> getContacts() =>
      _dao.fetchAll(familyId: _roles.currentMember?.familyId);

  Future<List<EmergencyContact>> getContactsForChild(int childId) =>
      _dao.fetchForChild(childId);

  Future<int> addContact(EmergencyContact contact) async {
    final familyId = contact.familyId ?? _roles.currentMember?.familyId;
    final id = await _dao.insert(contact.copyWith(familyId: familyId));
    await _audit?.record(
      action: 'create',
      targetType: 'emergency_contact',
      targetId: id,
      summary: 'Added emergency contact "${contact.name}"',
      familyId: familyId,
    );
    return id;
  }

  Future<void> updateContact(EmergencyContact contact) async {
    await _dao.update(contact.copyWith(updatedAt: DateTime.now()));
    await _audit?.record(
      action: 'update',
      targetType: 'emergency_contact',
      targetId: contact.id,
      summary: 'Updated emergency contact "${contact.name}"',
      familyId: contact.familyId,
    );
  }

  Future<void> deleteContact(EmergencyContact contact) async {
    if (contact.id == null) return;
    await _dao.delete(contact.id!);
    await _audit?.record(
      action: 'delete',
      targetType: 'emergency_contact',
      targetId: contact.id,
      summary: 'Deleted emergency contact "${contact.name}"',
      familyId: contact.familyId,
    );
  }
}
