import '../database/audit_log_dao.dart';
import '../models/audit_log_entry.dart';
import 'role_service.dart';

class AuditLogService {
  final AuditLogDao _dao;
  final RoleService _roles;

  AuditLogService({required AuditLogDao dao, required RoleService roles})
    : _dao = dao,
      _roles = roles;

  Future<void> record({
    required String action,
    required String targetType,
    int? targetId,
    required String summary,
    int? familyId,
  }) async {
    final member = _roles.currentMember;
    await _dao.insert(
      AuditLogEntry(
        actorUid: member?.uid,
        actorName: member?.name,
        action: action,
        targetType: targetType,
        targetId: targetId,
        summary: summary,
        familyId: familyId ?? member?.familyId,
      ),
    );
  }

  Future<List<AuditLogEntry>> recent({int limit = 100}) {
    final familyId = _roles.currentMember?.familyId;
    return _dao.fetchRecent(familyId: familyId, limit: limit);
  }
}
