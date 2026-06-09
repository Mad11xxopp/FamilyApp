// server.js
// Entry point for Family Hub Backend API

const path = require('path');
require('dotenv').config({ path: path.join(__dirname, '.env') });
const express = require('express');
const cors = require('cors');
const firebaseService = require('./services/firebase-service');
const notificationService = require('./services/notificationService');
const telegramDoctorBot = require('./services/telegram-doctor-bot-service');

const authRoutes = require('./routes/auth');
const scheduleRoutes = require('./routes/schedule');
const budgetRoutes = require('./routes/budget');
const healthRoutes = require('./routes/health');
const choresRoutes = require('./routes/chores');
const allowanceRoutes = require('./routes/allowance');
const allowanceLimitRoutes = require('./routes/allowance-limits');
const pickupRouteRoutes = require('./routes/pickup-routes');
const emergencyContactRoutes = require('./routes/emergency-contacts');
const auditLogRoutes = require('./routes/audit-log');
const healthBackupRoutes = require('./routes/health-backups');
const syncRoutes = require('./routes/sync');
const documentRoutes = require('./routes/documents');
const notificationRoutes = require('./routes/notifications');
const activityRoutes = require('./routes/activities');
const logisticsRoutes = require('./routes/logistics');
const paymentRoutes = require('./routes/payments');
const walletRoutes = require('./routes/wallet');
const childRoutes = require('./routes/children');
const financeRoutes = require('./routes/finance');
const doctorRoutes = require('./routes/doctors');
const adminDoctorRoutes = require('./routes/admin-doctors');
const parentDoctorAccessRoutes = require('./routes/parent-doctor-access');
const doctorNoteRoutes = require('./routes/doctor-notes');
const medicalFileRoutes = require('./routes/medical-files');

const app = express();
const PORT = process.env.PORT || 3000;

// ── Initialize Firebase Admin SDK ──────────────────────────────
firebaseService.initializeFirebase();
telegramDoctorBot.initializeDoctorVerificationBot();
notificationService.processDueReminders().catch((error) => {
  console.error('Initial notification scheduler failed:', error.message);
});
setInterval(() => {
  notificationService.processDueReminders().catch((error) => {
    console.error('Notification scheduler failed:', error.message);
  });
}, 60 * 1000);

// ── Middleware ──────────────────────────────────────────────────
app.use(cors());
app.post('/payments/webhook', express.raw({ type: 'application/json' }), paymentRoutes.webhook);
app.use(express.json());

// ── Routes ─────────────────────────────────────────────────────
app.use('/auth', authRoutes);
app.use('/schedule', scheduleRoutes);
app.use('/budget', budgetRoutes);
app.use('/health', healthRoutes);
app.use('/chores', choresRoutes);
app.use('/allowance', allowanceRoutes);
app.use('/allowance-limits', allowanceLimitRoutes);
app.use('/pickup-routes', pickupRouteRoutes);
app.use('/emergency-contacts', emergencyContactRoutes);
app.use('/audit-log', auditLogRoutes);
app.use('/health-backups', healthBackupRoutes);
app.use('/sync', syncRoutes);
app.use('/documents', documentRoutes);
app.use('/notifications', notificationRoutes);
app.use('/activities', activityRoutes);
app.use('/logistics', logisticsRoutes);
app.use('/payments', paymentRoutes.router);
app.use('/wallet', walletRoutes);
app.use('/children', childRoutes);
app.use('/finance', financeRoutes);
app.use('/doctors', doctorRoutes);
app.use('/admin/doctors', adminDoctorRoutes);
app.use('/parents/doctor-access', parentDoctorAccessRoutes);
app.use('/doctor-notes', doctorNoteRoutes);
app.use('/medical-files', medicalFileRoutes);
// ── Health-check endpoint ──────────────────────────────────────
app.get('/', (req, res) => {
  res.json({
    message: 'Family Hub API is running',
    version: '1.0.0',
    endpoints: [
      '/auth/login',
      '/auth/signup',
      '/auth/firebase-link',
      '/auth/register-doctor',
      '/schedule',
      '/budget',
      '/health',
      '/chores',
      '/allowance',
      '/allowance-limits',
      '/pickup-routes',
      '/emergency-contacts',
      '/audit-log',
      '/health-backups',
      '/sync/push',
      '/sync/pull',
      '/sync/status',
      '/documents',
      '/notifications',
      '/activities',
      '/logistics/route-plan',
      '/payments/create-payment-intent',
      '/payments/create-setup-intent',
      '/payments/cards',
      '/payments/webhook',
      '/wallet/balance',
      '/wallet/transactions',
      '/finance/summary',
      '/finance/balance',
      '/finance/expense',
      '/finance/expenses',
      '/finance/child-limit',
      '/finance/allowance/calculate',
      '/finance/allowance/pay',
      '/budget/forecast',
      '/budget/simulation',
      '/children/:id/limits',
      '/doctors/me',
      '/doctors/dashboard',
      '/doctors/children/:childId/health-records',
      '/doctors/directory',
      '/doctors/family-children',
      '/doctors/family-access',
      '/doctors/grant-child-access',
      '/doctors/request-child-access',
      '/admin/doctors/pending',
      '/admin/doctors/:doctorId/approve',
      '/admin/doctors/:doctorId/reject',
      '/parents/doctor-access',
      '/parents/doctor-access/doctors',
      '/parents/doctor-access/grant',
      '/parents/doctor-access/pending',
      '/parents/doctor-access/approve',
      '/parents/doctor-access/reject',
      '/doctor-notes/child/:childId',
      '/doctor-notes',
      '/medical-files/upload',
      '/medical-files/child/:childId',
    ]
  });
});

// ── 404 handler ────────────────────────────────────────────────
app.use((req, res) => {
  res.status(404).json({
    error: `Endpoint not found: ${req.method} ${req.originalUrl}`,
  });
});

// ── Error handler ──────────────────────────────────────────────
app.use((err, req, res, next) => {
  console.error('Server error:', err.message);
  res.status(500).json({ error: 'Internal server error.' });
});

// ── Start server ───────────────────────────────────────────────
app.listen(PORT, () => {
  console.log(`Family Hub API running on http://localhost:${PORT}`);
});
