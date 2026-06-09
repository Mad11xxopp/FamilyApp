// routes/schedule.js
// Schedule / Calendar CRUD endpoints with role-based access control
//
// Roles:
//   Admin, Parent   → full CRUD on all family events
//   Caregiver       → can view all events; can create/edit events assigned to them
//   Child           → can only view events where they are a participant

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');
const notificationService = require('../services/notificationService');

const router = express.Router();

// All schedule routes require authentication and a family boundary.
router.use(authenticate, requireFamilyScope);

// ── Helpers ────────────────────────────────────────────────────

/** Parse the comma-separated participants string into a trimmed array. */
function parseParticipants(raw) {
  if (!raw) return [];
  return raw.split(',').map(p => p.trim()).filter(Boolean);
}

/** Check whether a user name appears in the participants list. */
function isParticipant(participantsStr, userName) {
  return parseParticipants(participantsStr)
    .some(p => p.toLowerCase() === (userName || '').toLowerCase());
}

/**
 * Return true if the requesting user is allowed to view this event.
 * - Admin / Parent → always allowed
 * - Caregiver      → always allowed (they manage the family too)
 * - Child          → only if listed as a participant
 */
function canView(event, user) {
  if (['Admin', 'Parent', 'Caregiver'].includes(user.role)) return true;
  return isParticipant(event.participants, user.name);
}

/**
 * Return true if the requesting user may modify (edit/delete) this event.
 * - Admin / Parent → always
 * - Caregiver      → only their own events
 * - Child          → never
 */
function canModify(event, user) {
  if (['Admin', 'Parent'].includes(user.role)) return true;
  if (user.role === 'Caregiver') return event.user_id === user.id;
  return false;
}

function eventDateTimeIso(date, time) {
  const rawDate = String(date || '');
  const rawTime = String(time || '09:00');
  const dateOnly = rawDate.includes('T') ? rawDate.split('T')[0] : rawDate;
  const match = rawTime.match(/(\d{1,2}):(\d{2})/);
  const normalizedTime = match ? `${match[1].padStart(2, '0')}:${match[2]}` : '09:00';
  return new Date(`${dateOnly}T${normalizedTime}:00`).toISOString();
}

function categoryToReminderType(category) {
  if (category === 'medical') return 'medication';
  if (category === 'shopping') return 'shopping';
  return 'event';
}

// ── GET /schedule ──────────────────────────────────────────────
// Return events visible to the current user.
router.get('/', (req, res) => {
  // Admin / Parent / Caregiver see all family events
  // Child sees only events they participate in
  let events;
  const familyId = req.user.family_id;

  if (['Admin', 'Parent', 'Caregiver'].includes(req.user.role)) {
    events = db.prepare(
      'SELECT * FROM schedule WHERE family_id = ? ORDER BY date ASC, time ASC'
    ).all(familyId);
  } else {
    // For Child role: fetch all, then filter by participant name.
    // (SQLite LIKE is used so we don't need a join table for this student project.)
    const all = db.prepare(
      'SELECT * FROM schedule WHERE family_id = ? ORDER BY date ASC, time ASC'
    ).all(familyId);
    events = all.filter(e => canView(e, req.user));
  }

  res.json(events);
});

// ── GET /schedule/:id ──────────────────────────────────────────
router.get('/:id', (req, res) => {
  const event = db.prepare(
    'SELECT * FROM schedule WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!event) {
    return res.status(404).json({ error: 'Schedule event not found.' });
  }
  if (!canView(event, req.user)) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }
  res.json(event);
});

// ── POST /schedule ─────────────────────────────────────────────
// Create a new schedule event (Admin, Parent, Caregiver only).
router.post('/', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const { title, description, date, time, category, child_name, participants } = req.body;

  if (!title || !date) {
    return res.status(400).json({ error: 'Title and date are required.' });
  }

  // participants can be sent as an array or a comma-separated string
  const participantsStr = Array.isArray(participants)
    ? participants.join(', ')
    : (participants || null);

  const result = db.prepare(
    `INSERT INTO schedule (family_id, user_id, title, description, date, time, category, child_name, participants)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`
  ).run(
    req.user.family_id,
    req.user.id,
    title,
    description || null,
    date,
    time || null,
    category || null,
    child_name || null,
    participantsStr
  );

  const created = db.prepare('SELECT * FROM schedule WHERE id = ?').get(result.lastInsertRowid);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'schedule.created',
    entityType: 'schedule',
    entityId: created.id,
    metadata: { title: created.title, date: created.date },
  });
  notificationService.createReminder({
    familyId: req.user.family_id,
    createdBy: req.user.id,
    title: `Upcoming: ${created.title}`,
    message: created.description || created.child_name || null,
    reminderType: categoryToReminderType(created.category),
    scheduledAt: eventDateTimeIso(created.date, created.time),
    leadMinutes: 30,
    sourceModule: 'schedule',
    sourceId: created.id,
  });
  res.status(201).json(created);
});

// ── PUT /schedule/:id ──────────────────────────────────────────
// Update an existing schedule event.
router.put('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM schedule WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Schedule event not found.' });
  }
  if (!canModify(existing, req.user)) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }

  const { title, description, date, time, category, child_name, participants } = req.body;

  // Normalise participants
  let participantsStr;
  if (participants !== undefined) {
    participantsStr = Array.isArray(participants)
      ? participants.join(', ')
      : participants;
  } else {
    participantsStr = existing.participants;
  }

  db.prepare(
    `UPDATE schedule
     SET title = ?, description = ?, date = ?, time = ?, category = ?,
         child_name = ?, participants = ?, updated_at = datetime('now')
     WHERE id = ? AND family_id = ?`
  ).run(
    title ?? existing.title,
    description ?? existing.description,
    date ?? existing.date,
    time ?? existing.time,
    category ?? existing.category,
    child_name ?? existing.child_name,
    participantsStr,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare('SELECT * FROM schedule WHERE id = ?').get(req.params.id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'schedule.updated',
    entityType: 'schedule',
    entityId: updated.id,
    metadata: { title: updated.title, date: updated.date },
  });
  notificationService.createReminder({
    familyId: req.user.family_id,
    createdBy: req.user.id,
    title: `Upcoming: ${updated.title}`,
    message: updated.description || updated.child_name || null,
    reminderType: categoryToReminderType(updated.category),
    scheduledAt: eventDateTimeIso(updated.date, updated.time),
    leadMinutes: 30,
    sourceModule: 'schedule',
    sourceId: updated.id,
  });
  res.json(updated);
});

// ── DELETE /schedule/:id ───────────────────────────────────────
// Delete a schedule event (Admin, Parent, or owning Caregiver).
router.delete('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM schedule WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Schedule event not found.' });
  }
  if (!canModify(existing, req.user)) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }

  db.prepare('DELETE FROM schedule WHERE id = ? AND family_id = ?').run(req.params.id, req.user.family_id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'schedule.deleted',
    entityType: 'schedule',
    entityId: req.params.id,
    metadata: { title: existing.title },
  });
  res.json({ message: 'Schedule event deleted.' });
});

module.exports = router;
