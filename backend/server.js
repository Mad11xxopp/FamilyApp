// server.js
// Entry point for Family Hub Backend API

require('dotenv').config();
const express = require('express');
const cors = require('cors');

const authRoutes = require('./routes/auth');
const scheduleRoutes = require('./routes/schedule');
const budgetRoutes = require('./routes/budget');
const healthRoutes = require('./routes/health');

const app = express();
const PORT = process.env.PORT || 3000;

// ── Middleware ──────────────────────────────────────────────────
app.use(cors());
app.use(express.json());

// ── Routes ─────────────────────────────────────────────────────
app.use('/auth', authRoutes);
app.use('/schedule', scheduleRoutes);
app.use('/budget', budgetRoutes);
app.use('/health', healthRoutes);

// ── Health-check endpoint ──────────────────────────────────────
app.get('/', (req, res) => {
  res.json({
    message: 'Family Hub API is running',
    version: '1.0.0',
    endpoints: ['/auth/login', '/auth/signup', '/schedule', '/budget', '/health']
  });
});

// ── 404 handler ────────────────────────────────────────────────
app.use((req, res) => {
  res.status(404).json({ error: 'Endpoint not found.' });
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
