-- Payment callback idempotency ledger. Provider credentials stay in environment variables.
CREATE TABLE IF NOT EXISTS payment_events (
  id BIGSERIAL PRIMARY KEY,
  provider VARCHAR(40) NOT NULL,
  provider_transaction_id VARCHAR(160) NOT NULL,
  order_id BIGINT NOT NULL REFERENCES ticket_orders(id),
  amount NUMERIC(10,2) NOT NULL CHECK (amount >= 0),
  payload_hash CHAR(64) NOT NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(provider, provider_transaction_id)
);
CREATE INDEX IF NOT EXISTS payment_events_order_idx ON payment_events(order_id);
