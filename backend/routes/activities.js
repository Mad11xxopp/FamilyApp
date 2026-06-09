// routes/activities.js
// Family-scoped activity feed with status tabs and default category images.

const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

const VALID_STATUSES = new Set(['upcoming', 'in_progress', 'completed']);
const VALID_VISIBILITIES = new Set(['family', 'public', 'private']);

const DEFAULT_IMAGES = {
  family: 'https://images.unsplash.com/photo-1500530855697-b586d89ba3ee?auto=format&fit=crop&w=900&q=80',
  outdoor: 'https://images.unsplash.com/photo-1500534314209-a25ddb2bd429?auto=format&fit=crop&w=900&q=80',
  sport: 'https://images.unsplash.com/photo-1519861531473-9200262188bf?auto=format&fit=crop&w=900&q=80',
  school: 'https://images.unsplash.com/photo-1509062522246-3755977927d7?auto=format&fit=crop&w=900&q=80',
  medical: 'https://images.unsplash.com/photo-1584515933487-779824d29309?auto=format&fit=crop&w=900&q=80',
  indoor: 'https://images.unsplash.com/photo-1546519638-68e109498ffc?auto=format&fit=crop&w=900&q=80',
  trip: 'https://images.unsplash.com/photo-1500534314209-a25ddb2bd429?auto=format&fit=crop&w=900&q=80',
  shopping: 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=900&q=80',
};

function normalizeStatus(status) {
  const value = String(status || 'upcoming').trim().toLowerCase();
  if (value === 'inprogress' || value === 'in-progress') return 'in_progress';
  return VALID_STATUSES.has(value) ? value : 'upcoming';
}

function normalizeCategory(category) {
  return String(category || 'family').trim().toLowerCase() || 'family';
}

function defaultImageFor(category) {
  return DEFAULT_IMAGES[normalizeCategory(category)] || DEFAULT_IMAGES.family;
}

function normalizeVisibility(visibility) {
  const value = String(visibility || 'family').trim().toLowerCase();
  return VALID_VISIBILITIES.has(value) ? value : 'family';
}

function canModify(activity, user) {
  if (['Admin', 'Parent'].includes(user.role)) return true;
  return activity.created_by === user.id;
}

function visibleActivityClause(user) {
  return {
    clause: `(
      lower(coalesce(a.visibility, 'family')) = 'public'
      OR (
        a.family_id = ?
        AND lower(coalesce(a.visibility, 'family')) = 'family'
      )
      OR (
        a.family_id = ?
        AND lower(coalesce(a.visibility, 'family')) = 'private'
        AND a.created_by = ?
      )
    )`,
    params: [user.family_id, user.family_id, user.id],
  };
}

function toActivity(row, user) {
  return {
    id: row.id,
    title: row.title,
    description: row.description,
    category: row.category,
    status: row.status,
    imageUrl: row.image_url || defaultImageFor(row.category),
    date: row.date,
    createdBy: row.created_by,
    familyId: row.family_id,
    visibility: row.visibility,
    createdByName: row.created_by_name || 'Family member',
    creatorAvatarUrl: row.creator_avatar_url || null,
    canManage: user ? row.family_id === user.family_id && canModify(row, user) : false,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function selectActivityById(id, user) {
  const visibility = visibleActivityClause(user);
  return db.prepare(`
    SELECT a.*, u.name AS created_by_name, NULL AS creator_avatar_url
    FROM activities a
    LEFT JOIN users u ON u.id = a.created_by
    WHERE a.id = ? AND ${visibility.clause}
  `).get(id, ...visibility.params);
}

function selectOwnedActivityById(id, user) {
  return db.prepare(`
    SELECT a.*, u.name AS created_by_name, NULL AS creator_avatar_url
    FROM activities a
    LEFT JOIN users u ON u.id = a.created_by
    WHERE a.id = ? AND a.family_id = ?
  `).get(id, user.family_id);
}

router.get('/', (req, res) => {
  const visibility = visibleActivityClause(req.user);
  const where = [visibility.clause];
  const params = [...visibility.params];

  if (req.query.status) {
    const status = normalizeStatus(req.query.status);
    where.push('a.status = ?');
    params.push(status);
  }

  if (req.query.q) {
    const q = `%${String(req.query.q).trim().toLowerCase()}%`;
    where.push('(lower(a.title) LIKE ? OR lower(a.category) LIKE ?)');
    params.push(q, q);
  }

  const rows = db.prepare(`
    SELECT a.*, u.name AS created_by_name, NULL AS creator_avatar_url
    FROM activities a
    LEFT JOIN users u ON u.id = a.created_by
    WHERE ${where.join(' AND ')}
    ORDER BY datetime(a.date) ASC, a.updated_at DESC
  `).all(...params);

  res.json({ activities: rows.map((row) => toActivity(row, req.user)) });
});

router.get('/:id', (req, res) => {
  const activity = selectActivityById(req.params.id, req.user);
  if (!activity) return res.status(404).json({ error: 'Activity not found.' });
  res.json(toActivity(activity, req.user));
});

router.post('/', authorize('Admin', 'Parent'), (req, res) => {
  const {
    title,
    description,
    category,
    status,
    imageUrl,
    image_url,
    date,
    visibility,
  } = req.body;

  if (!title || !date) {
    return res.status(400).json({ error: 'title and date are required.' });
  }

  const normalizedCategory = normalizeCategory(category);
  const normalizedImage = imageUrl || image_url || null;

  const result = db.prepare(`
    INSERT INTO activities (
      family_id, created_by, title, description, category, status,
      image_url, date, visibility
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    req.user.family_id,
    req.user.id,
    title,
    description || null,
    normalizedCategory,
    normalizeStatus(status),
    normalizedImage,
    date,
    normalizeVisibility(visibility)
  );

  const created = selectOwnedActivityById(result.lastInsertRowid, req.user);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'activity.created',
    entityType: 'activity',
    entityId: created.id,
    metadata: { title: created.title, status: created.status, category: created.category },
  });

  res.status(201).json(toActivity(created, req.user));
});

router.patch('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = selectOwnedActivityById(req.params.id, req.user);
  if (!existing) return res.status(404).json({ error: 'Activity not found.' });
  if (!canModify(existing, req.user)) return res.status(403).json({ error: 'Access denied.' });

  const {
    title,
    description,
    category,
    status,
    imageUrl,
    image_url,
    date,
    visibility,
  } = req.body;

  db.prepare(`
    UPDATE activities
    SET title = ?, description = ?, category = ?, status = ?,
        image_url = ?, date = ?, visibility = ?, updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(
    title ?? existing.title,
    description !== undefined ? description : existing.description,
    category !== undefined ? normalizeCategory(category) : existing.category,
    status !== undefined ? normalizeStatus(status) : existing.status,
    imageUrl !== undefined || image_url !== undefined ? (imageUrl || image_url || null) : existing.image_url,
    date ?? existing.date,
    visibility !== undefined ? normalizeVisibility(visibility) : existing.visibility,
    req.params.id,
    req.user.family_id
  );

  const updated = selectOwnedActivityById(req.params.id, req.user);
  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'activity.updated',
    entityType: 'activity',
    entityId: updated.id,
    metadata: { title: updated.title, status: updated.status, category: updated.category },
  });

  res.json(toActivity(updated, req.user));
});

router.delete('/:id', authorize('Admin', 'Parent'), (req, res) => {
  const existing = selectOwnedActivityById(req.params.id, req.user);
  if (!existing) return res.status(404).json({ error: 'Activity not found.' });
  if (!canModify(existing, req.user)) return res.status(403).json({ error: 'Access denied.' });

  db.prepare('DELETE FROM activities WHERE id = ? AND family_id = ?')
    .run(req.params.id, req.user.family_id);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'activity.deleted',
    entityType: 'activity',
    entityId: req.params.id,
    metadata: { title: existing.title, status: existing.status },
  });

  res.json({ message: 'Activity deleted.' });
});

module.exports = router;
