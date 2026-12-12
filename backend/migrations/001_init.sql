CREATE TABLE IF NOT EXISTS events (
  id BIGSERIAL PRIMARY KEY,
  title VARCHAR(180) NOT NULL,
  category VARCHAR(80) NOT NULL DEFAULT '音乐会',
  description TEXT NOT NULL DEFAULT '',
  venue VARCHAR(180) NOT NULL DEFAULT '莱茵艺术厅',
  starts_at TIMESTAMPTZ NOT NULL,
  base_price NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (base_price >= 0),
  ticket_mode VARCHAR(30) NOT NULL DEFAULT 'both' CHECK (ticket_mode IN ('assigned_seat','tiered','both')),
  status VARCHAR(20) NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','preparing','on_sale','sold_out','ended')),
  poster_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS events_public_listing_idx ON events(status, starts_at);

CREATE TABLE IF NOT EXISTS courses (
  id BIGSERIAL PRIMARY KEY,
  title VARCHAR(180) NOT NULL,
  category VARCHAR(80) NOT NULL DEFAULT '器乐课程',
  description TEXT NOT NULL DEFAULT '',
  price_label VARCHAR(100) NOT NULL DEFAULT '咨询报价',
  status VARCHAR(20) NOT NULL DEFAULT 'enrolling' CHECK (status IN ('enrolling','closed','ended')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS admin_users (
  id BIGSERIAL PRIMARY KEY,
  username VARCHAR(80) UNIQUE NOT NULL,
  password_hash TEXT NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS course_bookings (
  id BIGSERIAL PRIMARY KEY,
  course_id BIGINT NOT NULL REFERENCES courses(id),
  contact_name VARCHAR(100) NOT NULL,
  phone VARCHAR(30) NOT NULL,
  note TEXT NOT NULL DEFAULT '',
  status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','contacted','cancelled')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
