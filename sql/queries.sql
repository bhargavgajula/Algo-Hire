-- =============================================================================
-- Algohire QA Engineer Take-Home Assessment - Part 5: SQL Data Verification
-- Engine: PostgreSQL 16 (verified on dbfiddle.uk)
-- Reference "now": 2026-03-01 00:00
-- =============================================================================

-- -----------------------------------------------------------------------------
-- SECTION 1: REQUIRED QUERIES
-- -----------------------------------------------------------------------------

-- Q1: Lists every room with its confirmed booking count and total booked value, using LEFT JOIN and COALESCE so rooms with zero confirmed bookings show 0.
SELECT r.id,
       r.room_number,
       r.room_type,
       COUNT(b.id) AS confirmed_bookings,
       COALESCE(SUM(b.totalprice), 0) AS total_booked_value
FROM rooms r
LEFT JOIN bookings b
  ON r.id = b.room_id
 AND LOWER(b.status) = 'confirmed'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- Q2: Finds guests who have more than one booking using GROUP BY and HAVING COUNT(*) > 1.
SELECT g.id,
       g.firstname,
       g.lastname,
       g.email,
       COUNT(b.id) AS booking_count
FROM guests g
JOIN bookings b ON g.id = b.guest_id
GROUP BY g.id, g.firstname, g.lastname, g.email
HAVING COUNT(b.id) > 1
ORDER BY booking_count DESC, g.id;

-- Q3: Finds rooms free for every night from 2026-03-12 to the morning of 2026-03-14 (checkout on 2026-03-12 frees the room via strict inequality).
SELECT r.id,
       r.room_number,
       r.room_type
FROM rooms r
WHERE NOT EXISTS (
    SELECT 1
    FROM bookings b
    WHERE b.room_id = r.id
      AND LOWER(b.status) = 'confirmed'
      AND b.checkin < DATE '2026-03-14'
      AND b.checkout > DATE '2026-03-12'
)
ORDER BY r.id;

-- Q4: Calculates total confirmed nights booked per room in March 2026 by clamping stay dates to [2026-03-01, 2026-04-01] and guarding invalid negative spans with GREATEST(0, ...).
SELECT r.id,
       r.room_number,
       r.room_type,
       COALESCE(SUM(
           GREATEST(0, LEAST(b.checkout, DATE '2026-04-01') - GREATEST(b.checkin, DATE '2026-03-01'))
       ), 0) AS march_nights_booked
FROM rooms r
LEFT JOIN bookings b
  ON r.id = b.room_id
 AND LOWER(b.status) = 'confirmed'
 AND b.checkin < DATE '2026-04-01'
 AND b.checkout > DATE '2026-03-01'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- -----------------------------------------------------------------------------
-- SECTION 2: DATA AUDIT QUERIES (Finding Every Data Integrity Problem)
-- -----------------------------------------------------------------------------

-- A1: Finds duplicate room numbers (room '101' in id 1 and 6) and NULL/zero nightly prices (id 5 NULL, id 7 0).
-- App Bug: Admin room creation lacks uniqueness check on room_number and allows NULL/non-positive prices.
-- DB Constraint: ALTER TABLE rooms ADD CONSTRAINT uq_room_number UNIQUE (room_number); ALTER TABLE rooms ADD CONSTRAINT chk_price_pos CHECK (price_per_night > 0) NOT NULL;
SELECT *
FROM rooms
WHERE room_number IN (
    SELECT room_number FROM rooms GROUP BY room_number HAVING COUNT(*) > 1
)
   OR price_per_night IS NULL
   OR price_per_night <= 0;

-- A2: Finds duplicate guest accounts (Rahul Verma id 1 & 4 with case-different email & same phone), invalid email (id 5 missing '@'), and NULL phone (id 3).
-- App Bug: Signup/booking stores raw email without case-normalization, regex validation, or required phone validation.
-- DB Constraint: CREATE UNIQUE INDEX uq_guest_email_lower ON guests (LOWER(email)); ALTER TABLE guests ADD CONSTRAINT chk_email_fmt CHECK (email ~* '^[^@]+@[^@]+\.[^@]+$');
SELECT *
FROM guests
WHERE LOWER(email) IN (
    SELECT LOWER(email) FROM guests GROUP BY LOWER(email) HAVING COUNT(*) > 1
)
   OR email NOT LIKE '%_@_%._%'
   OR phone IS NULL;

-- A3: Finds overlapping confirmed bookings on the same room (bookings 1 and 2 on room_id 1 overlap on 2026-03-12 and 2026-03-13).
-- App Bug: Missing concurrency/availability lock during booking creation allows double-booking the same room.
-- DB Constraint: EXCLUDE USING gist (room_id WITH =, daterange(checkin, checkout, '[)') WITH &&) WHERE (LOWER(status) = 'confirmed');
SELECT b1.id AS booking_1,
       b2.id AS booking_2,
       b1.room_id,
       b1.checkin AS b1_in,
       b1.checkout AS b1_out,
       b2.checkin AS b2_in,
       b2.checkout AS b2_out
FROM bookings b1
JOIN bookings b2
  ON b1.room_id = b2.room_id
 AND b1.id < b2.id
WHERE LOWER(b1.status) = 'confirmed'
  AND LOWER(b2.status) = 'confirmed'
  AND b1.checkin < b2.checkout
  AND b1.checkout > b2.checkin;

-- A4: Finds invalid booking date ranges (id 3 checkout < checkin; id 4 0-night stay), backdated created_at (id 5), status case mismatch (id 8 'Confirmed'), and orphan FKs (id 6 room_id=9; id 7 guest_id=42).
-- App Bug: Missing date validation, missing enum normalization, and missing foreign-key integrity checks.
-- DB Constraint: CHECK (checkout > checkin), CHECK (status IN ('confirmed','cancelled','pending')), and FOREIGN KEY constraints on room_id & guest_id.
SELECT id,
       room_id,
       guest_id,
       checkin,
       checkout,
       status,
       created_at,
       CASE
         WHEN checkout < checkin THEN 'checkout < checkin'
         WHEN checkout = checkin THEN '0-night stay (checkin = checkout)'
         WHEN created_at::date > checkin THEN 'created_at > checkin'
         WHEN status <> LOWER(status) THEN 'status case mismatch'
         WHEN room_id NOT IN (SELECT id FROM rooms) THEN 'orphan room_id'
         WHEN guest_id NOT IN (SELECT id FROM guests) THEN 'orphan guest_id'
       END AS issue
FROM bookings
WHERE checkout <= checkin
   OR created_at::date > checkin
   OR status <> LOWER(status)
   OR room_id NOT IN (SELECT id FROM rooms)
   OR guest_id NOT IN (SELECT id FROM guests);

-- A5: Finds payment anomalies: duplicate captured charges (booking_id 2 charged twice), amount mismatch (booking_id 8 charged 25000 vs 21000), captured charge on cancelled booking (booking_id 9), orphan payment (booking_id 15), and failed payment on confirmed booking (booking_id 11).
-- App Bug: Payment webhook lacks idempotency keys, booking state isn't rolled back on failed payment, and refund/cancellation flow doesn't void captured charges.
-- DB Constraint: FOREIGN KEY (booking_id) REFERENCES bookings(id), UNIQUE (booking_id, kind, status) WHERE status='captured', and transactional state-machine checks.
SELECT p.id AS payment_id,
       p.booking_id,
       p.amount,
       p.status AS pay_status,
       b.totalprice,
       b.status AS book_status,
       b.depositpaid
FROM payments p
LEFT JOIN bookings b ON p.booking_id = b.id
WHERE b.id IS NULL
   OR p.booking_id IN (SELECT booking_id FROM payments GROUP BY booking_id HAVING COUNT(*) > 1)
   OR (p.status = 'captured' AND p.amount <> b.totalprice)
   OR (p.status = 'captured' AND LOWER(b.status) = 'cancelled')
   OR (p.status = 'failed' AND LOWER(b.status) = 'confirmed');

-- A6: Finds orphan guest_id references in messages (message id 3 references non-existent guest_id 99).
-- App Bug: Contact/message API accepts arbitrary guest_id without verifying guest existence.
-- DB Constraint: ALTER TABLE messages ADD CONSTRAINT fk_msg_guest FOREIGN KEY (guest_id) REFERENCES guests(id);
SELECT m.*
FROM messages m
LEFT JOIN guests g ON m.guest_id = g.id
WHERE g.id IS NULL;
