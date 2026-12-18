-- =====================================================================
-- CPEN 211 Project 2 - File 05: Transaction management for billing (Task 4)
-- Scenario: a patient pays GH₵500 toward a hospital bill.
-- Run with:  psql -d hospital_db -f sql/05_transactions.sql
-- (No ON_ERROR_STOP: some steps are EXPECTED to fail to prove the rules.)
-- The two-user concurrency simulation is in tools/concurrency_demo.sh
-- =====================================================================
\pset pager off

-- ---------------------------------------------------------------------
-- The payment routine used by the application.
--   * locks the bill row (SELECT ... FOR UPDATE) -> concurrency control
--   * refuses a payment reference that was already processed -> no duplicates
--   * refuses over-payment
--   * records the payment AND updates the balance in the same transaction
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION process_payment(
    p_bill_id   INT,
    p_amount    NUMERIC,
    p_method    VARCHAR,
    p_reference VARCHAR
)
RETURNS TABLE (out_payment_id INT, out_total NUMERIC, out_amount_paid NUMERIC,
               out_balance NUMERIC, out_status VARCHAR)
LANGUAGE plpgsql
AS $$
DECLARE
    v_bill       bills%ROWTYPE;
    v_payment_id INT;
BEGIN
    -- 1. Duplicate check (the UNIQUE constraint on payment_reference is the final guard)
    IF EXISTS (SELECT 1 FROM payments p WHERE p.payment_reference = p_reference) THEN
        RAISE EXCEPTION 'Duplicate payment refused: reference % was already processed', p_reference
              USING ERRCODE = 'unique_violation';
    END IF;

    -- 2. Lock the bill so no other session can change it until we COMMIT/ROLLBACK
    SELECT * INTO v_bill FROM bills b WHERE b.bill_id = p_bill_id FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Bill % does not exist', p_bill_id;
    END IF;

    -- 3. Business rules
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Payment amount must be positive';
    END IF;
    IF p_amount > v_bill.balance THEN
        RAISE EXCEPTION 'Payment of GH₵% exceeds outstanding balance of GH₵% on bill %',
              p_amount, v_bill.balance, p_bill_id;
    END IF;

    -- 4. Record the payment
    INSERT INTO payments (bill_id, amount, payment_method, payment_reference)
    VALUES (p_bill_id, p_amount, p_method, p_reference)
    RETURNING payment_id INTO v_payment_id;

    -- 5. Update the outstanding balance (balance/status are generated columns)
    UPDATE bills b SET amount_paid = b.amount_paid + p_amount WHERE b.bill_id = p_bill_id;

    RETURN QUERY
    SELECT v_payment_id, b.total_amount, b.amount_paid, b.balance, b.status
    FROM   bills b WHERE b.bill_id = p_bill_id;
END;
$$;

-- Find the Task 4 demo bill (GH₵1,200 procedure for patient HSP0000001)
SELECT b.bill_id AS demo_bill
FROM   bills b JOIN bill_items bi ON bi.bill_id = b.bill_id
WHERE  bi.description = 'Minor surgical procedure (Task 4 demo bill)'
\gset
\echo 'Demo bill id =' :demo_bill

-- Make the demo repeatable: reset the demo bill to "nothing paid"
DELETE FROM payments WHERE bill_id = :demo_bill;
UPDATE bills SET amount_paid = 0 WHERE bill_id = :demo_bill;

\echo ''
\echo '=================================================================='
\echo ' 1. BEGIN ... COMMIT  - patient pays GH₵500 (all steps succeed)'
\echo '=================================================================='
SELECT bill_id, total_amount, amount_paid, balance, status FROM bills WHERE bill_id = :demo_bill;

BEGIN;
    INSERT INTO payments (bill_id, amount, payment_method, payment_reference)
    VALUES (:demo_bill, 500.00, 'Mobile Money', 'MOMO-2026-000501');

    UPDATE bills SET amount_paid = amount_paid + 500.00 WHERE bill_id = :demo_bill;

    \echo '-- inside the transaction (not yet visible to other users):'
    SELECT bill_id, total_amount, amount_paid, balance, status FROM bills WHERE bill_id = :demo_bill;
COMMIT;

\echo '-- after COMMIT (permanent - Durability):'
SELECT bill_id, total_amount, amount_paid, balance, status FROM bills WHERE bill_id = :demo_bill;
SELECT payment_id, amount, payment_method, payment_reference FROM payments WHERE bill_id = :demo_bill;

\echo ''
\echo '=================================================================='
\echo ' 2. BEGIN ... ROLLBACK - cashier cancels a payment before saving'
\echo '=================================================================='
BEGIN;
    INSERT INTO payments (bill_id, amount, payment_method, payment_reference)
    VALUES (:demo_bill, 200.00, 'Cash', 'CASH-2026-000777');
    UPDATE bills SET amount_paid = amount_paid + 200.00 WHERE bill_id = :demo_bill;
    \echo '-- inside the transaction:'
    SELECT bill_id, amount_paid, balance FROM bills WHERE bill_id = :demo_bill;
ROLLBACK;
\echo '-- after ROLLBACK: the GH₵200 payment and the balance change are BOTH undone:'
SELECT bill_id, amount_paid, balance, status FROM bills WHERE bill_id = :demo_bill;
SELECT COUNT(*) AS payments_with_ref_CASH_777 FROM payments WHERE payment_reference = 'CASH-2026-000777';

\echo ''
\echo '=================================================================='
\echo ' 3. ATOMICITY - one step fails, so NOTHING is saved'
\echo '    (payment row inserted, then the balance update breaks a CHECK rule)'
\echo '=================================================================='
BEGIN;
    INSERT INTO payments (bill_id, amount, payment_method, payment_reference)
    VALUES (:demo_bill, 5000.00, 'Card', 'CARD-2026-009999');
    -- over-payment violates chk_not_overpaid -> ERROR, transaction is aborted
    UPDATE bills SET amount_paid = amount_paid + 5000.00 WHERE bill_id = :demo_bill;
    -- any further statement is refused until ROLLBACK:
    SELECT 'this will not run';
ROLLBACK;
\echo '-- after the failure: the payment row was NOT kept (all-or-nothing):'
SELECT COUNT(*) AS payments_with_ref_CARD_9999 FROM payments WHERE payment_reference = 'CARD-2026-009999';
SELECT bill_id, amount_paid, balance, status FROM bills WHERE bill_id = :demo_bill;

\echo ''
\echo '=================================================================='
\echo ' 4. PREVENT DUPLICATE PAYMENT PROCESSING'
\echo '    The phone network sends the same MoMo confirmation twice.'
\echo '=================================================================='
BEGIN;
SELECT * FROM process_payment(:demo_bill, 300.00, 'Mobile Money', 'MOMO-2026-000888');
COMMIT;
\echo '-- the SAME reference arrives again (EXPECTED ERROR):'
BEGIN;
SELECT * FROM process_payment(:demo_bill, 300.00, 'Mobile Money', 'MOMO-2026-000888');
ROLLBACK;
\echo '-- even a direct INSERT is stopped by the UNIQUE constraint (EXPECTED ERROR):'
INSERT INTO payments (bill_id, amount, payment_method, payment_reference)
VALUES (:demo_bill, 300.00, 'Mobile Money', 'MOMO-2026-000888');
\echo '-- balance was reduced only once:'
SELECT bill_id, total_amount, amount_paid, balance, status FROM bills WHERE bill_id = :demo_bill;

\echo ''
\echo '=================================================================='
\echo ' 5. CONSISTENCY - business rules always hold'
\echo '=================================================================='
\echo '-- paying more than the balance through the routine (EXPECTED ERROR):'
SELECT * FROM process_payment(:demo_bill, 1000.00, 'Cash', 'CASH-2026-001000');
\echo '-- check: for EVERY bill, amount_paid equals the sum of its payments'
SELECT COUNT(*) AS bills_where_amount_paid_disagrees_with_payments
FROM   bills b
LEFT   JOIN (SELECT bill_id, SUM(amount) s FROM payments GROUP BY bill_id) p ON p.bill_id = b.bill_id
WHERE  b.amount_paid <> COALESCE(p.s, 0);

\echo ''
\echo '=================================================================='
\echo ' 6. SAVEPOINT - keep part of a transaction, undo the rest'
\echo '=================================================================='
BEGIN;
    SELECT * FROM process_payment(:demo_bill, 100.00, 'Cash', 'CASH-2026-001100');
    SAVEPOINT before_second_payment;
    SELECT * FROM process_payment(:demo_bill, 50.00, 'Cash', 'CASH-2026-001150');
    ROLLBACK TO SAVEPOINT before_second_payment;   -- undo only the GH₵50
COMMIT;
SELECT payment_reference, amount FROM payments WHERE bill_id = :demo_bill ORDER BY payment_id;
SELECT bill_id, total_amount, amount_paid, balance, status FROM bills WHERE bill_id = :demo_bill;
