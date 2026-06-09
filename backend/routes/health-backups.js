// routes/health-backups.js
// Encrypted health-record backups. The server stores ciphertext only.

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

router.get('/', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const rows = db.prepare(`
    SELECT id, family_id, created_by, child_id, child_name, payload_version,
           key_id, device_id, created_at, updated_at
    FROM encrypted_health_backups
    WHERE family_id = ?
    ORDER BY updated_at DESC, id DESC
  `).all(req.user.family_id);

  res.json(rows);
});

router.get('/:id', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const backup = db.prepare(`
    SELECT * FROM encrypted_health_backups
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!backup) return res.status(404).json({ error: 'Health backup not found.' });
  res.json(backup);
});

router.post('/', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const {
    child_id,
    child_name,
    encrypted_payload,
    payload_version,
    key_id,
    device_id,
  } = req.body;

  if (!encrypted_payload) {
    return res.status(400).json({ error: 'encrypted_payload is required.' });
  }

  const result = db.prepare(`
    INSERT INTO encrypted_health_backups (
      family_id, created_by, child_id, child_name, encrypted_payload,
      payload_version, key_id, device_id
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    req.user.family_id,
    req.user.id,
    child_id || null,
    child_name || null,
    encrypted_payload,
    payload_version || 'enc:v1',
    key_id || null,
    device_id || null
  );

  const created = db.prepare('SELECT * FROM encrypted_health_backups WHERE id = ? AND family_id = ?')
    .get(result.lastInsertRowid, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'health_backup.created',
    entityType: 'health_backup',
    entityId: created.id,
    metadata: { child_id, child_name, payload_version: created.payload_version, device_id },
  });

  res.status(201).json(created);
});

router.delete('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare(`
    SELECT * FROM encrypted_health_backups
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!existing) return res.status(404).json({ error: 'Health backup not found.' });

  db.prepare('DELETE FROM encrypted_health_backups WHERE id = ? AND family_id = ?')
    .run(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'health_backup.deleted',
    entityType: 'health_backup',
    entityId: req.params.id,
    metadata: { child_id: existing.child_id, device_id: existing.device_id },
  });

  res.json({ message: 'Health backup deleted.' });
});

module.exports = router;
