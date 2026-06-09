const db = require('../database/db');
const auditService = require('./audit-service');
const notificationService = require('./notificationService');
const stripeService = require('./stripe-service');

const FORECAST_CATEGORIES = [
  'school',
  'medicine',
  'food',
  'transport',
  'activities',
  'subscriptions',
  'allowance',
];

function nowIso() {
  return new Date().toISOString();
}

function normalizeCurrency(value) {
  return String(value || 'usd').trim().toLowerCase();
}

function toCents(value, fieldName = 'amount') {
  if (value === undefined || value === null || value === '') {
    const error = new Error(`${fieldName} is required.`);
    error.statusCode = 400;
    throw error;
  }
  const number = Number(value);
  if (!Number.isFinite(number) || number <= 0) {
    const error = new Error(`${fieldName} must be greater than 0.`);
    error.statusCode = 400;
    throw error;
  }
  return Math.round(number);
}

function amountToCents(body) {
  if (body.amount_cents !== undefined) return toCents(body.amount_cents, 'amount_cents');
  if (body.amountCents !== undefined) return toCents(body.amountCents, 'amountCents');
  return Math.round(Number(body.amount || 0) * 100);
}

function centsToMoney(cents) {
  return Math.round(Number(cents || 0)) / 100;
}

function publicWallet(row) {
  return {
    id: row.id,
    family_id: row.family_id,
    currency: row.currency,
    balance_cents: row.balance_cents,
    balance: centsToMoney(row.balance_cents),
    pending_cents: row.pending_cents,
    pending: centsToMoney(row.pending_cents),
    mode: row.mode,
    updated_at: row.updated_at,
  };
}

function publicCard(row) {
  return {
    id: row.id,
    payment_method_id: row.stripe_payment_method_id,
    brand: row.brand,
    last4: row.last4,
    exp_month: row.exp_month,
    exp_year: row.exp_year,
    country: row.country,
    funding: row.funding,
    mode: row.mode,
    is_default: Boolean(row.is_default),
    created_at: row.created_at,
  };
}

function assertParent(actor) {
  if (!actor || !['Admin', 'Parent'].includes(actor.role)) {
    const error = new Error('Parent-only financial control.');
    error.statusCode = 403;
    throw error;
  }
}

function ensureWallet({ familyId, currency = 'usd', mode = stripeService.stripeMode() }) {
  const normalizedCurrency = normalizeCurrency(currency);
  db.prepare(`
    INSERT OR IGNORE INTO family_wallets (family_id, currency, mode)
    VALUES (?, ?, ?)
  `).run(familyId, normalizedCurrency, mode);

  return db.prepare(`
    SELECT * FROM family_wallets
    WHERE family_id = ? AND currency = ?
  `).get(familyId, normalizedCurrency);
}

async function ensureStripeCustomer(wallet, family) {
  if (wallet.stripe_customer_id) return wallet;

  const stripe = stripeService.requireStripe();
  const customer = await stripe.customers.create({
    name: family?.name || `Family ${wallet.family_id}`,
    metadata: {
      family_id: String(wallet.family_id),
      wallet_id: String(wallet.id),
    },
  });

  db.prepare(`
    UPDATE family_wallets
    SET stripe_customer_id = ?, updated_at = datetime('now')
    WHERE id = ?
  `).run(customer.id, wallet.id);

  return db.prepare('SELECT * FROM family_wallets WHERE id = ?').get(wallet.id);
}

async function createWalletPaymentIntent({
  familyId,
  actor,
  amountCents,
  currency = 'usd',
  idempotencyKey,
  metadata = {},
}) {
  assertParent(actor);
  if (!amountCents || amountCents < 50) {
    const error = new Error('Minimum card top-up is 50 cents.');
    error.statusCode = 400;
    throw error;
  }

  const normalizedCurrency = normalizeCurrency(currency);
  const mode = stripeService.stripeMode();
  const publishableKey = stripeService.publishableKeyForMode(mode);
  if (!publishableKey) {
    const error = new Error(
      mode === 'live'
        ? 'STRIPE_PUBLISHABLE_KEY_LIVE is not configured.'
        : 'STRIPE_PUBLISHABLE_KEY_TEST is not configured.'
    );
    error.statusCode = 503;
    throw error;
  }

  if (idempotencyKey) {
    const existing = db.prepare(`
      SELECT * FROM payment_intents
      WHERE family_id = ? AND idempotency_key = ?
    `).get(familyId, idempotencyKey);
    if (existing) {
      return {
        paymentIntentId: existing.stripe_payment_intent_id,
        paymentIntentClientSecret: existing.client_secret,
        publishableKey,
        mode: existing.mode,
        amountCents: existing.amount_cents,
        currency: existing.currency,
      };
    }
  }

  let wallet = ensureWallet({ familyId, currency: normalizedCurrency, mode });
  const family = db.prepare('SELECT * FROM families WHERE id = ?').get(familyId);
  wallet = await ensureStripeCustomer(wallet, family);

  const stripe = stripeService.requireStripe();
  const intentMetadata = {
    family_id: String(familyId),
    wallet_id: String(wallet.id),
    created_by: String(actor.id),
    purpose: 'family_wallet_top_up',
    ...metadata,
  };

  const paymentIntent = await stripe.paymentIntents.create(
    {
      amount: amountCents,
      currency: normalizedCurrency,
      customer: wallet.stripe_customer_id,
      automatic_payment_methods: { enabled: true },
      metadata: intentMetadata,
    },
    idempotencyKey ? { idempotencyKey } : undefined
  );

  db.prepare(`
    INSERT INTO payment_intents (
      family_id, wallet_id, created_by, stripe_payment_intent_id,
      client_secret, amount_cents, currency, status, mode, idempotency_key, metadata
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    familyId,
    wallet.id,
    actor.id,
    paymentIntent.id,
    paymentIntent.client_secret,
    paymentIntent.amount,
    paymentIntent.currency,
    paymentIntent.status,
    mode,
    idempotencyKey || null,
    JSON.stringify(intentMetadata)
  );

  auditService.logAction({
    familyId,
    actor,
    action: 'payment_intent.created',
    entityType: 'payment_intent',
    entityId: paymentIntent.id,
    metadata: { amount_cents: amountCents, currency: normalizedCurrency, mode },
  });

  return {
    paymentIntentId: paymentIntent.id,
    paymentIntentClientSecret: paymentIntent.client_secret,
    publishableKey,
    mode,
    amountCents: paymentIntent.amount,
    currency: paymentIntent.currency,
  };
}

async function createCardSetupIntent({
  familyId,
  actor,
  currency = 'usd',
  idempotencyKey,
}) {
  assertParent(actor);
  const mode = stripeService.stripeMode();
  const publishableKey = stripeService.publishableKeyForMode(mode);
  if (!publishableKey) {
    const error = new Error(
      mode === 'live'
        ? 'STRIPE_PUBLISHABLE_KEY_LIVE is not configured.'
        : 'STRIPE_PUBLISHABLE_KEY_TEST is not configured.'
    );
    error.statusCode = 503;
    throw error;
  }

  if (idempotencyKey) {
    const existing = db.prepare(`
      SELECT * FROM card_setup_intents
      WHERE family_id = ? AND idempotency_key = ?
    `).get(familyId, idempotencyKey);
    if (existing) {
      return {
        setupIntentId: existing.stripe_setup_intent_id,
        setupIntentClientSecret: existing.client_secret,
        publishableKey,
        mode: existing.mode,
      };
    }
  }

  let wallet = ensureWallet({ familyId, currency, mode });
  const family = db.prepare('SELECT * FROM families WHERE id = ?').get(familyId);
  wallet = await ensureStripeCustomer(wallet, family);

  const stripe = stripeService.requireStripe();
  const metadata = {
    family_id: String(familyId),
    wallet_id: String(wallet.id),
    created_by: String(actor.id),
    purpose: 'save_family_card',
  };
  const setupIntent = await stripe.setupIntents.create(
    {
      customer: wallet.stripe_customer_id,
      payment_method_types: ['card'],
      usage: 'off_session',
      metadata,
    },
    idempotencyKey ? { idempotencyKey } : undefined
  );

  db.prepare(`
    INSERT INTO card_setup_intents (
      family_id, wallet_id, created_by, stripe_setup_intent_id,
      client_secret, status, mode, idempotency_key, metadata
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).run(
    familyId,
    wallet.id,
    actor.id,
    setupIntent.id,
    setupIntent.client_secret,
    setupIntent.status,
    mode,
    idempotencyKey || null,
    JSON.stringify(metadata)
  );

  auditService.logAction({
    familyId,
    actor,
    action: 'card_setup_intent.created',
    entityType: 'card_setup_intent',
    entityId: setupIntent.id,
    metadata: { mode },
  });

  return {
    setupIntentId: setupIntent.id,
    setupIntentClientSecret: setupIntent.client_secret,
    publishableKey,
    mode,
  };
}

function upsertPaymentMethod({ familyId, walletId, createdBy, customerId, paymentMethod, mode }) {
  if (!paymentMethod || paymentMethod.type !== 'card') return null;
  const card = paymentMethod.card || {};
  db.prepare(`
    INSERT INTO saved_payment_methods (
      family_id, wallet_id, created_by, stripe_customer_id, stripe_payment_method_id,
      brand, last4, exp_month, exp_year, country, funding, mode
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(stripe_payment_method_id) DO UPDATE SET
      brand = excluded.brand,
      last4 = excluded.last4,
      exp_month = excluded.exp_month,
      exp_year = excluded.exp_year,
      country = excluded.country,
      funding = excluded.funding,
      updated_at = datetime('now')
  `).run(
    familyId,
    walletId,
    createdBy || null,
    customerId,
    paymentMethod.id,
    card.brand || null,
    card.last4 || null,
    card.exp_month || null,
    card.exp_year || null,
    card.country || null,
    card.funding || null,
    mode
  );

  return db.prepare(`
    SELECT * FROM saved_payment_methods
    WHERE stripe_payment_method_id = ?
  `).get(paymentMethod.id);
}

async function listSavedCards({ familyId, actor, currency = 'usd' }) {
  const mode = stripeService.stripeMode();
  let wallet = ensureWallet({ familyId, currency, mode });
  const stripe = stripeService.stripeClient();
  if (stripe) {
    const family = db.prepare('SELECT * FROM families WHERE id = ?').get(familyId);
    wallet = await ensureStripeCustomer(wallet, family);
  }

  if (stripe && wallet.stripe_customer_id) {
    const paymentMethods = await stripe.paymentMethods.list({
      customer: wallet.stripe_customer_id,
      type: 'card',
    });
    for (const paymentMethod of paymentMethods.data) {
      upsertPaymentMethod({
        familyId,
        walletId: wallet.id,
        createdBy: actor?.id,
        customerId: wallet.stripe_customer_id,
        paymentMethod,
        mode,
      });
    }
  }

  return db.prepare(`
    SELECT * FROM saved_payment_methods
    WHERE family_id = ?
    ORDER BY updated_at DESC
  `).all(familyId).map(publicCard);
}

function walletBalance({ familyId, currency = 'usd' }) {
  const wallet = ensureWallet({ familyId, currency });
  return publicWallet(wallet);
}

function walletTransactions({ familyId, limit = 100 }) {
  return db.prepare(`
    SELECT wt.*, u.name as child_name, actor.name as actor_name
    FROM wallet_transactions wt
    LEFT JOIN users u ON wt.child_id = u.id
    LEFT JOIN users actor ON wt.actor_id = actor.id
    WHERE wt.family_id = ?
    ORDER BY wt.created_at DESC
    LIMIT ?
  `).all(familyId, Math.min(Number(limit) || 100, 250));
}

const postPaymentSucceeded = db.transaction((paymentIntent) => {
  const payment = db.prepare(`
    SELECT * FROM payment_intents
    WHERE stripe_payment_intent_id = ?
  `).get(paymentIntent.id);

  const familyId = Number(payment?.family_id || paymentIntent.metadata?.family_id);
  const walletId = Number(payment?.wallet_id || paymentIntent.metadata?.wallet_id);
  if (!familyId || !walletId) return { skipped: true, reason: 'missing_wallet_metadata' };

  const existingTxn = db.prepare(`
    SELECT * FROM wallet_transactions
    WHERE stripe_payment_intent_id = ?
  `).get(paymentIntent.id);
  if (existingTxn) return { skipped: true, transaction: existingTxn };

  const amount = Number(paymentIntent.amount_received || paymentIntent.amount || 0);
  if (amount <= 0) return { skipped: true, reason: 'zero_amount' };

  db.prepare(`
    UPDATE family_wallets
    SET balance_cents = balance_cents + ?, updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(amount, walletId, familyId);

  const result = db.prepare(`
    INSERT INTO wallet_transactions (
      family_id, wallet_id, actor_id, type, amount_cents, currency, status,
      description, source_module, source_id, stripe_payment_intent_id, metadata
    )
    VALUES (?, ?, ?, 'card_top_up', ?, ?, 'posted', ?, 'stripe', ?, ?, ?)
  `).run(
    familyId,
    walletId,
    payment?.created_by || null,
    amount,
    normalizeCurrency(paymentIntent.currency),
    'Card top-up',
    paymentIntent.id,
    paymentIntent.id,
    JSON.stringify({ status: paymentIntent.status })
  );

  db.prepare(`
    UPDATE payment_intents
    SET status = ?, updated_at = datetime('now')
    WHERE stripe_payment_intent_id = ?
  `).run(paymentIntent.status, paymentIntent.id);

  return { transactionId: result.lastInsertRowid };
});

const postPaymentStatus = db.transaction((paymentIntent) => {
  db.prepare(`
    UPDATE payment_intents
    SET status = ?, updated_at = datetime('now')
    WHERE stripe_payment_intent_id = ?
  `).run(paymentIntent.status, paymentIntent.id);
});

const postRefund = db.transaction((refund) => {
  const paymentIntentId = refund.payment_intent;
  const payment = paymentIntentId
    ? db.prepare(`
      SELECT * FROM payment_intents
      WHERE stripe_payment_intent_id = ?
    `).get(paymentIntentId)
    : null;
  if (!payment) return { skipped: true, reason: 'payment_not_found' };

  const existing = db.prepare(`
    SELECT * FROM wallet_transactions
    WHERE stripe_refund_id = ?
  `).get(refund.id);
  if (existing) return { skipped: true, transaction: existing };

  const amount = Number(refund.amount || 0);
  if (amount <= 0) return { skipped: true, reason: 'zero_amount' };

  db.prepare(`
    UPDATE family_wallets
    SET balance_cents = balance_cents - ?, updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(amount, payment.wallet_id, payment.family_id);

  const result = db.prepare(`
    INSERT INTO wallet_transactions (
      family_id, wallet_id, actor_id, type, amount_cents, currency, status,
      description, source_module, source_id, stripe_payment_intent_id, stripe_refund_id, metadata
    )
    VALUES (?, ?, ?, 'refund', ?, ?, 'posted', ?, 'stripe', ?, ?, ?, ?)
  `).run(
    payment.family_id,
    payment.wallet_id,
    payment.created_by,
    -amount,
    normalizeCurrency(refund.currency),
    'Stripe refund',
    refund.id,
    paymentIntentId,
    refund.id,
    JSON.stringify({ reason: refund.reason, status: refund.status })
  );

  return { transactionId: result.lastInsertRowid };
});

function postSetupIntentSucceeded(setupIntent) {
  const existing = db.prepare(`
    SELECT * FROM card_setup_intents
    WHERE stripe_setup_intent_id = ?
  `).get(setupIntent.id);
  if (!existing) return { skipped: true, reason: 'setup_intent_not_found' };

  db.prepare(`
    UPDATE card_setup_intents
    SET status = ?, updated_at = datetime('now')
    WHERE stripe_setup_intent_id = ?
  `).run(setupIntent.status, setupIntent.id);

  return { setupIntentId: setupIntent.id };
}

function markWebhookReceived(event) {
  db.prepare(`
    INSERT OR IGNORE INTO stripe_webhook_events (event_id, type, livemode, payload)
    VALUES (?, ?, ?, ?)
  `).run(event.id, event.type, event.livemode ? 1 : 0, JSON.stringify(event));

  return db.prepare(`
    SELECT * FROM stripe_webhook_events
    WHERE event_id = ?
  `).get(event.id);
}

function markWebhookProcessed(eventId) {
  db.prepare(`
    UPDATE stripe_webhook_events
    SET processed_at = datetime('now')
    WHERE event_id = ?
  `).run(eventId);
}

async function processStripeEvent(event) {
  const webhook = markWebhookReceived(event);
  if (webhook.processed_at) return { duplicate: true };

  switch (event.type) {
    case 'payment_intent.succeeded':
      postPaymentSucceeded(event.data.object);
      break;
    case 'payment_intent.payment_failed':
    case 'payment_intent.canceled':
    case 'payment_intent.processing':
      postPaymentStatus(event.data.object);
      break;
    case 'refund.succeeded':
    case 'charge.refunded':
      postRefund(event.data.object);
      break;
    case 'charge.dispute.created':
      postRefund({
        id: event.data.object.id,
        amount: event.data.object.amount,
        currency: event.data.object.currency,
        payment_intent: event.data.object.payment_intent,
        reason: 'dispute',
        status: 'created',
      });
      break;
    case 'setup_intent.succeeded':
      postSetupIntentSucceeded(event.data.object);
      break;
    case 'setup_intent.setup_failed':
    case 'setup_intent.canceled':
      db.prepare(`
        UPDATE card_setup_intents
        SET status = ?, updated_at = datetime('now')
        WHERE stripe_setup_intent_id = ?
      `).run(event.data.object.status, event.data.object.id);
      break;
    default:
      break;
  }

  markWebhookProcessed(event.id);
  return { received: true };
}

function ensureAllowance({ familyId, childId, parentId }) {
  let allowance = db.prepare(`
    SELECT * FROM allowance
    WHERE family_id = ? AND child_id = ?
  `).get(familyId, childId);
  if (allowance) return allowance;

  const result = db.prepare(`
    INSERT INTO allowance (family_id, child_id, parent_id, weekly_amount, current_balance)
    VALUES (?, ?, ?, 0, 0)
  `).run(familyId, childId, parentId);
  return db.prepare('SELECT * FROM allowance WHERE id = ?').get(result.lastInsertRowid);
}

function childInFamily(familyId, childId) {
  return db.prepare(`
    SELECT * FROM users
    WHERE id = ? AND family_id = ? AND role = 'Child'
  `).get(childId, familyId);
}

const approveAllowancePayoutTx = db.transaction(({
  familyId,
  actor,
  childId,
  amountCents,
  currency,
  description,
  idempotencyKey,
  sourceModule = 'allowance',
  sourceId = null,
}) => {
  if (idempotencyKey) {
    const existing = db.prepare(`
      SELECT * FROM wallet_transactions
      WHERE family_id = ? AND idempotency_key = ?
    `).get(familyId, idempotencyKey);
    if (existing) return { duplicate: true, walletTransaction: existing };
  }

  const wallet = ensureWallet({ familyId, currency });
  if (wallet.balance_cents < amountCents) {
    const error = new Error('Family wallet balance is insufficient.');
    error.statusCode = 400;
    error.details = { balance_cents: wallet.balance_cents };
    throw error;
  }

  const child = childInFamily(familyId, childId);
  if (!child) {
    const error = new Error('Child not found in current family.');
    error.statusCode = 404;
    throw error;
  }

  const allowance = ensureAllowance({ familyId, childId, parentId: actor.id });
  db.prepare(`
    UPDATE family_wallets
    SET balance_cents = balance_cents - ?, updated_at = datetime('now')
    WHERE id = ?
  `).run(amountCents, wallet.id);

  const walletTxn = db.prepare(`
    INSERT INTO wallet_transactions (
      family_id, wallet_id, actor_id, child_id, type, amount_cents, currency,
      status, description, source_module, source_id, idempotency_key
    )
    VALUES (?, ?, ?, ?, 'allowance_payout', ?, ?, 'posted', ?, ?, ?, ?)
  `).run(
    familyId,
    wallet.id,
    actor.id,
    childId,
    -amountCents,
    normalizeCurrency(currency),
    description || 'Allowance payout approved',
    sourceModule,
    sourceId == null ? null : String(sourceId),
    idempotencyKey || null
  );

  db.prepare(`
    UPDATE allowance
    SET current_balance = current_balance + ?,
        month_earned = month_earned + ?,
        updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(centsToMoney(amountCents), centsToMoney(amountCents), allowance.id, familyId);

  const allowanceTxn = db.prepare(`
    INSERT INTO allowance_transactions (
      family_id, allowance_id, type, amount, description, chore_id, transaction_date
    )
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `).run(
    familyId,
    allowance.id,
    sourceModule === 'chores' ? 'chore_completion' : 'credit',
    centsToMoney(amountCents),
    description || 'Allowance payout approved',
    sourceModule === 'chores' ? Number(sourceId) : null,
    nowIso()
  );

  return {
    walletTransactionId: walletTxn.lastInsertRowid,
    allowanceTransactionId: allowanceTxn.lastInsertRowid,
    allowanceId: allowance.id,
    child,
  };
});

async function approveAllowancePayout(params) {
  assertParent(params.actor);
  const result = approveAllowancePayoutTx(params);

  auditService.logAction({
    familyId: params.familyId,
    actor: params.actor,
    action: 'allowance.payout_approved',
    entityType: 'allowance',
    entityId: result.allowanceId,
    metadata: {
      child_id: params.childId,
      amount_cents: params.amountCents,
      source_module: params.sourceModule || 'allowance',
      source_id: params.sourceId,
    },
  });

  if (result.child?.id) {
    notificationService.createAndSendNotification({
      familyId: params.familyId,
      recipientUserIds: [result.child.id],
      createdBy: params.actor.id,
      title: 'Allowance approved',
      body: params.description || `${centsToMoney(params.amountCents).toFixed(2)} added`,
      category: 'allowance',
      sourceModule: params.sourceModule || 'allowance',
      sourceId: params.sourceId || result.allowanceId,
    }).catch((error) => console.error('Allowance payout notification failed:', error.message));
  }

  return result;
}

async function approveChoreReward({ familyId, actor, choreId, idempotencyKey }) {
  assertParent(actor);
  const chore = db.prepare(`
    SELECT * FROM chores
    WHERE id = ? AND family_id = ?
  `).get(choreId, familyId);
  if (!chore) {
    const error = new Error('Chore not found.');
    error.statusCode = 404;
    throw error;
  }
  if (!chore.assigned_to_id) {
    const error = new Error('Chore has no assigned child.');
    error.statusCode = 400;
    throw error;
  }
  if (!chore.is_completed) {
    const error = new Error('Chore must be completed before reward approval.');
    error.statusCode = 400;
    throw error;
  }
  const amountCents = Math.round(Number(chore.reward_amount || 0) * 100);
  if (amountCents <= 0) {
    const error = new Error('Chore has no reward amount.');
    error.statusCode = 400;
    throw error;
  }
  const existing = db.prepare(`
    SELECT * FROM allowance_transactions
    WHERE family_id = ? AND chore_id = ?
  `).get(familyId, chore.id);
  if (existing) return { duplicate: true, allowanceTransaction: existing };

  return approveAllowancePayout({
    familyId,
    actor,
    childId: chore.assigned_to_id,
    amountCents,
    currency: 'usd',
    description: `Chore reward: ${chore.title}`,
    idempotencyKey: idempotencyKey || `chore-reward-${familyId}-${chore.id}`,
    sourceModule: 'chores',
    sourceId: chore.id,
  });
}

function budgetForecast({ familyId }) {
  const now = new Date();
  const start = new Date(now.getFullYear(), now.getMonth(), 1);
  const end = new Date(now.getFullYear(), now.getMonth() + 1, 1);
  const daysInMonth = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
  const elapsedDays = Math.max(1, now.getDate());

  const rows = db.prepare(`
    SELECT *
    FROM budget
    WHERE family_id = ?
      AND (date IS NULL OR (date >= ? AND date < ?))
  `).all(familyId, start.toISOString(), end.toISOString());

  const categoryTotals = Object.fromEntries(FORECAST_CATEGORIES.map((category) => [category, 0]));
  let income = 0;
  let expense = 0;
  for (const row of rows) {
    const amount = Number(row.amount || 0);
    if (row.type === 'income') {
      income += amount;
      continue;
    }
    if (row.type === 'expense') {
      expense += amount;
      const category = normalizeBudgetCategory(row.category);
      categoryTotals[category] = (categoryTotals[category] || 0) + amount;
    }
  }

  const allowanceWeekly = db.prepare(`
    SELECT COALESCE(SUM(weekly_amount), 0) as total
    FROM allowance
    WHERE family_id = ?
  `).get(familyId).total || 0;
  const allowanceProjected = (allowanceWeekly / 7) * Math.max(0, daysInMonth - elapsedDays);
  categoryTotals.allowance += allowanceProjected;

  const runRateExpense = (expense / elapsedDays) * daysInMonth;
  const projectedExpenses = runRateExpense + allowanceProjected;
  const projectedBalance = income - projectedExpenses;

  return {
    month: `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`,
    currency: 'usd',
    income,
    expenseToDate: expense,
    projectedExpenses,
    projectedBalance,
    categoryTotals,
    warnings: projectedBalance < 0 ? ['Projected balance is negative before month end.'] : [],
  };
}

function normalizeBudgetCategory(category) {
  const normalized = String(category || '').toLowerCase();
  if (normalized.includes('school')) return 'school';
  if (normalized.includes('med') || normalized.includes('health')) return 'medicine';
  if (normalized.includes('food') || normalized.includes('grocery')) return 'food';
  if (normalized.includes('transport') || normalized.includes('car') || normalized.includes('fuel')) return 'transport';
  if (normalized.includes('club') || normalized.includes('activ')) return 'activities';
  if (normalized.includes('sub')) return 'subscriptions';
  if (normalized.includes('allow')) return 'allowance';
  return FORECAST_CATEGORIES.includes(normalized) ? normalized : 'food';
}

function budgetSimulation({ familyId, body }) {
  const base = budgetForecast({ familyId });
  const childrenCount = db.prepare(`
    SELECT COUNT(*) as count
    FROM users
    WHERE family_id = ? AND role = 'Child'
  `).get(familyId).count || 0;

  const weeklyAllowance = Number(body.weeklyAllowancePerChild || body.weekly_allowance_per_child || 0);
  const weeksLeft = Math.max(0, (new Date(new Date().getFullYear(), new Date().getMonth() + 1, 1) - new Date()) / (7 * 24 * 60 * 60 * 1000));
  const allowanceDelta = weeklyAllowance > 0 ? weeklyAllowance * childrenCount * weeksLeft : 0;

  const changes = {
    allowance: allowanceDelta,
    food: percentDelta(base.categoryTotals.food, body.foodIncreasePercent || body.food_increase_percent),
    transport: percentDelta(base.categoryTotals.transport, body.transportCostIncreasePercent || body.transport_cost_increase_percent),
    school: percentDelta(base.categoryTotals.school, body.schoolExpenseIncreasePercent || body.school_expense_increase_percent),
  };
  const extraExpenses = Object.values(changes).reduce((sum, value) => sum + value, 0);
  const projectedBalance = base.projectedBalance - extraExpenses;

  return {
    ...base,
    simulation: {
      childrenCount,
      changes,
      extraExpenses,
      projectedBalance,
      canHandle: projectedBalance >= 0,
      warnings: projectedBalance < 0 ? ['This scenario would push the budget negative.'] : [],
    },
  };
}

function percentDelta(value, percent) {
  const parsed = Number(percent || 0);
  if (!Number.isFinite(parsed) || parsed <= 0) return 0;
  return Number(value || 0) * (parsed / 100);
}

function getChildLimits({ familyId, childId }) {
  const child = childInFamily(familyId, childId);
  if (!child) {
    const error = new Error('Child not found in current family.');
    error.statusCode = 404;
    throw error;
  }

  const limits = db.prepare(`
    SELECT *
    FROM allowance_limits
    WHERE family_id = ? AND child_id = ?
  `).get(familyId, childId);

  return limits || {
    family_id: familyId,
    child_id: childId,
    daily_limit: null,
    weekly_limit: null,
    monthly_limit: null,
    single_purchase_limit: null,
    blocked_categories: null,
    requires_parent_approval: 1,
    category_limits: '{}',
    warning_threshold_percent: 80,
  };
}

function updateChildLimits({ familyId, actor, childId, body }) {
  assertParent(actor);
  childInFamilyOrThrow(familyId, childId);
  const categoryLimits =
    body.category_limits !== undefined
      ? body.category_limits
      : body.categoryLimits;

  db.prepare(`
    INSERT INTO allowance_limits (
      family_id, child_id, daily_limit, weekly_limit, monthly_limit,
      single_purchase_limit, blocked_categories, requires_parent_approval,
      category_limits, warning_threshold_percent
    )
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ON CONFLICT(family_id, child_id) DO UPDATE SET
      daily_limit = excluded.daily_limit,
      weekly_limit = excluded.weekly_limit,
      monthly_limit = excluded.monthly_limit,
      single_purchase_limit = excluded.single_purchase_limit,
      blocked_categories = excluded.blocked_categories,
      requires_parent_approval = excluded.requires_parent_approval,
      category_limits = excluded.category_limits,
      warning_threshold_percent = excluded.warning_threshold_percent,
      updated_at = datetime('now')
  `).run(
    familyId,
    childId,
    nullableNumber(body.daily_limit ?? body.dailyLimit),
    nullableNumber(body.weekly_limit ?? body.weeklyLimit),
    nullableNumber(body.monthly_limit ?? body.monthlyLimit),
    nullableNumber(body.single_purchase_limit ?? body.singlePurchaseLimit),
    stringifyList(body.blocked_categories ?? body.blockedCategories),
    body.requires_parent_approval ?? body.requiresParentApproval ? 1 : 0,
    JSON.stringify(categoryLimits || {}),
    Number(body.warning_threshold_percent ?? body.warningThresholdPercent ?? 80)
  );

  auditService.logAction({
    familyId,
    actor,
    action: 'child_limits.updated',
    entityType: 'allowance_limits',
    entityId: childId,
    metadata: body,
  });

  return getChildLimits({ familyId, childId });
}

function childInFamilyOrThrow(familyId, childId) {
  const child = childInFamily(familyId, childId);
  if (!child) {
    const error = new Error('Child not found in current family.');
    error.statusCode = 404;
    throw error;
  }
  return child;
}

function nullableNumber(value) {
  if (value === undefined || value === null || value === '') return null;
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
}

function stringifyList(value) {
  if (value === undefined || value === null) return null;
  return Array.isArray(value) ? JSON.stringify(value) : String(value);
}

module.exports = {
  amountToCents,
  approveAllowancePayout,
  approveChoreReward,
  budgetForecast,
  budgetSimulation,
  createCardSetupIntent,
  createWalletPaymentIntent,
  getChildLimits,
  listSavedCards,
  processStripeEvent,
  updateChildLimits,
  walletBalance,
  walletTransactions,
};
