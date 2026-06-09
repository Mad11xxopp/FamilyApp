// routes/allowance-limits.js
// Spending limits for child allowance accounts.

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

function canViewLimit(limit, user) {
  if (['Admin', 'Parent', 'Caregiver'].includes(user.role)) return true;
  return user.role === 'Child' && limit.child_id === user.id;
}

function normalizeBlockedCategories(value) {
  if (Array.isArray(value)) return value.join(',');
  return value || null;
}

router.get('/', (req, res) => {
  let rows;

  if (['Admin', 'Parent', 'Caregiver'].includes(req.user.role)) {
    rows = db.prepare(`
      SELECT l.*, u.name as child_name
      FROM allowance_limits l
      LEFT JOIN users u ON l.child_id = u.id
      WHERE l.family_id = ?
      ORDER BY u.name ASC
    `).all(req.user.family_id);
  } else {
    rows = db.prepare(`
      SELECT l.*, u.name as child_name
      FROM allowance_limits l
      LEFT JOIN users u ON l.child_id = u.id
      WHERE l.family_id = ? AND l.child_id = ?
    `).all(req.user.family_id, req.user.id);
  }

  res.json(rows);
});

router.get('/child/:childId', (req, res) => {
  const limit = db.prepare(`
    SELECT l.*, u.name as child_name
    FROM allowance_limits l
    LEFT JOIN users u ON l.child_id = u.id
    WHERE l.family_id = ? AND l.child_id = ?
  `).get(req.user.family_id, req.params.childId);

  if (!limit) return res.status(404).json({ error: 'Allowance limit not found.' });
  if (!canViewLimit(limit, req.user)) return res.status(403).json({ error: 'Access denied.' });

  res.json(limit);
});

router.get('/:id', (req, res) => {
  const limit = db.prepare(`
    SELECT l.*, u.name as child_name
    FROM allowance_limits l
    LEFT JOIN users u ON l.child_id = u.id
    WHERE l.id = ? AND l.family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!limit) return res.status(404).json({ error: 'Allowance limit not found.' });
  if (!canViewLimit(limit, req.user)) return res.status(403).json({ error: 'Access denied.' });

  res.json(limit);
});

router.post('/', authorize('Admin', 'Parent'), (req, res) => {
  const {
    child_id,
    allowance_id,
    daily_limit,
    weekly_limit,
    monthly_limit,
    single_purchase_limit,
    blocked_categories,
    requires_parent_approval,
  } = req.body;

  if (!child_id) return res.status(400).json({ error: 'child_id is required.' });

  const child = db.prepare('SELECT id FROM users WHERE id = ? AND family_id = ? AND role = ?')
    .get(child_id, req.user.family_id, 'Child');
  if (!child) return res.status(404).json({ error: 'Child user not found in this family.' });

  db.prepare(`
    INSERT INTO allowance_limits (
      family_id, child_id, allowance_id, daily_limit, weekly_limit, monthly_limit,
      single_purchase_limit, blocked_categories, requires_parent_approval
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(family_id, child_id) DO UPDATE SET
      allowance_id = excluded.allowance_id,
      daily_limit = excluded.daily_limit,
      weekly_limit = excluded.weekly_limit,
      monthly_limit = excluded.monthly_limit,
      single_purchase_limit = excluded.single_purchase_limit,
      blocked_categories = excluded.blocked_categories,
      requires_parent_approval = excluded.requires_parent_approval,
      updated_at = datetime('now')
  `).run(
    req.user.family_id,
    child_id,
    allowance_id || null,
    daily_limit ?? null,
    weekly_limit ?? null,
    monthly_limit ?? null,
    single_purchase_limit ?? null,
    normalizeBlockedCategories(blocked_categories),
    Number(Boolean(requires_parent_approval))
  );

  const saved = db.prepare('SELECT * FROM allowance_limits WHERE family_id = ? AND child_id = ?')
    .get(req.user.family_id, child_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'allowance_limit.upserted',
    entityType: 'allowance_limit',
    entityId: saved.id,
    metadata: { child_id, daily_limit, weekly_limit, monthly_limit, single_purchase_limit },
  });

  res.status(201).json(saved);
});

router.put('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare('SELECT * FROM allowance_limits WHERE id = ? AND family_id = ?')
    .get(req.params.id, req.user.family_id);
  if (!existing) return res.status(404).json({ error: 'Allowance limit not found.' });

  const {
    allowance_id,
    daily_limit,
    weekly_limit,
    monthly_limit,
    single_purchase_limit,
    blocked_categories,
    requires_parent_approval,
  } = req.body;

  db.prepare(`
    UPDATE allowance_limits
    SET allowance_id = ?, daily_limit = ?, weekly_limit = ?, monthly_limit = ?,
        single_purchase_limit = ?, blocked_categories = ?, requires_parent_approval = ?,
        updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(
    allowance_id !== undefined ? allowance_id : existing.allowance_id,
    daily_limit !== undefined ? daily_limit : existing.daily_limit,
    weekly_limit !== undefined ? weekly_limit : existing.weekly_limit,
    monthly_limit !== undefined ? monthly_limit : existing.monthly_limit,
    single_purchase_limit !== undefined ? single_purchase_limit : existing.single_purchase_limit,
    blocked_categories !== undefined
      ? normalizeBlockedCategories(blocked_categories)
      : existing.blocked_categories,
    requires_parent_approval !== undefined
      ? Number(Boolean(requires_parent_approval))
      : existing.requires_parent_approval,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare('SELECT * FROM allowance_limits WHERE id = ? AND family_id = ?')
    .get(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'allowance_limit.updated',
    entityType: 'allowance_limit',
    entityId: updated.id,
    metadata: { child_id: updated.child_id },
  });

  res.json(updated);
});

router.delete('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare('SELECT * FROM allowance_limits WHERE id = ? AND family_id = ?')
    .get(req.params.id, req.user.family_id);
  if (!existing) return res.status(404).json({ error: 'Allowance limit not found.' });

  db.prepare('DELETE FROM allowance_limits WHERE id = ? AND family_id = ?')
    .run(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'allowance_limit.deleted',
    entityType: 'allowance_limit',
    entityId: req.params.id,
    metadata: { child_id: existing.child_id },
  });

  res.json({ message: 'Allowance limit deleted.' });
});

module.exports = router;
