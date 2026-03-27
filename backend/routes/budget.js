// routes/budget.js
// Budget / Expense CRUD endpoints with role-based access control
//
// Roles:
//   Admin, Parent   → full CRUD on all family budget entries
//   Caregiver       → can view all entries; can create/edit/delete only their own
//   Child           → read-only access to all entries

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize } = require('../middleware/auth');

const router = express.Router();

// All budget routes require authentication
router.use(authenticate);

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
    'SELECT * FROM budget ORDER BY date DESC'
  ).all();

  res.json(entries);
});

// ── GET /budget/:id ────────────────────────────────────────────
router.get('/:id', (req, res) => {
  const entry = db.prepare(
    'SELECT * FROM budget WHERE id = ?'
  ).get(req.params.id);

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
    `INSERT INTO budget (user_id, name, category, amount, type, date)
     VALUES (?, ?, ?, ?, ?, ?)`
  ).run(req.user.id, entryName, category || null, amount, entryType, date || null);

  const created = db.prepare('SELECT * FROM budget WHERE id = ?').get(result.lastInsertRowid);
  res.status(201).json(created);
});

// ── PUT /budget/:id ────────────────────────────────────────────
// Update an existing budget entry.
router.put('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM budget WHERE id = ?'
  ).get(req.params.id);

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
     WHERE id = ?`
  ).run(
    entryName ?? existing.name,
    category ?? existing.category,
    amount ?? existing.amount,
    type ?? existing.type,
    date ?? existing.date,
    req.params.id
  );

  const updated = db.prepare('SELECT * FROM budget WHERE id = ?').get(req.params.id);
  res.json(updated);
});

// ── DELETE /budget/:id ─────────────────────────────────────────
// Delete a budget entry (Admin, Parent, or owning Caregiver).
router.delete('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM budget WHERE id = ?'
  ).get(req.params.id);

  if (!existing) {
    return res.status(404).json({ error: 'Budget entry not found.' });
  }
  if (!canModify(existing, req.user)) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }

  db.prepare('DELETE FROM budget WHERE id = ?').run(req.params.id);
  res.json({ message: 'Budget entry deleted.' });
});

module.exports = router;
