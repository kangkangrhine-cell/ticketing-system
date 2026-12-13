-- Rhine ticketing foundation. Existing event/course/admin tables remain unchanged.
CREATE TABLE IF NOT EXISTS app_users (
  id BIGSERIAL PRIMARY KEY,
  phone VARCHAR(20) NOT NULL UNIQUE,
  display_name VARCHAR(100),
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS sms_login_codes (
  id BIGSERIAL PRIMARY KEY,
  phone VARCHAR(20) NOT NULL,
  code_hash TEXT NOT NULL,
  expires_at TIMESTAMPTZ NOT NULL,
  consumed_at TIMESTAMPTZ,
  attempts INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS sms_login_codes_phone_created_idx ON sms_login_codes(phone, created_at DESC);

CREATE TABLE IF NOT EXISTS event_ticket_types (
  id BIGSERIAL PRIMARY KEY,
  event_id BIGINT NOT NULL REFERENCES events(id) ON DELETE CASCADE,
  name VARCHAR(100) NOT NULL,
  price NUMERIC(10,2) NOT NULL CHECK (price >= 0),
  capacity INTEGER NOT NULL CHECK (capacity >= 0),
  sold_count INTEGER NOT NULL DEFAULT 0 CHECK (sold_count >= 0),
  held_count INTEGER NOT NULL DEFAULT 0 CHECK (held_count >= 0),
  sale_enabled BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(event_id, name),
  CHECK (sold_count + held_count <= capacity)
);
CREATE INDEX IF NOT EXISTS event_ticket_types_event_idx ON event_ticket_types(event_id);

-- Seat records are created later from the venue's confirmed seating plan.
CREATE TABLE IF NOT EXISTS event_seats (
  id BIGSERIAL PRIMARY KEY,
  event_id BIGINT NOT NULL REFERENCES events(id) ON DELETE CASCADE,
  section_name VARCHAR(80) NOT NULL,
  row_label VARCHAR(20) NOT NULL,
  seat_label VARCHAR(20) NOT NULL,
  seat_code VARCHAR(50) NOT NULL,
  price NUMERIC(10,2) NOT NULL CHECK (price >= 0),
  status VARCHAR(20) NOT NULL DEFAULT 'available' CHECK (status IN ('available','held','sold','blocked')),
  hold_order_id BIGINT,
  hold_expires_at TIMESTAMPTZ,
  UNIQUE(event_id, seat_code)
);
CREATE INDEX IF NOT EXISTS event_seats_event_status_idx ON event_seats(event_id, status);

CREATE TABLE IF NOT EXISTS ticket_orders (
  id BIGSERIAL PRIMARY KEY,
  order_no VARCHAR(40) NOT NULL UNIQUE,
  user_id BIGINT NOT NULL REFERENCES app_users(id),
  event_id BIGINT NOT NULL REFERENCES events(id),
  status VARCHAR(24) NOT NULL DEFAULT 'pending_payment'
    CHECK (status IN ('pending_payment','paid','cancelled','refunding','refunded','expired')),
  total_amount NUMERIC(10,2) NOT NULL CHECK (total_amount >= 0),
  expires_at TIMESTAMPTZ NOT NULL,
  paid_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS ticket_orders_user_created_idx ON ticket_orders(user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS ticket_orders_expiry_idx ON ticket_orders(status, expires_at);
ALTER TABLE event_seats DROP CONSTRAINT IF EXISTS event_seats_hold_order_id_fkey;
ALTER TABLE event_seats ADD CONSTRAINT event_seats_hold_order_id_fkey
  FOREIGN KEY (hold_order_id) REFERENCES ticket_orders(id) ON DELETE SET NULL;

CREATE TABLE IF NOT EXISTS ticket_order_items (
  id BIGSERIAL PRIMARY KEY,
  order_id BIGINT NOT NULL REFERENCES ticket_orders(id) ON DELETE CASCADE,
  ticket_type_id BIGINT REFERENCES event_ticket_types(id),
  seat_id BIGINT REFERENCES event_seats(id),
  item_name VARCHAR(100) NOT NULL,
  unit_price NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
  quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity > 0),
  CHECK ((seat_id IS NULL) OR (quantity = 1))
);
CREATE INDEX IF NOT EXISTS ticket_order_items_order_idx ON ticket_order_items(order_id);

CREATE TABLE IF NOT EXISTS issued_tickets (
  id BIGSERIAL PRIMARY KEY,
  order_item_id BIGINT NOT NULL REFERENCES ticket_order_items(id) ON DELETE CASCADE,
  ticket_code VARCHAR(64) NOT NULL UNIQUE,
  status VARCHAR(20) NOT NULL DEFAULT 'valid' CHECK (status IN ('valid','used','void')),
  used_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
