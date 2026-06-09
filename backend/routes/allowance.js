// routes/allowance.js
// Allowance / Pocket money management with role-based access control
//
// Roles:
//   Admin, Parent   → full control: set weekly amounts, view & manage all allowances
//   Child           → view their own allowance balance & transaction history
//   Caregiver       → view all allowances

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');
const notificationService = require('../services/notificationService');
const financeService = require('../services/finance-service');

const router = express.Router();

// All allowance routes require authentication and a family boundary.
router.use(authenticate, requireFamilyScope);

// ── Helpers ────────────────────────────────────────────────────

/**
 * Can the user access this allowance record?
 * Admin / Parent → yes (can view all, modify). Child → only their own (view only). Caregiver → view all.
 */
function canView(allowance, user) {
  if (['Admin', 'Parent', 'Caregiver'].includes(user.role)) return true;
  if (user.role === 'Child') return allowance.child_id === user.id;
  return false;
}

function canModify(allowance, user) {
  if (['Admin', 'Parent'].includes(user.role)) return true;
  return false;
}

function startOfDayIso() {
  const date = new Date();
  date.setHours(0, 0, 0, 0);
  return date.toISOString();
}

function startOfWeekIso() {
  const date = new Date();
  const day = date.getDay() || 7;
  date.setDate(date.getDate() - day + 1);
  date.setHours(0, 0, 0, 0);
  return date.toISOString();
}

function startOfMonthIso() {
  const date = new Date();
  date.setDate(1);
  date.setHours(0, 0, 0, 0);
  return date.toISOString();
}

function spentSince(allowanceId, familyId, since) {
  const row = db.prepare(`
    SELECT COALESCE(SUM(amount), 0) as total
    FROM allowance_transactions
    WHERE family_id = ?
      AND allowance_id = ?
      AND type = 'debit'
      AND transaction_date >= ?
  `).get(familyId, allowanceId, since);
  return row.total || 0;
}

function validateDebitAgainstLimits(allowance, amount, familyId) {
  const limits = db.prepare(`
    SELECT * FROM allowance_limits
    WHERE family_id = ? AND child_id = ?
  `).get(familyId, allowance.child_id);

  if (!limits) return null;

  if (limits.single_purchase_limit != null && amount > limits.single_purchase_limit) {
    return `Amount exceeds single purchase limit (${limits.single_purchase_limit}).`;
  }
  if (limits.daily_limit != null && spentSince(allowance.id, familyId, startOfDayIso()) + amount > limits.daily_limit) {
    return `Amount exceeds daily spending limit (${limits.daily_limit}).`;
  }
  if (limits.weekly_limit != null && spentSince(allowance.id, familyId, startOfWeekIso()) + amount > limits.weekly_limit) {
    return `Amount exceeds weekly spending limit (${limits.weekly_limit}).`;
  }
  if (limits.monthly_limit != null && spentSince(allowance.id, familyId, startOfMonthIso()) + amount > limits.monthly_limit) {
    return `Amount exceeds monthly spending limit (${limits.monthly_limit}).`;
  }

  return null;
}

// ── GET /allowance ─────────────────────────────────────────────
// Get all allowances (filtered by role).
router.get('/', (req, res) => {
  let allowances;
  const familyId = req.user.family_id;

  if (['Admin', 'Parent'].includes(req.user.role)) {
    // Parents see all allowances for their children
    allowances = db.prepare(
      'SELECT a.*, u.name as child_name FROM allowance a ' +
      'LEFT JOIN users u ON a.child_id = u.id ' +
      'WHERE a.family_id = ? ' +
      'ORDER BY a.created_at DESC'
    ).all(familyId);
  } else if (req.user.role === 'Caregiver') {
    // Caregivers see all
    allowances = db.prepare(
      'SELECT a.*, u.name as child_name FROM allowance a ' +
      'LEFT JOIN users u ON a.child_id = u.id ' +
      'WHERE a.family_id = ? ' +
      'ORDER BY a.created_at DESC'
    ).all(familyId);
  } else {
    // Child sees only their own
    allowances = db.prepare(
      'SELECT a.*, u.name as child_name FROM allowance a ' +
      'LEFT JOIN users u ON a.child_id = u.id ' +
      'WHERE a.family_id = ? AND a.child_id = ?'
    ).all(familyId, req.user.id);
  }

  res.json(allowances);
});

// Parent-approved payout from the family wallet to a child's allowance balance.
router.post('/approve', authorize('Admin', 'Parent'), async (req, res) => {
  try {
    const childId = Number(req.body.child_id || req.body.childId);
    if (!childId) {
      return res.status(400).json({ error: 'child_id is required.' });
    }

    const result = await financeService.approveAllowancePayout({
      familyId: req.user.family_id,
      actor: req.user,
      childId,
      amountCents: financeService.amountToCents(req.body),
      currency: req.body.currency || 'usd',
      description: req.body.description || 'Allowance payout approved',
      idempotencyKey:
        req.headers['idempotency-key'] ||
        req.body.idempotencyKey ||
        req.body.idempotency_key,
      sourceModule: 'allowance',
      sourceId: childId,
    });

    res.status(result.duplicate ? 200 : 201).json(result);
  } catch (error) {
    res.status(error.statusCode || 500).json({
      error: error.message,
      ...(error.details || {}),
    });
  }
});

// ── GET /allowance/:id ──────────────────────────────────────────
router.get('/:id', (req, res) => {
  const allowance = db.prepare(
    'SELECT a.*, u.name as child_name FROM allowance a ' +
    'LEFT JOIN users u ON a.child_id = u.id ' +
    'WHERE a.id = ? AND a.family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!allowance) {
    return res.status(404).json({ error: 'Allowance record not found.' });
  }

  if (!canView(allowance, req.user)) {
    return res.status(403).json({ error: 'Access denied.' });
  }

  res.json(allowance);
});

// ── GET /allowance/:id/transactions ────────────────────────────
// Get transaction history for an allowance.
router.get('/:id/transactions', (req, res) => {
  const allowance = db.prepare(
    'SELECT * FROM allowance WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!allowance) {
    return res.status(404).json({ error: 'Allowance record not found.' });
  }

  if (!canView(allowance, req.user)) {
    return res.status(403).json({ error: 'Access denied.' });
  }

  const transactions = db.prepare(
    'SELECT * FROM allowance_transactions WHERE family_id = ? AND allowance_id = ? ORDER BY transaction_date DESC'
  ).all(req.user.family_id, req.params.id);

  res.json(transactions);
});

// ── POST /allowance ────────────────────────────────────────────
// Create new allowance for a child (Parents/Admins only).
router.post('/', authorize('Admin', 'Parent'), (req, res) => {
  const { child_id, weekly_amount } = req.body;

  if (!child_id || weekly_amount === undefined) {
    return res.status(400).json({ error: 'child_id and weekly_amount are required.' });
  }

  // Check if child exists
  const child = db.prepare('SELECT * FROM users WHERE id = ? AND family_id = ? AND role = ?')
    .get(child_id, req.user.family_id, 'Child');
  if (!child) {
    return res.status(404).json({ error: 'Child user not found.' });
  }

  // Check if allowance already exists
  const existing = db.prepare('SELECT id FROM allowance WHERE family_id = ? AND child_id = ?')
    .get(req.user.family_id, child_id);
  if (existing) {
    return res.status(409).json({ error: 'Allowance for this child already exists.' });
  }

  const result = db.prepare(
    `INSERT INTO allowance (family_id, child_id, parent_id, weekly_amount, current_balance)
     VALUES (?, ?, ?, ?, ?)`
  ).run(req.user.family_id, child_id, req.user.id, weekly_amount, 0);

  const created = db.prepare(
    'SELECT a.*, u.name as child_name FROM allowance a ' +
    'LEFT JOIN users u ON a.child_id = u.id ' +
    'WHERE a.id = ? AND a.family_id = ?'
  ).get(result.lastInsertRowid, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'allowance.created',
    entityType: 'allowance',
    entityId: created.id,
    metadata: { child_id, weekly_amount },
  });
  notificationService.createAndSendNotification({
    familyId: req.user.family_id,
    recipientUserIds: [created.child_id],
    createdBy: req.user.id,
    title: 'Allowance created',
    body: `${created.weekly_amount} weekly`,
    category: 'allowance',
    sourceModule: 'allowance',
    sourceId: created.id,
  }).catch((error) => console.error('Allowance notification failed:', error.message));

  res.status(201).json(created);
});

// ── PUT /allowance/:id ─────────────────────────────────────────
// Update allowance settings (weekly amount, etc).
router.put('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM allowance WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Allowance record not found.' });
  }

  const { weekly_amount } = req.body;

  db.prepare(
    `UPDATE allowance
     SET weekly_amount = ?, updated_at = datetime('now')
     WHERE id = ? AND family_id = ?`
  ).run(
    weekly_amount !== undefined ? weekly_amount : existing.weekly_amount,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare(
    'SELECT a.*, u.name as child_name FROM allowance a ' +
    'LEFT JOIN users u ON a.child_id = u.id ' +
    'WHERE a.id = ? AND a.family_id = ?'
  ).get(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'allowance.updated',
    entityType: 'allowance',
    entityId: updated.id,
    metadata: { weekly_amount: updated.weekly_amount },
  });
  notificationService.createAndSendNotification({
    familyId: req.user.family_id,
    recipientUserIds: [updated.child_id],
    createdBy: req.user.id,
    title: 'Allowance updated',
    body: `${updated.weekly_amount} weekly`,
    category: 'allowance',
    sourceModule: 'allowance',
    sourceId: updated.id,
  }).catch((error) => console.error('Allowance update notification failed:', error.message));

  res.json(updated);
});

// ── POST /allowance/:id/credit ─────────────────────────────────
// Manually credit money to child's allowance (Parents/Admins).
router.post('/:id/credit', authorize('Admin', 'Parent'), (req, res) => {
  const { amount, description } = req.body;

  if (!amount || amount <= 0) {
    return res.status(400).json({ error: 'Amount must be greater than 0.' });
  }

  const allowance = db.prepare(
    'SELECT * FROM allowance WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!allowance) {
    return res.status(404).json({ error: 'Allowance record not found.' });
  }

  const newBalance = allowance.current_balance + amount;
  const monthEarned = allowance.month_earned + amount;

  db.prepare(
    `UPDATE allowance
     SET current_balance = ?, month_earned = ?, updated_at = datetime('now')
     WHERE id = ? AND family_id = ?`
  ).run(newBalance, monthEarned, req.params.id, req.user.family_id);

  const transaction_date = new Date().toISOString();
  db.prepare(
    `INSERT INTO allowance_transactions (family_id, allowance_id, type, amount, description, transaction_date)
     VALUES (?, ?, ?, ?, ?, ?)`
  ).run(
    req.user.family_id,
    req.params.id,
    'credit',
    amount,
    description || 'Manual credit',
    transaction_date
  );

  const updated = db.prepare(
    'SELECT a.*, u.name as child_name FROM allowance a ' +
    'LEFT JOIN users u ON a.child_id = u.id ' +
    'WHERE a.id = ? AND a.family_id = ?'
  ).get(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'allowance.credited',
    entityType: 'allowance',
    entityId: updated.id,
    metadata: { amount, description },
  });
  notificationService.createAndSendNotification({
    familyId: req.user.family_id,
    recipientUserIds: [updated.child_id],
    createdBy: req.user.id,
    title: 'Allowance credited',
    body: description || `${amount}`,
    category: 'allowance',
    sourceModule: 'allowance',
    sourceId: updated.id,
  }).catch((error) => console.error('Allowance credit notification failed:', error.message));

  res.status(201).json({
    message: 'Allowance credited successfully.',
    allowance: updated,
  });
});

// ── POST /allowance/:id/debit ──────────────────────────────────
// Deduct money from child's allowance (Parents/Admins).
router.post('/:id/debit', authorize('Admin', 'Parent'), (req, res) => {
  const { amount, description } = req.body;

  if (!amount || amount <= 0) {
    return res.status(400).json({ error: 'Amount must be greater than 0.' });
  }

  const allowance = db.prepare(
    'SELECT * FROM allowance WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!allowance) {
    return res.status(404).json({ error: 'Allowance record not found.' });
  }

  if (allowance.current_balance < amount) {
    return res.status(400).json({
      error: 'Insufficient balance.',
      current_balance: allowance.current_balance,
    });
  }

  const limitError = validateDebitAgainstLimits(allowance, amount, req.user.family_id);
  if (limitError) {
    return res.status(400).json({ error: limitError });
  }

  const newBalance = allowance.current_balance - amount;
  const monthSpent = allowance.month_spent + amount;

  db.prepare(
    `UPDATE allowance
     SET current_balance = ?, month_spent = ?, updated_at = datetime('now')
     WHERE id = ? AND family_id = ?`
  ).run(newBalance, monthSpent, req.params.id, req.user.family_id);

  const transaction_date = new Date().toISOString();
  db.prepare(
    `INSERT INTO allowance_transactions (family_id, allowance_id, type, amount, description, transaction_date)
     VALUES (?, ?, ?, ?, ?, ?)`
  ).run(
    req.user.family_id,
    req.params.id,
    'debit',
    amount,
    description || 'Expense',
    transaction_date
  );

  const updated = db.prepare(
    'SELECT a.*, u.name as child_name FROM allowance a ' +
    'LEFT JOIN users u ON a.child_id = u.id ' +
    'WHERE a.id = ? AND a.family_id = ?'
  ).get(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'allowance.debited',
    entityType: 'allowance',
    entityId: updated.id,
    metadata: { amount, description },
  });
  notificationService.createAndSendNotification({
    familyId: req.user.family_id,
    recipientUserIds: [updated.child_id],
    createdBy: req.user.id,
    title: 'Allowance spent',
    body: description || `${amount}`,
    category: 'allowance',
    sourceModule: 'allowance',
    sourceId: updated.id,
  }).catch((error) => console.error('Allowance debit notification failed:', error.message));

  res.status(201).json({
    message: 'Allowance debited successfully.',
    allowance: updated,
  });
});

// ── DELETE /allowance/:id ──────────────────────────────────────
// Delete allowance record (Admin, Parent).
router.delete('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM allowance WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Allowance record not found.' });
  }

  db.prepare('DELETE FROM allowance WHERE id = ? AND family_id = ?').run(req.params.id, req.user.family_id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'allowance.deleted',
    entityType: 'allowance',
    entityId: req.params.id,
    metadata: { child_id: existing.child_id },
  });

  res.json({ message: 'Allowance record deleted successfully.' });
});

module.exports = router;
