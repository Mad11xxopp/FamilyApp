const doctorService = require('./doctor-service');

let TelegramBot = null;
try {
  TelegramBot = require('node-telegram-bot-api');
} catch {
  TelegramBot = null;
}

let botInstance = null;

function isConfigured() {
  return Boolean(
    TelegramBot &&
      process.env.TELEGRAM_BOT_TOKEN &&
      process.env.TELEGRAM_ADMIN_CHAT_ID
  );
}

function doctorMessage(doctor) {
  const documents = (doctor.documents || [])
    .map((doc) => `- ${doc.document_type}: ${doc.file_url}`)
    .join('\n');

  return [
    'New Doctor Verification Request',
    '',
    `Full name: ${doctor.full_name}`,
    `Email: ${doctor.email}`,
    `Phone: ${doctor.phone_number || '-'}`,
    `Clinic: ${doctor.clinic_name || '-'}`,
    `Specialization: ${doctor.specialization || '-'}`,
    `License: ${doctor.medical_license_number}`,
    `City/Country: ${doctor.city || '-'} / ${doctor.country || '-'}`,
    '',
    'Documents:',
    documents || '- No documents',
  ].join('\n');
}

function inlineKeyboard(doctorId) {
  return {
    inline_keyboard: [
      [
        { text: 'Approve Doctor', callback_data: `doctor:approve:${doctorId}` },
        { text: 'Reject Doctor', callback_data: `doctor:reject:${doctorId}` },
      ],
      [
        {
          text: 'Request More Info',
          callback_data: `doctor:more:${doctorId}`,
        },
      ],
    ],
  };
}

async function notifyDoctorVerificationRequest(doctor) {
  if (!isConfigured()) {
    console.warn(
      'Telegram doctor verification skipped: TELEGRAM_BOT_TOKEN or TELEGRAM_ADMIN_CHAT_ID is not configured.'
    );
    return false;
  }

  const bot = initializeDoctorVerificationBot();
  await bot.sendMessage(process.env.TELEGRAM_ADMIN_CHAT_ID, doctorMessage(doctor), {
    reply_markup: inlineKeyboard(doctor.user_id),
    disable_web_page_preview: true,
  });
  return true;
}

function initializeDoctorVerificationBot() {
  if (!isConfigured()) return null;
  if (botInstance) return botInstance;

  botInstance = new TelegramBot(process.env.TELEGRAM_BOT_TOKEN, {
    polling: process.env.TELEGRAM_BOT_POLLING !== 'false',
  });

  botInstance.on('callback_query', async (query) => {
    const data = String(query.data || '');
    if (!data.startsWith('doctor:')) return;
    if (String(query.message?.chat?.id) !== String(process.env.TELEGRAM_ADMIN_CHAT_ID)) {
      await botInstance.answerCallbackQuery(query.id, {
        text: 'This action is restricted to the configured admin chat.',
        show_alert: true,
      });
      return;
    }

    const [, action, doctorId] = data.split(':');
    try {
      let updated;
      if (action === 'approve') {
        updated = doctorService.approveDoctor({ doctorId });
        await botInstance.answerCallbackQuery(query.id, {
          text: 'Doctor approved.',
        });
      } else if (action === 'reject') {
        updated = doctorService.rejectDoctor({
          doctorId,
          reason: 'Rejected from Telegram admin workflow.',
        });
        await botInstance.answerCallbackQuery(query.id, {
          text: 'Doctor rejected.',
        });
      } else if (action === 'more') {
        updated = doctorService.requestMoreInfo({
          doctorId,
          reason: 'Admin requested more verification information in Telegram.',
        });
        await botInstance.answerCallbackQuery(query.id, {
          text: 'More information requested.',
        });
      }

      if (updated && query.message?.chat?.id && query.message?.message_id) {
        await botInstance.editMessageReplyMarkup(
          { inline_keyboard: [] },
          {
            chat_id: query.message.chat.id,
            message_id: query.message.message_id,
          }
        );
        await botInstance.sendMessage(
          query.message.chat.id,
          `Doctor ${updated.full_name} status: ${updated.status}.`
        );
      }
    } catch (error) {
      await botInstance.answerCallbackQuery(query.id, {
        text: error.message,
        show_alert: true,
      });
    }
  });

  return botInstance;
}

module.exports = {
  initializeDoctorVerificationBot,
  notifyDoctorVerificationRequest,
};
