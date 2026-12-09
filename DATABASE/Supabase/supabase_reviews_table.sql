-- ============================================================
-- Smart Laundry Management — Staff Reviews Table
-- Run this SQL in Supabase Dashboard → SQL Editor
-- ============================================================

CREATE TABLE IF NOT EXISTS reviews (
  review_id TEXT PRIMARY KEY,
  order_id TEXT UNIQUE NOT NULL,         -- Enforces one review per wash/order
  user_id TEXT NOT NULL,                 -- Customer who placed the order
  staff_id TEXT NOT NULL,                -- Staff member who completed the wash
  rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
  comment TEXT NOT NULL,
  created_at BIGINT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_reviews_order_id ON reviews(order_id);
CREATE INDEX IF NOT EXISTS idx_reviews_staff_id ON reviews(staff_id);

ALTER TABLE reviews ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Service role full access" ON reviews
  FOR ALL
  USING (auth.role() = 'service_role')
  WITH CHECK (auth.role() = 'service_role');
