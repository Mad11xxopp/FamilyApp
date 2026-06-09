// services/notificationService.js
// Family-scoped notification persistence, FCM dispatch, and due-reminder checks.

const db = require('../database/db');
const firebaseNotificationService = require('./firebaseNotificationService');

const VALID_CATEGORIES = new Set([
  'general',
  'event',
  'medication',
  'chore',
  'shopping',
  'document',
  'allowance',
  'medical',
]);

function normalizeCategory(category) {
  const normalized = String(category || 'general').toLowerCase();
  return VALID_CATEGORIES.has(normalized) ? normalized : 'general';
}

function parsePayload(payload) {
  if (!payload) return {};
  if (typeof payload === 'string') {
    try {
      return JSON.parse(payload);
    } catch {
      return {};
    }
  }
  return payload;
}

function familyUserIds(familyId) {
  return db.prepare(`
    SELECT user_id
    FROM family_members
    WHERE family_id = ?
  `).all(familyId).map((row) => row.user_id);
}

function validateFamilyUsers(familyId, userIds) {
  const unique = [...new Set((userIds || []).filter(Boolean).map(Number))];
  if (unique.length === 0) return [];

  const placeholders = unique.map(() => '?').join(',');
  const rows = db.prepare(`
    SELECT id FROM users
    WHERE family_id = ? AND id IN (${placeholders})
  `).all(familyId, ...unique);

  const allowed = new Set(rows.map((row) => row.id));
  return unique.filter((id) => allowed.has(id));
}

function activeTokensForUsers(familyId, userIds) {
  const recipients = validateFamilyUsers(familyId, userIds);
  if (recipients.length === 0) return [];

  const placeholders = recipients.map(() => '?').join(',');
  return db.prepare(`
    SELECT fcm_token
    FROM notification_tokens
    WHERE family_id = ?
      AND user_id IN (${placeholders})
      AND is_active = 1
  `).all(familyId, ...recipients).map((row) => row.fcm_token);
}

function registerToken({ familyId, userId, deviceId = 'default', fcmToken, platform }) {
  db.prepare(`
    INSERT INTO notification_tokens (
      family_id, user_id, device_id, fcm_token, platform, is_active, last_seen_at
    )
    VALUES (?, ?, ?, ?, ?, 1, datetime('now'))
    ON CONFLICT(user_id, device_id) DO UPDATE SET
      fcm_token = excluded.fcm_token,
      platform = excluded.platform,
      is_active = 1,
      last_seen_at = datetime('now'),
      updated_at = datetime('now')
  `).run(familyId, userId, deviceId, fcmToken, platform || null);
}

function storeNotification({
  familyId,
  recipientUserId,
  createdBy,
  title,
  body,
  category,
  sourceModule,
  sourceId,
  payload,
}) {
  const result = db.prepare(`
    INSERT INTO notifications (
      family_id, recipient_user_id, created_by, title, body, category,
      source_module, source_id, payload
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    familyId,
    recipientUserId,
    createdBy || null,
    title,
    body || null,
    normalizeCategory(category),
    sourceModule || null,
    sourceId === undefined || sourceId === null ? null : String(sourceId),
    payload ? JSON.stringify(payload) : null
  );

  return db.prepare('SELECT * FROM notifications WHERE id = ?')
    .get(result.lastInsertRowid);
}

async function createAndSendNotification({
  familyId,
  recipientUserIds,
  createdBy,
  title,
  body,
  category = 'general',
  sourceModule,
  sourceId,
  payload = {},
}) {
  const recipients = validateFamilyUsers(familyId, recipientUserIds);
  if (recipients.length === 0) {
    return { notifications: [], delivery: { successCount: 0, failureCount: 0 } };
  }

  const notifications = recipients.map((recipientUserId) =>
    storeNotification({
      familyId,
      recipientUserId,
      createdBy,
      title,
      body,
      category,
      sourceModule,
      sourceId,
      payload,
    })
  );

  const tokens = activeTokensForUsers(familyId, recipients);
  const delivery = await firebaseNotificationService.sendToTokens(tokens, {
    title,
    body,
    data: {
      notification_id: notifications[0]?.id,
      category: normalizeCategory(category),
      source_module: sourceModule,
      source_id: sourceId,
      ...payload,
    },
  });

  db.prepare(`
    UPDATE notifications
    SET sent_at = datetime('now')
    WHERE id IN (${notifications.map(() => '?').join(',')})
  `).run(...notifications.map((n) => n.id));

  return { notifications, delivery };
}

function listNotifications({ familyId, userId, limit = 50 }) {
  return db.prepare(`
    SELECT *
    FROM notifications
    WHERE family_id = ?
      AND recipient_user_id = ?
      AND deleted_at IS NULL
    ORDER BY created_at DESC
    LIMIT ?
  `).all(familyId, userId, Math.min(Number(limit) || 50, 100));
}

function unreadCount({ familyId, userId }) {
  const row = db.prepare(`
    SELECT COUNT(*) as count
    FROM notifications
    WHERE family_id = ?
      AND recipient_user_id = ?
      AND read_at IS NULL
      AND deleted_at IS NULL
  `).get(familyId, userId);
  return row.count || 0;
}

function markRead({ familyId, userId, notificationId }) {
  const result = db.prepare(`
    UPDATE notifications
    SET read_at = COALESCE(read_at, datetime('now'))
    WHERE id = ?
      AND family_id = ?
      AND recipient_user_id = ?
      AND deleted_at IS NULL
  `).run(notificationId, familyId, userId);
  return result.changes > 0;
}

function deleteNotification({ familyId, userId, notificationId }) {
  const result = db.prepare(`
    UPDATE notifications
    SET deleted_at = COALESCE(deleted_at, datetime('now'))
    WHERE id = ?
      AND family_id = ?
      AND recipient_user_id = ?
  `).run(notificationId, familyId, userId);
  return result.changes > 0;
}

function createReminder({
  familyId,
  createdBy,
  title,
  message,
  reminderType = 'general',
  scheduledAt,
  leadMinutes = 30,
  repeatRule = 'none',
  assignedToId,
  sourceModule,
  sourceId,
}) {
  if (!title || !scheduledAt) return null;
  const normalizedSourceId =
    sourceId === undefined || sourceId === null ? null : String(sourceId);

  if (sourceModule && normalizedSourceId) {
    const existing = db.prepare(`
      SELECT *
      FROM notification_reminders
      WHERE family_id = ? AND source_module = ? AND source_id = ?
      LIMIT 1
    `).get(familyId, sourceModule, normalizedSourceId);

    if (existing) {
      db.prepare(`
        UPDATE notification_reminders
        SET assigned_to_id = ?, title = ?, message = ?, reminder_type = ?,
            scheduled_at = ?, lead_minutes = ?, repeat_rule = ?,
            is_enabled = 1, updated_at = datetime('now')
        WHERE id = ? AND family_id = ?
      `).run(
        assignedToId || null,
        title,
        message || null,
        normalizeCategory(reminderType),
        scheduledAt,
        Number(leadMinutes) || 0,
        repeatRule || 'none',
        existing.id,
        familyId
      );
      return db.prepare('SELECT * FROM notification_reminders WHERE id = ?')
        .get(existing.id);
    }
  }

  const result = db.prepare(`
    INSERT INTO notification_reminders (
      family_id, created_by, assigned_to_id, source_module, source_id,
      title, message, reminder_type, scheduled_at, lead_minutes, repeat_rule, channel
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'push')
  `).run(
    familyId,
    createdBy,
    assignedToId || null,
    sourceModule || null,
    normalizedSourceId,
    title,
    message || null,
    normalizeCategory(reminderType),
    scheduledAt,
    Number(leadMinutes) || 0,
    repeatRule || 'none'
  );

  return db.prepare('SELECT * FROM notification_reminders WHERE id = ?')
    .get(result.lastInsertRowid);
}

function nextScheduledAt(current, repeatRule) {
  const date = new Date(current);
  switch (repeatRule) {
    case 'daily':
      date.setDate(date.getDate() + 1);
      return date.toISOString();
    case 'weekly':
      date.setDate(date.getDate() + 7);
      return date.toISOString();
    case 'monthly':
      date.setMonth(date.getMonth() + 1);
      return date.toISOString();
    default:
      return null;
  }
}

async function processDueReminders(now = new Date()) {
  const due = db.prepare(`
    SELECT *
    FROM notification_reminders
    WHERE is_enabled = 1
      AND datetime(scheduled_at, '-' || lead_minutes || ' minutes') <= datetime(?)
      AND (last_sent_at IS NULL OR datetime(last_sent_at) < datetime(scheduled_at))
    ORDER BY scheduled_at ASC
    LIMIT 100
  `).all(now.toISOString());

  let processed = 0;
  for (const reminder of due) {
    const recipients = reminder.assigned_to_id
      ? [reminder.assigned_to_id]
      : familyUserIds(reminder.family_id);

    await createAndSendNotification({
      familyId: reminder.family_id,
      recipientUserIds: recipients,
      createdBy: reminder.created_by,
      title: reminder.title,
      body: reminder.message,
      category: reminder.reminder_type,
      sourceModule: reminder.source_module || 'reminder',
      sourceId: reminder.source_id || reminder.id,
      payload: { reminder_id: reminder.id },
    });

    const next = nextScheduledAt(reminder.scheduled_at, reminder.repeat_rule);
    if (next) {
      db.prepare(`
        UPDATE notification_reminders
        SET scheduled_at = ?, last_sent_at = datetime('now'), updated_at = datetime('now')
        WHERE id = ?
      `).run(next, reminder.id);
    } else {
      db.prepare(`
        UPDATE notification_reminders
        SET last_sent_at = datetime('now'), is_enabled = 0, updated_at = datetime('now')
        WHERE id = ?
      `).run(reminder.id);
    }
    processed += 1;
  }

  return processed;
}

module.exports = {
  familyUserIds,
  validateFamilyUsers,
  registerToken,
  createAndSendNotification,
  listNotifications,
  unreadCount,
  markRead,
  deleteNotification,
  createReminder,
  processDueReminders,
  parsePayload,
};
