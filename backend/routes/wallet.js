const express = require('express');
const { authenticate, requireFamilyScope } = require('../middleware/auth');
const financeService = require('../services/finance-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

router.get('/balance', (req, res) => {
  try {
    res.json(financeService.walletBalance({
      familyId: req.user.family_id,
      currency: req.query.currency || 'usd',
    }));
  } catch (error) {
    res.status(error.statusCode || 500).json({ error: error.message });
  }
});

router.get('/transactions', (req, res) => {
  try {
    res.json({
      transactions: financeService.walletTransactions({
        familyId: req.user.family_id,
        limit: req.query.limit,
      }),
    });
  } catch (error) {
    res.status(error.statusCode || 500).json({ error: error.message });
  }
});

module.exports = router;
