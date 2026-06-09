// routes/health.js
// Health records CRUD endpoints with role-based access control
//
// Two styles of access:
//   GET  /health           → aggregated child health profiles
//                            (childId, allergies, medications, illnesses, vaccinations, doctorNotes)
//   GET  /health/records   → raw individual records list
//   POST /health           → create a record
//   PUT  /health/:id       → update a record
//   DELETE /health/:id     → delete a record
//
// Roles:
//   Admin, Parent   → full CRUD on all records
//   Caregiver       → full read; can create/edit/delete only their own records
//   Child           → read-only access to their own records (matched by child_name)

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');
const notificationService = require('../services/notificationService');

const router = express.Router();

// All health routes require authentication and a family boundary.
router.use(authenticate, requireFamilyScope);

// ── Helpers ────────────────────────────────────────────────────

const VALID_TYPES = [
  'medication', 'illness', 'appointment', 'note',
  'allergy', 'vaccination', 'doctorNote',
];

/**
 * Can the user modify (edit / delete) this record?
 * Admin / Parent → always. Caregiver → own records. Child → never.
 */
function canModify(record, user) {
  if (['Admin', 'Parent'].includes(user.role)) return true;
  if (user.role === 'Caregiver') return record.user_id === user.id;
  return false;
}

/**
 * Filter a list of records to only those the user may see.
 * Admin / Parent / Caregiver → all records.
 * Child → records where child_name matches the user's name.
 */
function filterVisible(records, user) {
  if (['Admin', 'Parent', 'Caregiver'].includes(user.role)) return records;
  return records.filter(
    r => (r.child_name || '').toLowerCase() === (user.name || '').toLowerCase()
  );
}

/**
 * Aggregate raw records into per-child health profiles.
 * Returns an array of { childId, allergies, medications, illnesses,
 *                        vaccinations, doctorNotes }
 */
function aggregateByChild(records) {
  const map = {};

  for (const r of records) {
    const key = r.child_name;
    if (!map[key]) {
      map[key] = {
        childId: key,
        allergies: [],
        medications: [],
        illnesses: [],
        vaccinations: [],
        doctorNotes: [],
      };
    }

    const entry = { id: r.id, title: r.title, description: r.description, date: r.date };

    switch (r.record_type) {
      case 'allergy':      map[key].allergies.push(entry);     break;
      case 'medication':   map[key].medications.push(entry);   break;
      case 'illness':      map[key].illnesses.push(entry);     break;
      case 'vaccination':  map[key].vaccinations.push(entry);  break;
      case 'doctorNote':
      case 'note':         map[key].doctorNotes.push(entry);   break;
      case 'appointment':  map[key].doctorNotes.push(entry);   break;
      default:             break;
    }
  }

  return Object.values(map);
}

function healthReminderTime(date) {
  const raw = String(date || '');
  if (!raw) return null;
  if (raw.includes('T')) return new Date(raw).toISOString();
  return new Date(`${raw}T09:00:00`).toISOString();
}

// ── GET /health/records ────────────────────────────────────────
// Raw individual records (for the Dart offline-sync layer).
// Must be defined BEFORE the /:id route to avoid being captured.
router.get('/records', (req, res) => {
  const all = db.prepare(
    'SELECT * FROM health WHERE family_id = ? ORDER BY date DESC'
  ).all(req.user.family_id);

  res.json(filterVisible(all, req.user));
});

// ── GET /health/records/:id ────────────────────────────────────
router.get('/records/:id', (req, res) => {
  const record = db.prepare(
    'SELECT * FROM health WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!record) {
    return res.status(404).json({ error: 'Health record not found.' });
  }

  const visible = filterVisible([record], req.user);
  if (visible.length === 0) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }

  res.json(record);
});

// ── GET /health ────────────────────────────────────────────────
// Aggregated child health profiles.
router.get('/', (req, res) => {
  const all = db.prepare(
    'SELECT * FROM health WHERE family_id = ? ORDER BY date DESC'
  ).all(req.user.family_id);

  const visible = filterVisible(all, req.user);
  res.json(aggregateByChild(visible));
});

// ── POST /health ───────────────────────────────────────────────
// Create a new health record (Admin, Parent, Caregiver only).
router.post('/', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const { child_name, childId, record_type, title, description, date } = req.body;

  // Accept child_name or childId
  const child = child_name || childId;

  if (!child || !record_type || !title) {
    return res.status(400).json({
      error: 'child_name (or childId), record_type, and title are required.',
    });
  }

  if (!VALID_TYPES.includes(record_type)) {
    return res.status(400).json({
      error: `record_type must be one of: ${VALID_TYPES.join(', ')}`,
    });
  }

  const result = db.prepare(
    `INSERT INTO health (family_id, user_id, child_name, record_type, title, description, date)
     VALUES (?, ?, ?, ?, ?, ?, ?)`
  ).run(req.user.family_id, req.user.id, child, record_type, title, description || null, date || null);

  const created = db.prepare('SELECT * FROM health WHERE id = ?').get(result.lastInsertRowid);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'health.created',
    entityType: 'health',
    entityId: created.id,
    metadata: { child_name: created.child_name, record_type: created.record_type },
  });
  if (created.date && ['medication', 'vaccination', 'appointment'].includes(created.record_type)) {
    notificationService.createReminder({
      familyId: req.user.family_id,
      createdBy: req.user.id,
      title: `Health reminder: ${created.title}`,
      message: created.description,
      reminderType: created.record_type === 'medication' ? 'medication' : 'event',
      scheduledAt: healthReminderTime(created.date),
      leadMinutes: 30,
      repeatRule: created.record_type === 'medication' ? 'daily' : 'none',
      sourceModule: 'health',
      sourceId: created.id,
    });
  }
  res.status(201).json(created);
});

// ── PUT /health/:id ────────────────────────────────────────────
// Update an existing health record.
router.put('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM health WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Health record not found.' });
  }
  if (!canModify(existing, req.user)) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }

  const { child_name, childId, record_type, title, description, date } = req.body;

  const child = child_name || childId;

  if (record_type && !VALID_TYPES.includes(record_type)) {
    return res.status(400).json({
      error: `record_type must be one of: ${VALID_TYPES.join(', ')}`,
    });
  }

  db.prepare(
    `UPDATE health
     SET child_name = ?, record_type = ?, title = ?, description = ?, date = ?,
         updated_at = datetime('now')
     WHERE id = ? AND family_id = ?`
  ).run(
    child ?? existing.child_name,
    record_type ?? existing.record_type,
    title ?? existing.title,
    description ?? existing.description,
    date ?? existing.date,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare('SELECT * FROM health WHERE id = ?').get(req.params.id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'health.updated',
    entityType: 'health',
    entityId: updated.id,
    metadata: { child_name: updated.child_name, record_type: updated.record_type },
  });
  res.json(updated);
});

// ── DELETE /health/:id ─────────────────────────────────────────
// Delete a health record (Admin, Parent, or owning Caregiver).
router.delete('/:id', (req, res) => {
  const existing = db.prepare(
    'SELECT * FROM health WHERE id = ? AND family_id = ?'
  ).get(req.params.id, req.user.family_id);

  if (!existing) {
    return res.status(404).json({ error: 'Health record not found.' });
  }
  if (!canModify(existing, req.user)) {
    return res.status(403).json({ error: 'Access denied. Insufficient permissions.' });
  }

  db.prepare('DELETE FROM health WHERE id = ? AND family_id = ?').run(req.params.id, req.user.family_id);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'health.deleted',
    entityType: 'health',
    entityId: req.params.id,
    metadata: { child_name: existing.child_name, record_type: existing.record_type },
  });
  res.json({ message: 'Health record deleted.' });
});

module.exports = router;
