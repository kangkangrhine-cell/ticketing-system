-- Persist one payment attempt per provider and ticket order.
CREATE TABLE IF NOT EXISTS payment_attempts (
  id BIGSERIAL PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES ticket_orders(id) ON DELETE CASCADE,
  provider VARCHAR(20) NOT NULL CHECK (provider IN ('wechat','alipay')),
  provider_trade_no VARCHAR(160),
  qr_code_url TEXT NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'created' CHECK (status IN ('created','paid','closed','failed')),
  expires_at TIMESTAMPTZ NOT NULL,
  raw_response JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(order_id, provider)
);
CREATE INDEX IF NOT EXISTS payment_attempts_provider_trade_idx ON payment_attempts(provider, provider_trade_no);
