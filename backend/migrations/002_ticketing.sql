-- Ticketing MVP schema extension. Safe to run more than once.
CREATE TABLE IF NOT EXISTS event_sessions (
  id BIGSERIAL PRIMARY KEY,
  event_id BIGINT NOT NULL REFERENCES events(id) ON DELETE CASCADE,
  title VARCHAR(180) NOT NULL DEFAULT '',
  starts_at TIMESTAMPTZ NOT NULL,
  ends_at TIMESTAMPTZ,
  ticket_mode VARCHAR(30) NOT NULL DEFAULT 'both' CHECK (ticket_mode IN ('assigned_seat','tiered','both')),
  status VARCHAR(20) NOT NULL DEFAULT 'on_sale' CHECK (status IN ('draft','on_sale','sold_out','cancelled','ended')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS event_sessions_event_idx ON event_sessions(event_id, starts_at);

CREATE TABLE IF NOT EXISTS ticket_tiers (
  id BIGSERIAL PRIMARY KEY,
  session_id BIGINT NOT NULL REFERENCES event_sessions(id) ON DELETE CASCADE,
  name VARCHAR(80) NOT NULL,
  description VARCHAR(500) NOT NULL DEFAULT '',
  price NUMERIC(10,2) NOT NULL CHECK (price >= 0),
  total_quantity INTEGER NOT NULL CHECK (total_quantity >= 0),
  sold_quantity INTEGER NOT NULL DEFAULT 0 CHECK (sold_quantity >= 0),
  per_order_limit INTEGER NOT NULL DEFAULT 6 CHECK (per_order_limit > 0),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CHECK (sold_quantity <= total_quantity)
);
ALTER TABLE ticket_tiers ADD COLUMN IF NOT EXISTS reserved_quantity INTEGER NOT NULL DEFAULT 0 CHECK (reserved_quantity >= 0);
CREATE INDEX IF NOT EXISTS ticket_tiers_session_idx ON ticket_tiers(session_id, active, sort_order);

CREATE TABLE IF NOT EXISTS seats (
  id BIGSERIAL PRIMARY KEY,
  session_id BIGINT NOT NULL REFERENCES event_sessions(id) ON DELETE CASCADE,
  section_name VARCHAR(80) NOT NULL DEFAULT '默认区域',
  row_label VARCHAR(20) NOT NULL,
  seat_number VARCHAR(20) NOT NULL,
  seat_code VARCHAR(50) NOT NULL,
  price NUMERIC(10,2) NOT NULL CHECK (price >= 0),
  status VARCHAR(20) NOT NULL DEFAULT 'available' CHECK (status IN ('available','held','sold','blocked')),
  hold_expires_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(session_id, seat_code)
);
CREATE INDEX IF NOT EXISTS seats_session_status_idx ON seats(session_id, status);

CREATE TABLE IF NOT EXISTS customers (
  id BIGSERIAL PRIMARY KEY,
  phone VARCHAR(30) UNIQUE,
  display_name VARCHAR(100) NOT NULL DEFAULT '',
  wechat_openid VARCHAR(160) UNIQUE,
  wechat_unionid VARCHAR(160),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS orders (
  id BIGSERIAL PRIMARY KEY,
  order_no VARCHAR(40) UNIQUE NOT NULL,
  customer_id BIGINT REFERENCES customers(id),
  session_id BIGINT REFERENCES event_sessions(id),
  contact_name VARCHAR(100) NOT NULL,
  phone VARCHAR(30) NOT NULL,
  purchase_mode VARCHAR(30) NOT NULL CHECK (purchase_mode IN ('assigned_seat','tiered')),
  status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','paid','cancelled','refunded','expired')),
  total_amount NUMERIC(10,2) NOT NULL CHECK (total_amount >= 0),
  expires_at TIMESTAMPTZ,
  paid_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS orders_status_created_idx ON orders(status, created_at DESC);
CREATE INDEX IF NOT EXISTS orders_phone_idx ON orders(phone);

CREATE TABLE IF NOT EXISTS order_items (
  id BIGSERIAL PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  tier_id BIGINT REFERENCES ticket_tiers(id),
  seat_id BIGINT REFERENCES seats(id),
  item_name VARCHAR(100) NOT NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  unit_price NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
  CHECK ((tier_id IS NOT NULL)::int + (seat_id IS NOT NULL)::int = 1)
);
CREATE INDEX IF NOT EXISTS order_items_order_idx ON order_items(order_id);

CREATE TABLE IF NOT EXISTS tickets (
  id BIGSERIAL PRIMARY KEY,
  order_item_id BIGINT NOT NULL REFERENCES order_items(id) ON DELETE CASCADE,
  ticket_no VARCHAR(50) UNIQUE NOT NULL,
  qr_token VARCHAR(100) UNIQUE NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'valid' CHECK (status IN ('valid','used','refunded','cancelled')),
  checked_in_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS tickets_qr_token_idx ON tickets(qr_token);

CREATE TABLE IF NOT EXISTS payment_transactions (
  id BIGSERIAL PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES orders(id),
  channel VARCHAR(30) NOT NULL,
  transaction_no VARCHAR(100),
  status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','success','failed','refunded')),
  amount NUMERIC(10,2) NOT NULL,
  provider_payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS payment_transactions_order_idx ON payment_transactions(order_id);

CREATE TABLE IF NOT EXISTS checkin_logs (
  id BIGSERIAL PRIMARY KEY,
  ticket_id BIGINT NOT NULL REFERENCES tickets(id),
  operator VARCHAR(80) NOT NULL DEFAULT 'admin',
  result VARCHAR(20) NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE course_bookings ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
