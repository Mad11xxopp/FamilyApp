// services/firebaseNotificationService.js
// Low-level Firebase Cloud Messaging delivery helpers.

const db = require('../database/db');
const firebaseService = require('./firebase-service');

const INVALID_TOKEN_CODES = new Set([
  'messaging/invalid-registration-token',
  'messaging/registration-token-not-registered',
  'messaging/invalid-argument',
]);

function dataToStrings(data = {}) {
  return Object.fromEntries(
    Object.entries(data)
      .filter(([, value]) => value !== undefined && value !== null)
      .map(([key, value]) => [key, String(value)])
  );
}

function deactivateToken(token) {
  db.prepare(`
    UPDATE notification_tokens
    SET is_active = 0, updated_at = datetime('now')
    WHERE fcm_token = ?
  `).run(token);
}

function deactivateInvalidTokens(tokens, responses = []) {
  responses.forEach((response, index) => {
    const code = response.error?.code;
    if (code && INVALID_TOKEN_CODES.has(code)) {
      deactivateToken(tokens[index]);
    }
  });
}

async function sendToTokens(tokens, { title, body, data = {} }) {
  const activeTokens = [...new Set(tokens.filter(Boolean))];
  if (activeTokens.length === 0) {
    return { successCount: 0, failureCount: 0, skipped: true };
  }

  const messaging = firebaseService.getMessaging();
  if (!messaging) {
    return {
      successCount: 0,
      failureCount: activeTokens.length,
      skipped: true,
      error: 'Firebase Admin SDK is not initialized.',
    };
  }

  const response = await messaging.sendEachForMulticast({
    tokens: activeTokens,
    notification: {
      title,
      body: body || '',
    },
    data: dataToStrings(data),
    android: {
      priority: 'high',
      notification: {
        channelId: 'family_hub_default',
      },
    },
    apns: {
      payload: {
        aps: {
          sound: 'default',
        },
      },
    },
    webpush: {
      notification: {
        title,
        body: body || '',
        icon: '/icons/Icon-192.png',
      },
    },
  });

  deactivateInvalidTokens(activeTokens, response.responses);
  return response;
}

module.exports = {
  sendToTokens,
  deactivateToken,
};
