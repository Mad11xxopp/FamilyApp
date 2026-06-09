const express = require('express');
const { authenticate, authorize, requireFamilyScope } = require('../middleware/auth');
const financeService = require('../services/finance-service');
const stripeService = require('../services/stripe-service');

const router = express.Router();

router.post(
  '/create-payment-intent',
  authenticate,
  requireFamilyScope,
  authorize('Admin', 'Parent'),
  async (req, res) => {
    try {
      const amountCents = financeService.amountToCents(req.body);
      const response = await financeService.createWalletPaymentIntent({
        familyId: req.user.family_id,
        actor: req.user,
        amountCents,
        currency: req.body.currency || 'usd',
        idempotencyKey:
          req.headers['idempotency-key'] ||
          req.body.idempotencyKey ||
          req.body.idempotency_key,
        metadata: req.body.metadata || {},
      });
      res.status(201).json(response);
    } catch (error) {
      res.status(error.statusCode || 500).json({ error: error.message });
    }
  }
);

router.post(
  '/create-setup-intent',
  authenticate,
  requireFamilyScope,
  authorize('Admin', 'Parent'),
  async (req, res) => {
    try {
      const response = await financeService.createCardSetupIntent({
        familyId: req.user.family_id,
        actor: req.user,
        currency: req.body.currency || 'usd',
        idempotencyKey:
          req.headers['idempotency-key'] ||
          req.body.idempotencyKey ||
          req.body.idempotency_key,
      });
      res.status(201).json(response);
    } catch (error) {
      res.status(error.statusCode || 500).json({ error: error.message });
    }
  }
);

router.get(
  '/cards',
  authenticate,
  requireFamilyScope,
  async (req, res) => {
    try {
      const cards = await financeService.listSavedCards({
        familyId: req.user.family_id,
        actor: req.user,
        currency: req.query.currency || 'usd',
      });
      res.json({ cards });
    } catch (error) {
      res.status(error.statusCode || 500).json({ error: error.message });
    }
  }
);

async function webhook(req, res) {
  let stripe;
  try {
    stripe = stripeService.requireStripe();
  } catch (error) {
    return res.status(error.statusCode || 500).json({ error: error.message });
  }
  const secret = stripeService.webhookSecret();
  const signature = req.headers['stripe-signature'];

  if (!secret) {
    return res.status(503).json({ error: 'STRIPE_WEBHOOK_SECRET is not configured.' });
  }

  let event;
  try {
    event = stripe.webhooks.constructEvent(req.body, signature, secret);
  } catch (error) {
    return res.status(400).send(`Webhook Error: ${error.message}`);
  }

  try {
    const result = await financeService.processStripeEvent(event);
    res.json(result);
  } catch (error) {
    console.error('Stripe webhook processing failed:', error.message);
    res.status(500).json({ error: 'Webhook processing failed.' });
  }
}

module.exports = { router, webhook };
