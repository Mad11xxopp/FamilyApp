// controllers/notificationController.js
// Express handlers for FCM token registration and notification center APIs.

const notificationService = require('../services/notificationService');

function registerToken(req, res) {
  const { fcm_token, token, device_id, deviceId, platform } = req.body;
  const fcmToken = fcm_token || token;

  if (!fcmToken) {
    return res.status(400).json({ error: 'fcm_token is required.' });
  }

  notificationService.registerToken({
    familyId: req.user.family_id,
    userId: req.user.id,
    deviceId: device_id || deviceId || 'default',
    fcmToken,
    platform,
  });

  return res.status(201).json({ message: 'FCM token registered.' });
}

async function send(req, res, next) {
  try {
    const {
      title,
      body,
      message,
      category,
      source_module,
      sourceModule,
      source_id,
      sourceId,
      target_user_ids,
      targetUserIds,
      broadcast,
      data,
    } = req.body;

    if (!title) {
      return res.status(400).json({ error: 'title is required.' });
    }

    const recipients = broadcast
      ? notificationService.familyUserIds(req.user.family_id)
      : notificationService.validateFamilyUsers(
        req.user.family_id,
        target_user_ids || targetUserIds || [req.user.id]
      );

    if (recipients.length === 0) {
      return res.status(400).json({ error: 'No valid recipients in this family.' });
    }

    const result = await notificationService.createAndSendNotification({
      familyId: req.user.family_id,
      recipientUserIds: recipients,
      createdBy: req.user.id,
      title,
      body: body || message,
      category,
      sourceModule: source_module || sourceModule,
      sourceId: source_id || sourceId,
      payload: data || {},
    });

    return res.status(201).json({
      notifications: result.notifications,
      delivery: {
        successCount: result.delivery.successCount || 0,
        failureCount: result.delivery.failureCount || 0,
        skipped: Boolean(result.delivery.skipped),
        error: result.delivery.error,
      },
    });
  } catch (error) {
    return next(error);
  }
}

function list(req, res) {
  const limit = Number(req.query.limit) || 50;
  const notifications = notificationService.listNotifications({
    familyId: req.user.family_id,
    userId: req.user.id,
    limit,
  });

  return res.json({
    unread_count: notificationService.unreadCount({
      familyId: req.user.family_id,
      userId: req.user.id,
    }),
    notifications,
  });
}

function markRead(req, res) {
  const ok = notificationService.markRead({
    familyId: req.user.family_id,
    userId: req.user.id,
    notificationId: req.params.id,
  });

  if (!ok) {
    return res.status(404).json({ error: 'Notification not found.' });
  }
  return res.json({ message: 'Notification marked as read.' });
}

function remove(req, res) {
  const ok = notificationService.deleteNotification({
    familyId: req.user.family_id,
    userId: req.user.id,
    notificationId: req.params.id,
  });

  if (!ok) {
    return res.status(404).json({ error: 'Notification not found.' });
  }
  return res.json({ message: 'Notification deleted.' });
}

module.exports = {
  registerToken,
  send,
  list,
  markRead,
  remove,
};
