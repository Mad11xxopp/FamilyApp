// routes/sync.js
// Family-scoped offline sync gateway.

const crypto = require('crypto');
const express = require('express');
const db = require('../database/db');
const { authenticate, requireFamilyScope } = require('../middleware/auth');
const auditService = require('../services/audit-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

const ALLOWED_MODULES = new Set([
  'schedule',
  'budget',
  'health',
  'chores',
  'allowance',
  'allowance_limits',
  'pickup_routes',
  'emergency_contacts',
  'audit_log',
  'health_backup',
  'documents',
  'notifications',
  'activities',
]);

const ALLOWED_OPERATIONS = new Set(['create', 'update', 'delete', 'upsert']);

function normalizePayload(payload) {
  if (payload == null) return null;
  return typeof payload === 'string' ? payload : JSON.stringify(payload);
}

function normalizeChange(change, user, fallbackDeviceId) {
  const module = String(change.module || '').trim();
  const operation = String(change.operation || 'upsert').trim();

  if (!ALLOWED_MODULES.has(module)) {
    throw new Error(`Unsupported sync module: ${module}`);
  }
  if (!ALLOWED_OPERATIONS.has(operation)) {
    throw new Error(`Unsupported sync operation: ${operation}`);
  }

  const localId = change.local_id ?? change.localId ?? null;
  const remoteId = change.remote_id
    || change.remoteId
    || `${user.id}:${module}:${localId || crypto.randomUUID()}`;

  return {
    module,
    operation,
    localId: localId != null ? String(localId) : null,
    remoteId: String(remoteId),
    payload: normalizePayload(change.payload),
    deviceId: change.device_id || change.deviceId || fallbackDeviceId || null,
    updatedAt: change.updated_at || change.updatedAt || new Date().toISOString(),
    deletedAt: operation === 'delete'
      ? (change.deleted_at || change.deletedAt || new Date().toISOString())
      : null,
  };
}

router.post('/push', (req, res) => {
  const rawChanges = Array.isArray(req.body.changes)
    ? req.body.changes
    : Array.isArray(req.body.items)
      ? req.body.items
      : req.body.change
        ? [req.body.change]
        : [];

  if (rawChanges.length === 0) {
    return res.status(400).json({ error: 'changes array is required.' });
  }

  const accepted = [];
  const failed = [];
  const upsert = db.prepare(`
    INSERT INTO sync_items (
      family_id, module, local_id, remote_id, operation, payload,
      actor_id, device_id, updated_at, deleted_at
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(family_id, module, remote_id) DO UPDATE SET
      local_id = excluded.local_id,
      operation = excluded.operation,
      payload = excluded.payload,
      actor_id = excluded.actor_id,
      device_id = excluded.device_id,
      updated_at = excluded.updated_at,
      deleted_at = excluded.deleted_at
  `);

  const transaction = db.transaction((changes) => {
    for (const [index, raw] of changes.entries()) {
      try {
        const change = normalizeChange(raw, req.user, req.body.device_id || req.body.deviceId);
        upsert.run(
          req.user.family_id,
          change.module,
          change.localId,
          change.remoteId,
          change.operation,
          change.payload,
          req.user.id,
          change.deviceId,
          change.updatedAt,
          change.deletedAt
        );

        accepted.push({
          index,
          module: change.module,
          operation: change.operation,
          local_id: change.localId,
          remote_id: change.remoteId,
          updated_at: change.updatedAt,
        });
      } catch (error) {
        failed.push({ index, error: error.message });
      }
    }
  });

  transaction(rawChanges);

  auditService.logAction({
    familyId: req.user.family_id,
    actor: req.user,
    action: 'sync.pushed',
    entityType: 'sync',
    metadata: { accepted: accepted.length, failed: failed.length },
  });

  res.status(failed.length ? 207 : 200).json({
    accepted,
    failed,
    server_time: new Date().toISOString(),
  });
});

router.get('/pull', (req, res) => {
  const since = req.query.since ? String(req.query.since) : null;
  const limit = Math.min(Number(req.query.limit) || 500, 1000);
  const params = [req.user.family_id];
  let where = 'family_id = ?';

  if (since) {
    where += ' AND updated_at > ?';
    params.push(since);
  }

  params.push(limit);

  const changes = db.prepare(`
    SELECT module, local_id, remote_id, operation, payload, actor_id,
           device_id, created_at, updated_at, deleted_at
    FROM sync_items
    WHERE ${where}
    ORDER BY updated_at ASC, id ASC
    LIMIT ?
  `).all(...params);

  res.json({
    changes,
    server_time: new Date().toISOString(),
    next_since: changes.length ? changes[changes.length - 1].updated_at : since,
  });
});

router.get('/status', (req, res) => {
  const modules = db.prepare(`
    SELECT module, COUNT(*) as count, MAX(updated_at) as last_change_at
    FROM sync_items
    WHERE family_id = ?
    GROUP BY module
    ORDER BY module ASC
  `).all(req.user.family_id);

  const overall = db.prepare(`
    SELECT COUNT(*) as count, MAX(updated_at) as last_change_at
    FROM sync_items
    WHERE family_id = ?
  `).get(req.user.family_id);

  res.json({
    family_id: req.user.family_id,
    server_time: new Date().toISOString(),
    item_count: overall.count || 0,
    last_change_at: overall.last_change_at || null,
    modules,
  });
});

module.exports = router;
