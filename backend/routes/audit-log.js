// routes/audit-log.js
// Append-only family audit log.

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

router.get('/', authorize('Admin', 'Parent'), (req, res) => {
  const limit = Math.min(Number(req.query.limit) || 100, 500);
  const params = [req.user.family_id];
  const filters = ['family_id = ?'];

  if (req.query.entity_type) {
    filters.push('entity_type = ?');
    params.push(String(req.query.entity_type));
  }
  if (req.query.since) {
    filters.push('created_at > ?');
    params.push(String(req.query.since));
  }

  params.push(limit);

  const rows = db.prepare(`
    SELECT * FROM audit_log
    WHERE ${filters.join(' AND ')}
    ORDER BY created_at DESC, id DESC
    LIMIT ?
  `).all(...params);

  res.json(rows);
});

router.get('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const row = db.prepare(`
    SELECT * FROM audit_log
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!row) return res.status(404).json({ error: 'Audit log entry not found.' });
  res.json(row);
});

router.post('/', authorize('Admin', 'Parent'), (req, res) => {
  const { action, entity_type, entity_id, metadata } = req.body;

  if (!action || !entity_type) {
    return res.status(400).json({ error: 'action and entity_type are required.' });
  }

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action,
    entityType: entity_type,
    entityId: entity_id,
    metadata,
  });

  const created = db.prepare(`
    SELECT * FROM audit_log
    WHERE family_id = ?
    ORDER BY id DESC
    LIMIT 1
  `).get(req.user.family_id);

  res.status(201).json(created);
});

module.exports = router;
