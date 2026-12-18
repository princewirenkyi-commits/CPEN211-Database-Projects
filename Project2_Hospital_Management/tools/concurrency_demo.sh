#!/usr/bin/env bash
# =====================================================================
# CPEN 211 Project 2 - Task 4: two users update the SAME bill at the same time.
#   Run:  ./tools/concurrency_demo.sh   (needs sql/05_transactions.sql loaded first)
# Two separate psql sessions (= two cashiers) run in parallel.
#   Scenario A: UNSAFE read-then-write with no lock  -> lost update
#   Scenario B: SELECT ... FOR UPDATE row lock       -> correct result
#   Scenario C: both cashiers submit the SAME payment reference
# =====================================================================
DB=hospital_db
cd "$(dirname "$0")/.."

new_bill () {   # creates a fresh GH₵2000 bill for patient HSP0000002, prints its id
  psql -qAt -d $DB -c "INSERT INTO bills (patient_id, total_amount, bill_date)
       SELECT patient_id, 2000, CURRENT_DATE FROM patients WHERE hospital_number='HSP0000002'
       RETURNING bill_id;" | head -1
}
show () {
  psql -d $DB -c "SELECT b.bill_id, b.total_amount, b.amount_paid, b.balance, b.status,
       (SELECT COUNT(*) FROM payments p WHERE p.bill_id=b.bill_id) AS payment_rows,
       (SELECT COALESCE(SUM(amount),0) FROM payments p WHERE p.bill_id=b.bill_id) AS sum_of_payments
       FROM bills b WHERE b.bill_id=$1;"
}

echo "=================================================================="
echo " SCENARIO A - NO LOCKING (what goes wrong)"
echo " Each cashier reads amount_paid, waits 2 s (slow network), then"
echo " writes back 'old value + 500'. Both read 0 before either writes."
echo "=================================================================="
BILL=$(new_bill); echo "Fresh bill $BILL: total GH₵2000, nothing paid"
unsafe () {  # $1 = cashier name, $2 = reference
psql -q -d $DB <<SQL
\set VERBOSITY terse
DO \$\$
DECLARE v_paid NUMERIC;
BEGIN
  SELECT amount_paid INTO v_paid FROM bills WHERE bill_id = $BILL;          -- no lock!
  RAISE NOTICE '% % read amount_paid = %', clock_timestamp()::time(2), '$1', v_paid;
  PERFORM pg_sleep(2);
  INSERT INTO payments (bill_id, amount, payment_method, payment_reference)
  VALUES ($BILL, 500, 'Cash', '$2');
  UPDATE bills SET amount_paid = v_paid + 500 WHERE bill_id = $BILL;         -- overwrites!
  RAISE NOTICE '% % wrote amount_paid = %', clock_timestamp()::time(2), '$1', v_paid + 500;
END \$\$;
SQL
}
unsafe "Cashier-1" "A-$BILL-1" & unsafe "Cashier-2" "A-$BILL-2" & wait
echo "Result:"; show $BILL
echo ">> Two GH₵500 payments were recorded (GH₵1000), but amount_paid says GH₵500."
echo ">> One update was LOST - the patient would be asked to pay again."
psql -q -d $DB -c "UPDATE bills SET amount_paid = (SELECT SUM(amount) FROM payments WHERE bill_id=$BILL) WHERE bill_id=$BILL;"
echo ">> (bill $BILL repaired so the database stays consistent)"
echo

echo "=================================================================="
echo " SCENARIO B - ROW LOCK with SELECT ... FOR UPDATE (the fix)"
echo " Same timing, but each cashier locks the bill row first."
echo "=================================================================="
BILL=$(new_bill); echo "Fresh bill $BILL: total GH₵2000, nothing paid"
safe () {
psql -q -d $DB <<SQL
\set VERBOSITY terse
BEGIN;
DO \$\$
DECLARE v_paid NUMERIC;
BEGIN
  RAISE NOTICE '% % asks for the lock', clock_timestamp()::time(2), '$1';
  SELECT amount_paid INTO v_paid FROM bills WHERE bill_id = $BILL FOR UPDATE;  -- waits if locked
  RAISE NOTICE '% % got the lock, read amount_paid = %', clock_timestamp()::time(2), '$1', v_paid;
  PERFORM pg_sleep(2);
  INSERT INTO payments (bill_id, amount, payment_method, payment_reference)
  VALUES ($BILL, 500, 'Cash', '$2');
  UPDATE bills SET amount_paid = v_paid + 500 WHERE bill_id = $BILL;
  RAISE NOTICE '% % wrote amount_paid = % and will COMMIT', clock_timestamp()::time(2), '$1', v_paid + 500;
END \$\$;
COMMIT;
SQL
}
safe "Cashier-1" "B-$BILL-1" & sleep 0.3; safe "Cashier-2" "B-$BILL-2" & wait
echo "Result:"; show $BILL
echo ">> Cashier-2 WAITED until Cashier-1 committed, then read the new value (500)."
echo ">> amount_paid = GH₵1000 = sum of payments. No lost update."
echo

echo "=================================================================="
echo " SCENARIO C - both cashiers submit the SAME payment reference at once"
echo " using the application's process_payment() routine"
echo "=================================================================="
BILL=$(new_bill); echo "Fresh bill $BILL: total GH₵2000, nothing paid"
dup () {
psql -q -d $DB <<SQL
\set VERBOSITY terse
BEGIN;
SELECT '$1' AS cashier, out_amount_paid, out_balance, out_status
FROM process_payment($BILL, 500, 'Mobile Money', 'MOMO-C-$BILL');
SELECT pg_sleep(1);
COMMIT;
SQL
}
dup "Cashier-1" & sleep 0.2; dup "Cashier-2" & wait
echo "Result:"; show $BILL
echo ">> Only ONE payment was accepted; the duplicate was rejected."
