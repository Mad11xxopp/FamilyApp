// routes/pickup-routes.js
// Child pickup/dropoff logistics, scoped by family.

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

function canModify(route, user) {
  if (['Admin', 'Parent'].includes(user.role)) return true;
  return user.role === 'Caregiver' && route.created_by === user.id;
}

router.get('/', (req, res) => {
  const rows = db.prepare(`
    SELECT * FROM pickup_routes
    WHERE family_id = ?
    ORDER BY is_active DESC, pickup_time ASC, title ASC
  `).all(req.user.family_id);

  res.json(rows);
});

router.get('/:id', (req, res) => {
  const route = db.prepare(`
    SELECT * FROM pickup_routes
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!route) return res.status(404).json({ error: 'Pickup route not found.' });
  res.json(route);
});

router.post('/', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const {
    child_id,
    child_name,
    title,
    origin,
    destination,
    pickup_time,
    dropoff_time,
    driver_name,
    driver_phone,
    days,
    notes,
    is_active,
  } = req.body;

  if (!title || !origin || !destination) {
    return res.status(400).json({ error: 'title, origin, and destination are required.' });
  }

  const daysValue = Array.isArray(days) ? days.join(',') : days || null;
  const result = db.prepare(`
    INSERT INTO pickup_routes (
      family_id, created_by, child_id, child_name, title, origin, destination,
      pickup_time, dropoff_time, driver_name, driver_phone, days, notes, is_active
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    req.user.family_id,
    req.user.id,
    child_id || null,
    child_name || null,
    title,
    origin,
    destination,
    pickup_time || null,
    dropoff_time || null,
    driver_name || null,
    driver_phone || null,
    daysValue,
    notes || null,
    is_active === undefined ? 1 : Number(Boolean(is_active))
  );

  const created = db.prepare('SELECT * FROM pickup_routes WHERE id = ? AND family_id = ?')
    .get(result.lastInsertRowid, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'pickup_route.created',
    entityType: 'pickup_route',
    entityId: created.id,
    metadata: { title, child_id, child_name },
  });

  res.status(201).json(created);
});

router.put('/:id', authorize('Admin', 'Parent', 'Caregiver'), (req, res) => {
  const existing = db.prepare(`
    SELECT * FROM pickup_routes
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!existing) return res.status(404).json({ error: 'Pickup route not found.' });
  if (!canModify(existing, req.user)) return res.status(403).json({ error: 'Access denied.' });

  const {
    child_id,
    child_name,
    title,
    origin,
    destination,
    pickup_time,
    dropoff_time,
    driver_name,
    driver_phone,
    days,
    notes,
    is_active,
  } = req.body;

  const daysValue = Array.isArray(days) ? days.join(',') : days;

  db.prepare(`
    UPDATE pickup_routes
    SET child_id = ?, child_name = ?, title = ?, origin = ?, destination = ?,
        pickup_time = ?, dropoff_time = ?, driver_name = ?, driver_phone = ?,
        days = ?, notes = ?, is_active = ?, updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(
    child_id !== undefined ? child_id : existing.child_id,
    child_name !== undefined ? child_name : existing.child_name,
    title ?? existing.title,
    origin ?? existing.origin,
    destination ?? existing.destination,
    pickup_time !== undefined ? pickup_time : existing.pickup_time,
    dropoff_time !== undefined ? dropoff_time : existing.dropoff_time,
    driver_name !== undefined ? driver_name : existing.driver_name,
    driver_phone !== undefined ? driver_phone : existing.driver_phone,
    daysValue !== undefined ? daysValue : existing.days,
    notes !== undefined ? notes : existing.notes,
    is_active !== undefined ? Number(Boolean(is_active)) : existing.is_active,
    req.params.id,
    req.user.family_id
  );

  const updated = db.prepare('SELECT * FROM pickup_routes WHERE id = ? AND family_id = ?')
    .get(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'pickup_route.updated',
    entityType: 'pickup_route',
    entityId: updated.id,
    metadata: { title: updated.title, child_id: updated.child_id },
  });

  res.json(updated);
});

router.delete('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = db.prepare(`
    SELECT * FROM pickup_routes
    WHERE id = ? AND family_id = ?
  `).get(req.params.id, req.user.family_id);

  if (!existing) return res.status(404).json({ error: 'Pickup route not found.' });

  db.prepare('DELETE FROM pickup_routes WHERE id = ? AND family_id = ?')
    .run(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'pickup_route.deleted',
    entityType: 'pickup_route',
    entityId: req.params.id,
    metadata: { title: existing.title },
  });

  res.json({ message: 'Pickup route deleted.' });
});

module.exports = router;
