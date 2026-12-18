-- =====================================================================
-- CPEN 211 Project 2 - File 04: Indexing and query performance (Task 3)
-- Run with:  psql -d hospital_db -f sql/04_indexing_performance.sql
-- Each test query is run once to warm the cache, then measured with
-- EXPLAIN (ANALYZE, BUFFERS) BEFORE and AFTER the indexes are created.
-- =====================================================================
\pset pager off
SET max_parallel_workers_per_gather = 0;   -- single-process plans: easier to compare

-- Make the script re-runnable: start with NO performance indexes
DROP INDEX IF EXISTS idx_appointments_patient_time;
DROP INDEX IF EXISTS idx_bills_patient;
DROP INDEX IF EXISTS idx_bills_outstanding;
DROP INDEX IF EXISTS idx_patients_name_lower;
DROP INDEX IF EXISTS idx_payments_paid_at;
DROP INDEX IF EXISTS idx_bill_items_bill;
DROP INDEX IF EXISTS idx_appointments_doctor;
ANALYZE;

\echo '#####################################################################'
\echo '#  PART A - BEFORE INDEXING                                         #'
\echo '#####################################################################'

\echo '---- P1. Patient appointment history (receptionist / doctor opens a patient file) ----'
SELECT COUNT(*) FROM appointments WHERE patient_id = 1234;
EXPLAIN (ANALYZE, BUFFERS)
SELECT appointment_id, scheduled_at, doctor_id, status
FROM   appointments
WHERE  patient_id = 1234
ORDER  BY scheduled_at DESC;

\echo '---- P2. Outstanding bills of one patient (cashier) ----'
SELECT COUNT(*) FROM bills WHERE patient_id = 1234;
EXPLAIN (ANALYZE, BUFFERS)
SELECT bill_id, bill_date, total_amount, amount_paid, balance
FROM   bills
WHERE  patient_id = 1234 AND balance > 0;

\echo '---- P3. Patient search by name (receptionist search box, case-insensitive) ----'
SELECT COUNT(*) FROM patients WHERE lower(last_name) = 'mensah' AND lower(first_name) = 'ama';
EXPLAIN (ANALYZE, BUFFERS)
SELECT patient_id, hospital_number, first_name, last_name, phone
FROM   patients
WHERE  lower(last_name) = 'mensah' AND lower(first_name) = 'ama';

\echo '---- P4. Revenue for one month (monthly report) ----'
SELECT COUNT(*) FROM payments WHERE paid_at >= '2026-11-01' AND paid_at < '2026-12-01';
EXPLAIN (ANALYZE, BUFFERS)
SELECT SUM(amount) AS revenue, COUNT(*) AS payments
FROM   payments
WHERE  paid_at >= '2026-11-01' AND paid_at < '2026-12-01';

\echo '---- P5. Print the line items of one bill (invoice screen) ----'
SELECT COUNT(*) FROM bill_items WHERE bill_id = 98765;
EXPLAIN (ANALYZE, BUFFERS)
SELECT item_type, description, quantity, unit_price, line_total
FROM   bill_items
WHERE  bill_id = 98765;

\echo '#####################################################################'
\echo '#  PART B - CREATE INDEXES                                          #'
\echo '#####################################################################'
\timing on
-- P1: composite index; also returns rows already sorted by scheduled_at
CREATE INDEX idx_appointments_patient_time ON appointments (patient_id, scheduled_at DESC);
-- Doctor schedule lookups (FK, used by Q2/Q3/Q8 joins)
CREATE INDEX idx_appointments_doctor       ON appointments (doctor_id);
-- P2: bills by patient (FK)
CREATE INDEX idx_bills_patient             ON bills (patient_id);
-- Partial index: only the small set of bills that still have a balance
CREATE INDEX idx_bills_outstanding         ON bills (patient_id) WHERE balance > 0;
-- P3: expression index matching lower(...) in the search
CREATE INDEX idx_patients_name_lower       ON patients (lower(last_name), lower(first_name));
-- P4: range scans on payment date
CREATE INDEX idx_payments_paid_at          ON payments (paid_at);
-- P5: FK lookup of bill items
CREATE INDEX idx_bill_items_bill           ON bill_items (bill_id);
\timing off
ANALYZE;

\echo '-- Index sizes'
SELECT indexrelname AS index_name, relname AS table_name,
       pg_size_pretty(pg_relation_size(indexrelid)) AS size
FROM   pg_stat_user_indexes
WHERE  indexrelname LIKE 'idx_%'
ORDER  BY relname, indexrelname;

\echo '#####################################################################'
\echo '#  PART C - AFTER INDEXING (same queries)                           #'
\echo '#####################################################################'

\echo '---- P1 (after) ----'
SELECT COUNT(*) FROM appointments WHERE patient_id = 1234;
EXPLAIN (ANALYZE, BUFFERS)
SELECT appointment_id, scheduled_at, doctor_id, status
FROM   appointments
WHERE  patient_id = 1234
ORDER  BY scheduled_at DESC;

\echo '---- P2 (after) ----'
SELECT COUNT(*) FROM bills WHERE patient_id = 1234;
EXPLAIN (ANALYZE, BUFFERS)
SELECT bill_id, bill_date, total_amount, amount_paid, balance
FROM   bills
WHERE  patient_id = 1234 AND balance > 0;

\echo '---- P3 (after) ----'
SELECT COUNT(*) FROM patients WHERE lower(last_name) = 'mensah' AND lower(first_name) = 'ama';
EXPLAIN (ANALYZE, BUFFERS)
SELECT patient_id, hospital_number, first_name, last_name, phone
FROM   patients
WHERE  lower(last_name) = 'mensah' AND lower(first_name) = 'ama';

\echo '---- P4 (after) ----'
SELECT COUNT(*) FROM payments WHERE paid_at >= '2026-11-01' AND paid_at < '2026-12-01';
EXPLAIN (ANALYZE, BUFFERS)
SELECT SUM(amount) AS revenue, COUNT(*) AS payments
FROM   payments
WHERE  paid_at >= '2026-11-01' AND paid_at < '2026-12-01';

\echo '---- P5 (after) ----'
SELECT COUNT(*) FROM bill_items WHERE bill_id = 98765;
EXPLAIN (ANALYZE, BUFFERS)
SELECT item_type, description, quantity, unit_price, line_total
FROM   bill_items
WHERE  bill_id = 98765;
