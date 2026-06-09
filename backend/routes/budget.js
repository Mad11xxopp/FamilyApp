// routes/budget.js
// Budget / Expense CRUD endpoints with role-based access control
//
// Roles:
//   Admin, Parent   → full CRUD on all family budget entries
//   Caregiver       → can view all entries; can create/edit/delete only their own
//   Child           → read-only access to all entries

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');
const financeService = require('../services/finance-service');

const router = express.Router();

// All budget routes require authentication and a family boundary.
router.use(authenticate, requireFamilyScope);

// ── Helpers ────────────────────────────────────────────────────

/**
 * Return true if the user may modify (edit/delete) this budget entry.
 * - Admin / Parent → always
 * - Caregiver      → only their own entries
 * - Child          → never
 */
function canModify(entry, user) {
  if (['Admin', 'Parent'].includes(user.role)) return true;
  if (user.role === 'Caregiver') return entry.user_id === user.id;
  return false;
}

// ── GET /budget ────────────────────────────────────────────────
// Get all budget entries visible to the current user.
// Admin / Parent / Caregiver / Child can all view the family budget.
router.get('/', (req, res) => {
  const entries = db.prepare(
    'SELECT * FROM budget WHERE family_id = ? ORDER BY date DESC'
  ).all(req.user.family_id);

  res.json(entries);
});

router.get('/forecast', (req, res) => {
  try {
    res.json(financeService.budgetForecast({ familyId: req.user.family_id }));
  } catch (error) {
    res.status(error.statusCode || 500).json({ error: error.message });
  }
});

router.post('/simulation', authorize('Admin', 'Parent'), (req, res) => {
  try {
    res.json(financeService.budgetSimulation({
      familyId: req.user.family_id,
      body: req.body,
    }));
  } catch (error) {
    res.status(error.statusCode || 500).json({ error: error.message });
  }
});

// ── GET /budget/:id ────────────────────────────────────────────
router.get('/:id', (req, res) => {
  const entry = db.prepare(
    'SELECT * FROM budget WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!entry) {
    return res.status(404).json({ error: 'Budget entry not found.' });
  }
  res.json(entry);
});

// ── POST /budget ───────────────────────────────────────────────
// Create a new budget entry (Admin, Parent, Caregiver only).
router.post('/', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const { title, name, category, amount, type, date } = req.body;

  // Accept "title" or "name" — both map to the `name` column
  const entryName = title || name;

  if (!entryName || amount === undefined) {
    return res.status(400).json({ error: 'Title (or name) and amount are required.' });
  }

  const validTypes = ['expense', 'income', 'goal'];
  const entryType = validTypes.includes(type) ? type : 'expense';

  const result = db.prepare(
    `INSERT INTO budget (family_id, user_id, name, category, amount, type, date)
     VALUES (?, ?, ?, ?, ?, ?, ?)`
  ).run(req.user.family_id, req.user.id, entryName, category || null, amount, entryType, date || null);

  const created = db.prepare('SELECT * FROM budget WHERE id = ?').get(result.lastInsertRowid);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'budget.created',
    entityType: 'budget',
    entityId: created.id,
    metadata: { name: created.name, amount: created.amount, type: created.type },
  });
  res.status(201).json(created);
});

// ── PUT /budget/:id ────────────────────────────────────────────
// Update an existing budget entry.
router.put('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM budget WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Budget entry not found.' });
  }
  if (!canModify(existing, req.user)) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }

  const { title, name, category, amount, type, date } = req.body;

  // Accept "title" or "name"
  const entryName = title || name;

  db.prepare(
    `UPDATE budget
     SET name = ?, category = ?, amount = ?, type = ?, date = ?,
         updated_at = datetime('now')
     WHERE id = ? AND family_id = ?`
  ).run(
    entryName ?? existing.name,
    category ?? existing.category,
    amount ?? existing.amount,
    type ?? existing.type,
    date ?? existing.date,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare('SELECT * FROM budget WHERE id = ?').get(req.params.id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'budget.updated',
    entityType: 'budget',
    entityId: updated.id,
    metadata: { name: updated.name, amount: updated.amount, type: updated.type },
  });
  res.json(updated);
});

// ── DELETE /budget/:id ─────────────────────────────────────────
// Delete a budget entry (Admin, Parent, or owning Caregiver).
router.delete('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM budget WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Budget entry not found.' });
  }
  if (!canModify(existing, req.user)) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }

  db.prepare('DELETE FROM budget WHERE id = ? AND family_id = ?').run(req.params.id, req.user.family_id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'budget.deleted',
    entityType: 'budget',
    entityId: req.params.id,
    metadata: { name: existing.name, amount: existing.amount },
  });
  res.json({ message: 'Budget entry deleted.' });
});

module.exports = router;
