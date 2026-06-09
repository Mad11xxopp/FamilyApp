// services/audit-service.js
// Append-only audit log helper. Failures are logged but never break the user action.

const db = require('../database/db');

function logAction({ familyId, actor, action, entityType, entityId = null, metadata = null }) {
  if (!familyId || !action || !entityType) return;

  try {
    db.prepare(`
      INSERT INTO audit_log (family_id, actor_id, actor_role, action, entity_type, entity_id, metadata)
      VALUES (?, ?, ?, ?, ?, ?, ?)
    `).run(
      familyId,
      actor?.id || null,
      actor?.role || null,
      action,
      entityType,
      entityId != null ? String(entityId) : null,
      metadata ? JSON.stringify(metadata) : null
    );
  } catch (error) {
    console.error('Audit log write failed:', error.message);
  }
}

module.exports = { logAction };
