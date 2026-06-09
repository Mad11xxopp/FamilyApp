// routes/chores.js
// Chores / Task allocation endpoints with role-based access control
//
// Roles:
//   Admin, Parent   → full CRUD on all chores, assign to children
//   Child           → view all chores + view only their assigned ones
//   Caregiver       → view & mark chores as complete

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');
const notificationService = require('../services/notificationService');
const financeService = require('../services/finance-service');

const router = express.Router();

// All chore routes require authentication and a family boundary.
router.use(authenticate, requireFamilyScope);

// ── Helpers ────────────────────────────────────────────────────

/**
 * Can user modify (edit/delete/mark complete) this chore?
 * Admin / Parent → always. Child / Caregiver → only their assigned chores.
 */
function canModify(chore, user) {
  if (['Admin', 'Parent'].includes(user.role)) return true;
  if (['Child', 'Caregiver'].includes(user.role)) return chore.assigned_to_id === user.id;
  return false;
}

function choreRepeatRule(frequency) {
  return ['daily', 'weekly', 'monthly'].includes(frequency) ? frequency : 'none';
}

// ── GET /chores ────────────────────────────────────────────────
// Return chores visible to the current user.
router.get('/', (req, res) => {
  let chores;
  const familyId = req.user.family_id;

  if (['Admin', 'Parent'].includes(req.user.role)) {
    // Parents see all chores
    chores = db.prepare(
      'SELECT * FROM chores WHERE family_id = ? ORDER BY due_date ASC, created_at DESC'
    ).all(familyId);
  } else {
    // Child / Caregiver see only their assigned chores
    chores = db.prepare(
      'SELECT * FROM chores WHERE family_id = ? AND assigned_to_id = ? ORDER BY due_date ASC, created_at DESC'
    ).all(familyId, req.user.id);
  }

  res.json(chores);
});

// Parent approval for a completed chore reward. This debits the family wallet
// and credits the child's allowance exactly once.
router.post('/reward', authorize('Admin', 'Parent'), async (req, res) => {
  try {
    const choreId = Number(req.body.chore_id || req.body.choreId);
    if (!choreId) {
      return res.status(400).json({ error: 'chore_id is required.' });
    }

    const result = await financeService.approveChoreReward({
      familyId: req.user.family_id,
      actor: req.user,
      choreId,
      idempotencyKey:
        req.headers['idempotency-key'] ||
        req.body.idempotencyKey ||
        req.body.idempotency_key,
    });

    res.status(result.duplicate ? 200 : 201).json(result);
  } catch (error) {
    res.status(error.statusCode || 500).json({
      error: error.message,
      ...(error.details || {}),
    });
  }
});

// ── GET /chores/:id ────────────────────────────────────────────
router.get('/:id', (req, res) => {
  const chore = db.prepare(
    'SELECT * FROM chores WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!chore) {
    return res.status(404).json({ error: 'Chore not found.' });
  }

  // Access control: parents see all, others see only their own
  if (!['Admin', 'Parent'].includes(req.user.role) && chore.assigned_to_id !== req.user.id) {
    return res.status(403).json({ error: 'Access denied.' });
  }

  res.json(chore);
});

// ── POST /chores ───────────────────────────────────────────────
// Create a new chore (Parents, Admins only).
router.post('/', authorize('Admin', 'Parent'), (req, res) => {
  const { title, description, assigned_to_id, frequency, due_date, reward_amount } = req.body;

  if (!title) {
    return res.status(400).json({ error: 'Title is required.' });
  }

  const validFrequency = ['once', 'daily', 'weekly', 'monthly'].includes(frequency)
    ? frequency
    : 'once';

  const result = db.prepare(
    `INSERT INTO chores 
     (family_id, parent_id, assigned_to_id, title, description, frequency, due_date, reward_amount)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?)`
  ).run(
    req.user.family_id,
    req.user.id,
    assigned_to_id || null,
    title,
    description || null,
    validFrequency,
    due_date || null,
    reward_amount || 0
  );

  const created = db.prepare('SELECT * FROM chores WHERE id = ?').get(result.lastInsertRowid);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'chore.created',
    entityType: 'chore',
    entityId: created.id,
    metadata: { title: created.title, assigned_to_id: created.assigned_to_id },
  });
  if (created.due_date) {
    notificationService.createReminder({
      familyId: req.user.family_id,
      createdBy: req.user.id,
      title: `Chore due: ${created.title}`,
      message: created.description,
      reminderType: 'chore',
      scheduledAt: new Date(created.due_date).toISOString(),
      leadMinutes: 30,
      repeatRule: choreRepeatRule(created.frequency),
      assignedToId: created.assigned_to_id,
      sourceModule: 'chores',
      sourceId: created.id,
    });
  }
  if (created.assigned_to_id) {
    notificationService.createAndSendNotification({
      familyId: req.user.family_id,
      recipientUserIds: [created.assigned_to_id],
      createdBy: req.user.id,
      title: 'New chore assigned',
      body: created.title,
      category: 'chore',
      sourceModule: 'chores',
      sourceId: created.id,
    }).catch((error) => console.error('Chore notification failed:', error.message));
  }
  res.status(201).json(created);
});

// ── PUT /chores/:id ────────────────────────────────────────────
// Update an existing chore.
router.put('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM chores WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Chore not found.' });
  }

  // Only parent who created it or admins can modify
  if (req.user.role !== 'Admin' && existing.parent_id !== req.user.id) {
    return res.status(403).json({ error: 'Access denied.' });
  }

  const { title, description, assigned_to_id, frequency, due_date, reward_amount, is_completed } = req.body;

  const validFrequency = frequency && ['once', 'daily', 'weekly', 'monthly'].includes(frequency)
    ? frequency
    : existing.frequency;

  db.prepare(
    `UPDATE chores
     SET title = ?, description = ?, assigned_to_id = ?, frequency = ?,
         due_date = ?, reward_amount = ?, is_completed = ?,
         updated_at = datetime('now')
     WHERE id = ? AND family_id = ?`
  ).run(
    title ?? existing.title,
    description ?? existing.description,
    assigned_to_id !== undefined ? assigned_to_id : existing.assigned_to_id,
    validFrequency,
    due_date ?? existing.due_date,
    reward_amount !== undefined ? reward_amount : existing.reward_amount,
    is_completed !== undefined ? is_completed : existing.is_completed,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare('SELECT * FROM chores WHERE id = ?').get(req.params.id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'chore.updated',
    entityType: 'chore',
    entityId: updated.id,
    metadata: { title: updated.title, is_completed: updated.is_completed },
  });
  res.json(updated);
});

// ── PATCH /chores/:id/complete ─────────────────────────────────
// Mark a chore as complete. Rewards require explicit parent approval via
// POST /chores/reward so allowance payouts remain parent-controlled.
router.patch('/:id/complete', (req, res) => {
  const chore = db.prepare(
    'SELECT * FROM chores WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!chore) {
    return res.status(404).json({ error: 'Chore not found.' });
  }

  if (!canModify(chore, req.user)) {
    return res.status(403).json({ error: 'Access denied.' });
  }

  const completed_at = new Date().toISOString();

  db.prepare(
    `UPDATE chores
     SET is_completed = 1, completed_at = ?, updated_at = datetime('now')
     WHERE id = ? AND family_id = ?`
  ).run(completed_at, req.params.id, req.user.family_id);

  const updated = db.prepare('SELECT * FROM chores WHERE id = ?').get(req.params.id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'chore.completed',
    entityType: 'chore',
    entityId: updated.id,
    metadata: { title: updated.title, reward_amount: updated.reward_amount },
  });
  if (updated.assigned_to_id) {
    notificationService.createAndSendNotification({
      familyId: req.user.family_id,
      recipientUserIds: [updated.assigned_to_id],
      createdBy: req.user.id,
      title: 'Chore completed',
      body: updated.title,
      category: 'chore',
      sourceModule: 'chores',
      sourceId: updated.id,
    }).catch((error) => console.error('Chore completion notification failed:', error.message));
  }
  res.json(updated);
});

// ── DELETE /chores/:id ─────────────────────────────────────────
// Delete a chore (Admin or parent who created it).
router.delete('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM chores WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Chore not found.' });
  }

  if (req.user.role !== 'Admin' && existing.parent_id !== req.user.id) {
    return res.status(403).json({ error: 'Access denied.' });
  }

  db.prepare('DELETE FROM chores WHERE id = ? AND family_id = ?').run(req.params.id, req.user.family_id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'chore.deleted',
    entityType: 'chore',
    entityId: req.params.id,
    metadata: { title: existing.title },
  });

  res.json({ message: 'Chore deleted successfully.' });
});

module.exports = router;
