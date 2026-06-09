const express = require('express');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const finance = require('../services/family-finance-service');

const router = express.Router();

router.use(authenticate, requireFamilyScope);

function send(handler) {
  return (req, res) => {
    try {
      handler(req, res);
    } catch (error) {
      res.status(error.statusCode || 500).json({ error: error.message });
    }
  };
}

router.get('/summary', send((req, res) => {
  res.json(finance.summary({ familyId: req.user.family_id, actor: req.user }));
}));

router.post('/balance', authorize('Admin', 'Parent'), send((req, res) => {
  res.status(201).json(finance.setBalance({
    familyId: req.user.family_id,
    actor: req.user,
    body: req.body,
  }));
}));

router.patch('/balance', authorize('Admin', 'Parent'), send((req, res) => {
  res.json(finance.patchBalance({
    familyId: req.user.family_id,
    actor: req.user,
    body: req.body,
  }));
}));

router.post('/expense', authorize('Admin', 'Parent'), send((req, res) => {
  res.status(201).json(finance.addExpense({
    familyId: req.user.family_id,
    actor: req.user,
    body: req.body,
  }));
}));

router.get('/expenses', authorize('Admin', 'Parent'), send((req, res) => {
  res.json({ expenses: finance.expenses({ familyId: req.user.family_id }) });
}));

router.post('/child-limit', authorize('Admin', 'Parent'), send((req, res) => {
  res.status(201).json(finance.setChildLimit({
    familyId: req.user.family_id,
    actor: req.user,
    body: req.body,
  }));
}));

router.post('/allowance/calculate', authorize('Admin', 'Parent'), send((req, res) => {
  res.json(finance.allowanceCalculate({
    familyId: req.user.family_id,
    body: req.body,
  }));
}));

router.post('/allowance/pay', authorize('Admin', 'Parent'), send((req, res) => {
  res.status(201).json(finance.allowancePay({
    familyId: req.user.family_id,
    actor: req.user,
    body: req.body,
  }));
}));

module.exports = router;
