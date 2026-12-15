-- Null for clients prior to v0.3. Retries must not lock inventory twice.
ALTER TABLE ticket_orders ADD COLUMN IF NOT EXISTS request_id VARCHAR(64);
ALTER TABLE ticket_orders ADD COLUMN IF NOT EXISTS request_hash CHAR(64);
CREATE UNIQUE INDEX IF NOT EXISTS ticket_order_request_idx
  ON ticket_orders(user_id,request_id) WHERE request_id IS NOT NULL;
