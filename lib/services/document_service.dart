import 'dart:convert';

import '../database/document_dao.dart';
import '../database/sync_queue_dao.dart';
import '../models/family_document.dart';
import 'audit_log_service.dart';
import 'role_service.dart';

class DocumentService {
  final DocumentDao _dao;
  final RoleService _roles;
  final AuditLogService? _audit;
  final SyncQueueDao? _queue;

  DocumentService({
    required DocumentDao dao,
    required RoleService roles,
    AuditLogService? audit,
    SyncQueueDao? queue,
  }) : _dao = dao,
       _roles = roles,
       _audit = audit,
       _queue = queue;

  Future<List<FamilyDocument>> getDocuments() =>
      _dao.fetchAll(familyId: _roles.currentMember?.familyId);

  Future<int> addDocument(FamilyDocument document) async {
    final familyId = document.familyId ?? _roles.currentMember?.familyId;
    final saved = document.copyWith(familyId: familyId);
    final id = await _dao.insert(saved);
    await _enqueue('create', id, saved.copyWith(id: id));
    await _audit?.record(
      action: 'create',
      targetType: 'document',
      targetId: id,
      summary: 'Added document "${document.title}"',
      familyId: familyId,
    );
    return id;
  }

  Future<void> updateDocument(FamilyDocument document) async {
    final updated = document.copyWith(updatedAt: DateTime.now());
    await _dao.update(updated);
    if (updated.id != null) {
      await _enqueue('update', updated.id!, updated);
    }
    await _audit?.record(
      action: 'update',
      targetType: 'document',
      targetId: document.id,
      summary: 'Updated document "${document.title}"',
      familyId: document.familyId,
    );
  }

  Future<void> deleteDocument(FamilyDocument document) async {
    if (document.id == null) return;
    await _dao.delete(document.id!);
    await _enqueue('delete', document.id!, null);
    await _audit?.record(
      action: 'delete',
      targetType: 'document',
      targetId: document.id,
      summary: 'Deleted document "${document.title}"',
      familyId: document.familyId,
    );
  }

  Future<void> _enqueue(
    String operation,
    int localId,
    FamilyDocument? document,
  ) async {
    await _queue?.enqueue(
      SyncQueueEntry(
        module: 'document',
        operation: operation,
        localId: localId,
        payload: document == null ? null : jsonEncode(document.toMap()),
      ),
    );
  }
}
