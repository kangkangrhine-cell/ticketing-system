-- Link course bookings to the authenticated app member and support member profiles.
ALTER TABLE app_users ADD COLUMN IF NOT EXISTS display_name VARCHAR(100);
ALTER TABLE course_bookings ADD COLUMN IF NOT EXISTS user_id BIGINT REFERENCES app_users(id) ON DELETE SET NULL;
CREATE INDEX IF NOT EXISTS course_bookings_user_created_idx ON course_bookings(user_id, created_at DESC);
