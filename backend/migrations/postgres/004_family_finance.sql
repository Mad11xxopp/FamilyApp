CREATE TABLE IF NOT EXISTS family_balance (
  id BIGSERIAL PRIMARY KEY,
  family_id BIGINT NOT NULL UNIQUE REFERENCES families(id) ON DELETE CASCADE,
  amount NUMERIC(12,2) NOT NULL DEFAULT 0,
  currency TEXT NOT NULL DEFAULT 'KZT',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS balance_transactions (
  id BIGSERIAL PRIMARY KEY,
  family_id BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  actor_id BIGINT REFERENCES users(id) ON DELETE SET NULL,
  type TEXT NOT NULL CHECK (type IN ('set','increase','decrease','allowance_payment')),
  amount NUMERIC(12,2) NOT NULL,
  balance_after NUMERIC(12,2) NOT NULL,
  description TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS expenses (
  id BIGSERIAL PRIMARY KEY,
  family_id BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  user_id BIGINT REFERENCES users(id) ON DELETE SET NULL,
  title TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'other'
    CHECK (category IN ('school','medicine','food','transport','activities/clubs','other')),
  amount NUMERIC(12,2) NOT NULL CHECK (amount >= 0),
  date TIMESTAMPTZ NOT NULL DEFAULT now(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS child_limits (
  id BIGSERIAL PRIMARY KEY,
  family_id BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  child_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  monthly_limit NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (monthly_limit >= 0),
  used_amount NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (used_amount >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(family_id, child_id)
);

CREATE INDEX IF NOT EXISTS idx_family_balance_family ON family_balance(family_id);
CREATE INDEX IF NOT EXISTS idx_balance_transactions_family ON balance_transactions(family_id, created_at);
CREATE INDEX IF NOT EXISTS idx_expenses_family ON expenses(family_id, date);
CREATE INDEX IF NOT EXISTS idx_child_limits_family ON child_limits(family_id, child_id);
