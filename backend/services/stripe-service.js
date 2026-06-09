const Stripe = require('stripe');

let cachedMode;
let cachedStripe;

function stripeMode() {
  return process.env.STRIPE_MODE === 'live' ? 'live' : 'test';
}

function secretKeyForMode(mode = stripeMode()) {
  return mode === 'live'
    ? process.env.STRIPE_SECRET_KEY_LIVE
    : process.env.STRIPE_SECRET_KEY_TEST;
}

function publishableKeyForMode(mode = stripeMode()) {
  return mode === 'live'
    ? process.env.STRIPE_PUBLISHABLE_KEY_LIVE
    : process.env.STRIPE_PUBLISHABLE_KEY_TEST;
}

function stripeClient() {
  const mode = stripeMode();
  const secretKey = secretKeyForMode(mode);
  if (!secretKey) return null;

  if (!cachedStripe || cachedMode !== mode) {
    cachedMode = mode;
    cachedStripe = new Stripe(secretKey, {
      apiVersion: '2025-10-29.clover',
      appInfo: {
        name: 'FamilyApp',
        version: '1.0.0',
      },
    });
  }
  return cachedStripe;
}

function requireStripe() {
  const stripe = stripeClient();
  if (!stripe) {
    const mode = stripeMode();
    const envName =
      mode === 'live' ? 'STRIPE_SECRET_KEY_LIVE' : 'STRIPE_SECRET_KEY_TEST';
    const error = new Error(`${envName} is not configured.`);
    error.statusCode = 503;
    throw error;
  }
  return stripe;
}

function webhookSecret() {
  return process.env.STRIPE_WEBHOOK_SECRET;
}

module.exports = {
  publishableKeyForMode,
  requireStripe,
  secretKeyForMode,
  stripeClient,
  stripeMode,
  webhookSecret,
};
