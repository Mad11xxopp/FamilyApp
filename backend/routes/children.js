const express = require('express');
const db = require('../database/db');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const financeService = require('../services/finance-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

router.get('/', (req, res) => {
  const rows = db.prepare(`
    SELECT id, name, first_name, last_name, email
    FROM users
    WHERE family_id = ? AND role = 'Child'
    ORDER BY name
  `).all(req.user.family_id);
  res.json({ children: rows });
});

router.get('/:id/limits', (req, res) => {
  try {
    const limits = financeService.getChildLimits({
      familyId: req.user.family_id,
      childId: Number(req.params.id),
    });
    res.json(limits);
  } catch (error) {
    res.status(error.statusCode || 500).json({ error: error.message });
  }
});

router.patch('/:id/limits', authorize('Admin', 'Parent'), (req, res) => {
  try {
    const limits = financeService.updateChildLimits({
      familyId: req.user.family_id,
      actor: req.user,
      childId: Number(req.params.id),
      body: req.body,
    });
    res.json(limits);
  } catch (error) {
    res.status(error.statusCode || 500).json({ error: error.message });
  }
});

module.exports = router;
