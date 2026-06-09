// routes/documents.js
// Family documents metadata. Actual file bytes can live in private cloud storage.

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

const VALID_TYPES = new Set(['pdf', 'photo', 'image', 'other']);

function normalizeFileType(value) {
  const type = String(value || 'other').toLowerCase();
  return VALID_TYPES.has(type) ? type : 'other';
}

router.get('/', (req, res) => {
  const rows = db.prepare(`
    SELECT * FROM documents
    WHERE family_id = ?
    ORDER BY folder_name ASC, child_id ASC, updated_at DESC
  `).all(req.user.family_id);

  res.json(rows);
});

router.get('/:id', (req, res) => {
  const document = db.prepare(`
    SELECT * FROM documents
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!document) return res.status(404).json({ error: 'Document not found.' });
  res.json(document);
});

router.post('/', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const {
    child_id,
    member_name,
    folder_name,
    title,
    category,
    file_name,
    file_type,
    storage_path,
    mime_type,
    size_bytes,
    notes,
    protected: protectedValue,
  } = req.body;

  if (!title || !file_name || !storage_path) {
    return res.status(400).json({ error: 'title, file_name, and storage_path are required.' });
  }

  const result = db.prepare(`
    INSERT INTO documents (
      family_id, uploaded_by, child_id, member_name, folder_name, title,
      category, file_name, file_type, storage_path, mime_type, size_bytes,
      notes, protected, sync_status
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    req.user.family_id,
    req.user.id,
    child_id || null,
    member_name || null,
    folder_name || member_name || 'Family',
    title,
    category || 'other',
    file_name,
    normalizeFileType(file_type),
    storage_path,
    mime_type || null,
    size_bytes || null,
    notes || null,
    protectedValue === undefined ? 1 : Number(Boolean(protectedValue)),
    'pending'
  );

  const created = db.prepare('SELECT * FROM documents WHERE id = ? AND family_id = ?')
    .get(result.lastInsertRowid, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'document.created',
    entityType: 'document',
    entityId: created.id,
    metadata: { title, file_type: created.file_type, folder_name: created.folder_name },
  });

  res.status(201).json(created);
});

router.put('/:id', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const existing = db.prepare(`
    SELECT * FROM documents
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!existing) return res.status(404).json({ error: 'Document not found.' });

  const {
    child_id,
    member_name,
    folder_name,
    title,
    category,
    file_name,
    file_type,
    storage_path,
    mime_type,
    size_bytes,
    notes,
    protected: protectedValue,
    sync_status,
  } = req.body;

  db.prepare(`
    UPDATE documents
    SET child_id = ?, member_name = ?, folder_name = ?, title = ?, category = ?,
        file_name = ?, file_type = ?, storage_path = ?, mime_type = ?,
        size_bytes = ?, notes = ?, protected = ?, sync_status = ?,
        updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(
    child_id !== undefined ? child_id : existing.child_id,
    member_name !== undefined ? member_name : existing.member_name,
    folder_name !== undefined ? folder_name : existing.folder_name,
    title ?? existing.title,
    category ?? existing.category,
    file_name ?? existing.file_name,
    file_type !== undefined ? normalizeFileType(file_type) : existing.file_type,
    storage_path ?? existing.storage_path,
    mime_type !== undefined ? mime_type : existing.mime_type,
    size_bytes !== undefined ? size_bytes : existing.size_bytes,
    notes !== undefined ? notes : existing.notes,
    protectedValue !== undefined ? Number(Boolean(protectedValue)) : existing.protected,
    sync_status ?? existing.sync_status,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare('SELECT * FROM documents WHERE id = ? AND family_id = ?')
    .get(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'document.updated',
    entityType: 'document',
    entityId: updated.id,
    metadata: { title: updated.title, file_type: updated.file_type },
  });

  res.json(updated);
});

router.delete('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare(`
    SELECT * FROM documents
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!existing) return res.status(404).json({ error: 'Document not found.' });

  db.prepare('DELETE FROM documents WHERE id = ? AND family_id = ?')
    .run(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'document.deleted',
    entityType: 'document',
    entityId: req.params.id,
    metadata: { title: existing.title, file_name: existing.file_name },
  });

  res.json({ message: 'Document deleted.' });
});

module.exports = router;
