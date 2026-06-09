// routes/emergency-contacts.js
// Offline emergency card contacts and authorized pickup people.

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

router.get('/', (req, res) => {
  const rows = db.prepare(`
    SELECT * FROM emergency_contacts
    WHERE family_id = ?
    ORDER BY priority ASC, name ASC
  `).all(req.user.family_id);

  res.json(rows);
});

router.get('/:id', (req, res) => {
  const contact = db.prepare(`
    SELECT * FROM emergency_contacts
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!contact) return res.status(404).json({ error: 'Emergency contact not found.' });
  res.json(contact);
});

router.post('/', authorize('Admin', 'Parent'), (req, res) => {
  const {
    child_id,
    child_name,
    name,
    relationship,
    phone,
    email,
    notes,
    priority,
    can_pickup,
  } = req.body;

  if (!name || !phone) {
    return res.status(400).json({ error: 'name and phone are required.' });
  }

  const result = db.prepare(`
    INSERT INTO emergency_contacts (
      family_id, created_by, child_id, child_name, name, relationship,
      phone, email, notes, priority, can_pickup
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    req.user.family_id,
    req.user.id,
    child_id || null,
    child_name || null,
    name,
    relationship || null,
    phone,
    email || null,
    notes || null,
    priority || 0,
    Number(Boolean(can_pickup))
  );

  const created = db.prepare('SELECT * FROM emergency_contacts WHERE id = ? AND family_id = ?')
    .get(result.lastInsertRowid, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'emergency_contact.created',
    entityType: 'emergency_contact',
    entityId: created.id,
    metadata: { name, child_id, can_pickup: Boolean(can_pickup) },
  });

  res.status(201).json(created);
});

router.put('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare(`
    SELECT * FROM emergency_contacts
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!existing) return res.status(404).json({ error: 'Emergency contact not found.' });

  const {
    child_id,
    child_name,
    name,
    relationship,
    phone,
    email,
    notes,
    priority,
    can_pickup,
  } = req.body;

  db.prepare(`
    UPDATE emergency_contacts
    SET child_id = ?, child_name = ?, name = ?, relationship = ?, phone = ?,
        email = ?, notes = ?, priority = ?, can_pickup = ?, updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(
    child_id !== undefined ? child_id : existing.child_id,
    child_name !== undefined ? child_name : existing.child_name,
    name ?? existing.name,
    relationship !== undefined ? relationship : existing.relationship,
    phone ?? existing.phone,
    email !== undefined ? email : existing.email,
    notes !== undefined ? notes : existing.notes,
    priority !== undefined ? priority : existing.priority,
    can_pickup !== undefined ? Number(Boolean(can_pickup)) : existing.can_pickup,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare('SELECT * FROM emergency_contacts WHERE id = ? AND family_id = ?')
    .get(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'emergency_contact.updated',
    entityType: 'emergency_contact',
    entityId: updated.id,
    metadata: { name: updated.name, can_pickup: Boolean(updated.can_pickup) },
  });

  res.json(updated);
});

router.delete('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare(`
    SELECT * FROM emergency_contacts
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!existing) return res.status(404).json({ error: 'Emergency contact not found.' });

  db.prepare('DELETE FROM emergency_contacts WHERE id = ? AND family_id = ?')
    .run(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'emergency_contact.deleted',
    entityType: 'emergency_contact',
    entityId: req.params.id,
    metadata: { name: existing.name },
  });

  res.json({ message: 'Emergency contact deleted.' });
});

module.exports = router;
