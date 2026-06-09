const db = require('../database/db');
const auditService = require('./audit-service');

const CATEGORIES = ['school', 'medicine', 'food', 'transport', 'activities/clubs', 'other'];

function assertParent(actor) {
  if (!actor || !['Admin', 'Parent'].includes(actor.role)) {
    const error = new Error('Only parent/admin can edit family finance.');
    error.statusCode = 403;
    throw error;
  }
}

function amount(value, field = 'amount', { allowZero = false } = {}) {
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed < 0 || (!allowZero && parsed === 0)) {
    const error = new Error(
      allowZero ? `${field} cannot be negative.` : `${field} must be greater than zero.`
    );
    error.statusCode = 400;
    throw error;
  }
  return parsed;
}

function normalizeCategory(category) {
  const normalized = String(category || 'other').trim().toLowerCase();
  return CATEGORIES.includes(normalized) ? normalized : 'other';
}

function currentBalance(familyId) {
  return db.prepare('SELECT * FROM family_balance WHERE family_id = ?').get(familyId) || null;
}

function recordBalanceTransaction({ familyId, actor, type, amount, balanceAfter, description }) {
  db.prepare(`
    INSERT INTO balance_transactions
      (family_id, actor_id, type, amount, balance_after, description)
    VALUES (?, ?, ?, ?, ?, ?)
  `).run(familyId, actor?.id || null, type, amount, balanceAfter, description || null);
}

const setBalanceTx = db.transaction(({ familyId, actor, nextAmount, description }) => {
  const existing = currentBalance(familyId);
  const previous = Number(existing?.amount || 0);
  db.prepare(`
    INSERT INTO family_balance (family_id, amount, currency)
    VALUES (?, ?, 'KZT')
    ON CONFLICT(family_id) DO UPDATE SET
      amount = excluded.amount,
      updated_at = datetime('now')
  `).run(familyId, nextAmount);

  recordBalanceTransaction({
    familyId,
    actor,
    type: 'set',
    amount: nextAmount - previous,
    balanceAfter: nextAmount,
    description: description || 'Family budget set',
  });
  return currentBalance(familyId);
});

const adjustBalanceTx = db.transaction(({ familyId, actor, delta, type, description }) => {
  const existing = currentBalance(familyId);
  const previous = Number(existing?.amount || 0);
  const nextAmount = previous + delta;
  if (nextAmount < 0) {
    const error = new Error('Family budget is not enough for this payment.');
    error.statusCode = 400;
    throw error;
  }

  db.prepare(`
    INSERT INTO family_balance (family_id, amount, currency)
    VALUES (?, ?, 'KZT')
    ON CONFLICT(family_id) DO UPDATE SET
      amount = excluded.amount,
      updated_at = datetime('now')
  `).run(familyId, nextAmount);

  recordBalanceTransaction({
    familyId,
    actor,
    type,
    amount: delta,
    balanceAfter: nextAmount,
    description,
  });
  return currentBalance(familyId);
});

function setBalance({ familyId, actor, body }) {
  assertParent(actor);
  const nextAmount = amount(body.amount, 'amount', { allowZero: true });
  const balance = setBalanceTx({
    familyId,
    actor,
    nextAmount,
    description: body.description,
  });
  auditService.logAction({
    familyId,
    actor,
    action: 'finance.balance_set',
    entityType: 'family_balance',
    entityId: balance.id,
    metadata: { amount: nextAmount },
  });
  return balance;
}

function patchBalance({ familyId, actor, body }) {
  assertParent(actor);
  const operation = body.operation || body.type || 'increase';
  const value = amount(body.amount, 'amount');
  const delta = operation === 'decrease' ? -value : value;
  const balance = adjustBalanceTx({
    familyId,
    actor,
    delta,
    type: operation === 'decrease' ? 'decrease' : 'increase',
    description: body.description || (operation === 'decrease' ? 'Family money decreased' : 'Family money added'),
  });
  auditService.logAction({
    familyId,
    actor,
    action: 'finance.balance_updated',
    entityType: 'family_balance',
    entityId: balance.id,
    metadata: { operation, amount: value },
  });
  return balance;
}

function addExpense({ familyId, actor, body }) {
  assertParent(actor);
  const value = amount(body.amount, 'amount');
  const title = String(body.title || body.name || normalizeCategory(body.category)).trim();
  const category = normalizeCategory(body.category);
  const result = db.prepare(`
    INSERT INTO expenses (family_id, user_id, title, category, amount, date)
    VALUES (?, ?, ?, ?, ?, ?)
  `).run(familyId, actor.id, title, category, value, body.date || new Date().toISOString());
  const expense = db.prepare('SELECT * FROM expenses WHERE id = ?').get(result.lastInsertRowid);
  auditService.logAction({
    familyId,
    actor,
    action: 'finance.expense_created',
    entityType: 'expense',
    entityId: expense.id,
    metadata: { title, category, amount: value },
  });
  return expense;
}

function expenses({ familyId }) {
  return db.prepare(`
    SELECT * FROM expenses
    WHERE family_id = ?
    ORDER BY date DESC
  `).all(familyId);
}

function setChildLimit({ familyId, actor, body }) {
  assertParent(actor);
  const childId = Number(body.child_id || body.childId);
  if (!childId) {
    const error = new Error('child_id is required.');
    error.statusCode = 400;
    throw error;
  }
  const child = db.prepare(`
    SELECT * FROM users
    WHERE id = ? AND family_id = ? AND role = 'Child'
  `).get(childId, familyId);
  if (!child) {
    const error = new Error('Child not found in current family.');
    error.statusCode = 404;
    throw error;
  }
  const limit = amount(body.monthly_limit ?? body.monthlyLimit ?? body.amount, 'monthly_limit', { allowZero: true });
  db.prepare(`
    INSERT INTO child_limits (family_id, child_id, monthly_limit)
    VALUES (?, ?, ?)
    ON CONFLICT(family_id, child_id) DO UPDATE SET
      monthly_limit = excluded.monthly_limit,
      updated_at = datetime('now')
  `).run(familyId, childId, limit);
  return db.prepare('SELECT * FROM child_limits WHERE family_id = ? AND child_id = ?').get(familyId, childId);
}

function allowanceCalculate({ familyId, body }) {
  const amountPerChild = amount(body.amount_per_child ?? body.amountPerChild, 'amount_per_child', { allowZero: true });
  const childCount = Number(body.child_count ?? body.childCount ?? db.prepare(`
    SELECT COUNT(*) as count FROM users WHERE family_id = ? AND role = 'Child'
  `).get(familyId).count);
  if (!Number.isInteger(childCount) || childCount < 0) {
    const error = new Error('child_count cannot be negative.');
    error.statusCode = 400;
    throw error;
  }
  const totalAllowanceCost = amountPerChild * childCount;
  const balance = Number(currentBalance(familyId)?.amount || 0);
  const remainingFamilyBalance = balance - totalAllowanceCost;
  return {
    amountPerChild,
    childCount,
    totalAllowanceCost,
    remainingFamilyBalance,
    canAfford: remainingFamilyBalance >= 0,
    warningMessage: remainingFamilyBalance >= 0
      ? 'Family budget can handle this allowance.'
      : 'Family budget is not enough for this allowance.',
  };
}

function ensureAllowance({ familyId, actor, childId }) {
  let row = db.prepare('SELECT * FROM allowance WHERE family_id = ? AND child_id = ?').get(familyId, childId);
  if (row) return row;
  const result = db.prepare(`
    INSERT INTO allowance (family_id, child_id, parent_id, weekly_amount, current_balance)
    VALUES (?, ?, ?, 0, 0)
  `).run(familyId, childId, actor.id);
  return db.prepare('SELECT * FROM allowance WHERE id = ?').get(result.lastInsertRowid);
}

const allowancePayTx = db.transaction(({ familyId, actor, childId, paymentAmount, description, choreId }) => {
  const child = db.prepare(`
    SELECT * FROM users
    WHERE id = ? AND family_id = ? AND role = 'Child'
  `).get(childId, familyId);
  if (!child) {
    const error = new Error('Child not found in current family.');
    error.statusCode = 404;
    throw error;
  }

  adjustBalanceTx({
    familyId,
    actor,
    delta: -paymentAmount,
    type: 'allowance_payment',
    description: description || 'Parent-approved allowance',
  });

  const allowance = ensureAllowance({ familyId, actor, childId });
  db.prepare(`
    UPDATE allowance
    SET current_balance = current_balance + ?,
        month_earned = month_earned + ?,
        updated_at = datetime('now')
    WHERE id = ? AND family_id = ?
  `).run(paymentAmount, paymentAmount, allowance.id, familyId);

  const tx = db.prepare(`
    INSERT INTO allowance_transactions
      (family_id, allowance_id, type, amount, description, chore_id, transaction_date)
    VALUES (?, ?, ?, ?, ?, ?, ?)
  `).run(
    familyId,
    allowance.id,
    choreId ? 'chore_completion' : 'credit',
    paymentAmount,
    description || 'Parent-approved allowance',
    choreId || null,
    new Date().toISOString()
  );

  return { allowanceId: allowance.id, allowanceTransactionId: tx.lastInsertRowid };
});

function allowancePay({ familyId, actor, body }) {
  assertParent(actor);
  const childId = Number(body.child_id || body.childId);
  if (!childId) {
    const error = new Error('child_id is required.');
    error.statusCode = 400;
    throw error;
  }
  const paymentAmount = amount(body.amount, 'amount');
  return allowancePayTx({
    familyId,
    actor,
    childId,
    paymentAmount,
    description: body.description,
    choreId: body.chore_id || body.choreId,
  });
}

function forecast({ familyId }) {
  const balance = Number(currentBalance(familyId)?.amount || 0);
  const plannedExpenses = db.prepare(`
    SELECT COALESCE(SUM(amount), 0) as total
    FROM expenses
    WHERE family_id = ?
  `).get(familyId).total || 0;
  const allowances = db.prepare(`
    SELECT COALESCE(SUM(weekly_amount), 0) as total
    FROM allowance
    WHERE family_id = ?
  `).get(familyId).total || 0;
  const recurringExpenses = db.prepare(`
    SELECT COALESCE(SUM(amount), 0) as total
    FROM expenses
    WHERE family_id = ? AND category = 'other'
  `).get(familyId).total || 0;
  const projectedBalance = balance - plannedExpenses - allowances - recurringExpenses;
  const status = projectedBalance < 0
    ? 'Budget will not be enough'
    : projectedBalance < balance * 0.15
      ? 'Budget is at risk'
      : 'Budget is safe';
  return { currentBalance: balance, plannedExpenses, allowances, recurringExpenses, projectedBalance, status };
}

function childLimits({ familyId, actor }) {
  const childFilter = actor?.role === 'Child' ? 'AND u.id = ?' : '';
  const params = actor?.role === 'Child' ? [familyId, actor.id] : [familyId];
  return db.prepare(`
    SELECT
      u.id as child_id,
      u.name as child_name,
      COALESCE(cl.monthly_limit, 0) as monthly_limit,
      COALESCE(cl.used_amount, a.month_spent, 0) as used_amount
    FROM users u
    LEFT JOIN child_limits cl ON cl.family_id = u.family_id AND cl.child_id = u.id
    LEFT JOIN allowance a ON a.family_id = u.family_id AND a.child_id = u.id
    WHERE u.family_id = ? AND u.role = 'Child'
      ${childFilter}
    ORDER BY u.name
  `).all(...params);
}

function summary({ familyId, actor }) {
  if (actor?.role === 'Child') {
    return {
      balance: null,
      forecast: {
        currentBalance: 0,
        plannedExpenses: 0,
        allowances: 0,
        recurringExpenses: 0,
        projectedBalance: 0,
        status: 'Budget is safe',
      },
      expenses: [],
      childLimits: childLimits({ familyId, actor }),
      transactions: [],
    };
  }

  return {
    balance: currentBalance(familyId),
    forecast: forecast({ familyId }),
    expenses: expenses({ familyId }),
    childLimits: childLimits({ familyId, actor }),
    transactions: db.prepare(`
      SELECT * FROM balance_transactions
      WHERE family_id = ?
      ORDER BY created_at DESC
      LIMIT 20
    `).all(familyId),
  };
}

module.exports = {
  allowanceCalculate,
  allowancePay,
  expenses,
  addExpense,
  patchBalance,
  setBalance,
  setChildLimit,
  summary,
};
