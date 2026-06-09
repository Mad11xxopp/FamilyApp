BEGIN;

CREATE TABLE IF NOT EXISTS family_wallets (
  id                 BIGSERIAL PRIMARY KEY,
  family_id          BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  currency           TEXT NOT NULL DEFAULT 'usd',
  balance_cents      BIGINT NOT NULL DEFAULT 0,
  pending_cents      BIGINT NOT NULL DEFAULT 0,
  stripe_customer_id TEXT,
  mode               TEXT NOT NULL DEFAULT 'test' CHECK (mode IN ('test', 'live')),
  created_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at         TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(family_id, currency)
);

CREATE TABLE IF NOT EXISTS payment_intents (
  id                       BIGSERIAL PRIMARY KEY,
  family_id                BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  wallet_id                BIGINT NOT NULL REFERENCES family_wallets(id) ON DELETE CASCADE,
  created_by               BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  stripe_payment_intent_id  TEXT UNIQUE NOT NULL,
  client_secret            TEXT,
  amount_cents             BIGINT NOT NULL CHECK (amount_cents > 0),
  currency                 TEXT NOT NULL DEFAULT 'usd',
  status                   TEXT NOT NULL,
  mode                     TEXT NOT NULL DEFAULT 'test' CHECK (mode IN ('test', 'live')),
  idempotency_key          TEXT,
  metadata                 JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(family_id, idempotency_key)
);

CREATE TABLE IF NOT EXISTS wallet_transactions (
  id                       BIGSERIAL PRIMARY KEY,
  family_id                BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  wallet_id                BIGINT NOT NULL REFERENCES family_wallets(id) ON DELETE CASCADE,
  actor_id                 BIGINT REFERENCES users(id) ON DELETE SET NULL,
  child_id                 BIGINT REFERENCES users(id) ON DELETE SET NULL,
  type                     TEXT NOT NULL,
  amount_cents             BIGINT NOT NULL,
  currency                 TEXT NOT NULL DEFAULT 'usd',
  status                   TEXT NOT NULL DEFAULT 'posted',
  description              TEXT,
  source_module            TEXT,
  source_id                TEXT,
  stripe_payment_intent_id  TEXT,
  stripe_charge_id          TEXT,
  stripe_refund_id          TEXT,
  idempotency_key          TEXT,
  metadata                 JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at               TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS stripe_webhook_events (
  id           BIGSERIAL PRIMARY KEY,
  event_id     TEXT UNIQUE NOT NULL,
  type         TEXT NOT NULL,
  livemode     BOOLEAN NOT NULL DEFAULT false,
  payload      JSONB NOT NULL DEFAULT '{}'::jsonb,
  processed_at TIMESTAMPTZ,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS card_setup_intents (
  id                      BIGSERIAL PRIMARY KEY,
  family_id               BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  wallet_id               BIGINT NOT NULL REFERENCES family_wallets(id) ON DELETE CASCADE,
  created_by              BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  stripe_setup_intent_id   TEXT UNIQUE NOT NULL,
  client_secret           TEXT,
  status                  TEXT NOT NULL DEFAULT 'requires_payment_method',
  mode                    TEXT NOT NULL DEFAULT 'test' CHECK (mode IN ('test', 'live')),
  idempotency_key         TEXT,
  metadata                JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE(family_id, idempotency_key)
);

CREATE TABLE IF NOT EXISTS saved_payment_methods (
  id                       BIGSERIAL PRIMARY KEY,
  family_id                BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  wallet_id                BIGINT NOT NULL REFERENCES family_wallets(id) ON DELETE CASCADE,
  created_by               BIGINT REFERENCES users(id) ON DELETE SET NULL,
  stripe_customer_id       TEXT NOT NULL,
  stripe_payment_method_id TEXT UNIQUE NOT NULL,
  brand                    TEXT,
  last4                    TEXT,
  exp_month                INTEGER,
  exp_year                 INTEGER,
  country                  TEXT,
  funding                  TEXT,
  mode                     TEXT NOT NULL DEFAULT 'test' CHECK (mode IN ('test', 'live')),
  is_default               BOOLEAN NOT NULL DEFAULT false,
  created_at               TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at               TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS child_spending_requests (
  id              BIGSERIAL PRIMARY KEY,
  family_id       BIGINT NOT NULL REFERENCES families(id) ON DELETE CASCADE,
  child_id        BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  requested_by    BIGINT REFERENCES users(id) ON DELETE SET NULL,
  approved_by     BIGINT REFERENCES users(id) ON DELETE SET NULL,
  amount_cents    BIGINT NOT NULL CHECK (amount_cents > 0),
  currency        TEXT NOT NULL DEFAULT 'usd',
  category        TEXT,
  description     TEXT,
  status          TEXT NOT NULL DEFAULT 'pending'
                  CHECK (status IN ('pending','approved','rejected','cancelled')),
  decided_at      TIMESTAMPTZ,
  created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE allowance_limits
  ADD COLUMN IF NOT EXISTS category_limits JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS warning_threshold_percent INTEGER NOT NULL DEFAULT 80;

CREATE INDEX IF NOT EXISTS idx_family_wallets_family
  ON family_wallets(family_id, currency);
CREATE INDEX IF NOT EXISTS idx_payment_intents_family
  ON payment_intents(family_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_wallet_transactions_family
  ON wallet_transactions(family_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_wallet_transactions_child
  ON wallet_transactions(family_id, child_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_card_setup_intents_family
  ON card_setup_intents(family_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_saved_payment_methods_family
  ON saved_payment_methods(family_id, wallet_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_wallet_transactions_payment_intent
  ON wallet_transactions(stripe_payment_intent_id)
  WHERE stripe_payment_intent_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_wallet_transactions_refund
  ON wallet_transactions(stripe_refund_id)
  WHERE stripe_refund_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_wallet_transactions_idempotency
  ON wallet_transactions(family_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_child_spending_requests_family
  ON child_spending_requests(family_id, child_id, status);

COMMIT;
