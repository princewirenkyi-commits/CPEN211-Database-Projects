# Project 2: Transaction Management Report (Task 4)

**Scenario:** a patient pays **GH₵500** toward a hospital bill.
Scripts: [`sql/05_transactions.sql`](../sql/05_transactions.sql) and [`tools/concurrency_demo.sh`](../tools/concurrency_demo.sh).
Evidence: [`evidence/05_transactions_output.txt`](../evidence/05_transactions_output.txt) and [`evidence/06_concurrency_demo_output.txt`](../evidence/06_concurrency_demo_output.txt).

## 1. What the system must do and how

| Requirement | How it is done |
|---|---|
| Record the payment | `INSERT INTO payments …` |
| Update the outstanding balance | `UPDATE bills SET amount_paid = amount_paid + 500`. `balance` and `status` are generated columns, so they update automatically |
| Prevent duplicate payment processing | `payment_reference` (MoMo ID / receipt number) is `UNIQUE`, and `process_payment()` checks it first and gives a clear message |
| All operations succeed or fail together | Both statements run inside one `BEGIN … COMMIT`. Any error causes a `ROLLBACK` |

The application calls the stored function `process_payment(bill_id, amount, method, reference)`. It locks the bill row, checks the business rules, inserts the payment and updates the bill.

## 2. Demonstrations (results from the evidence file)

| # | Demonstration | Result |
|---|---|---|
| 1 | `BEGIN` → insert GH₵500 payment → update bill → `COMMIT` | Bill went from GH₵1,200 owing ("Unpaid") to GH₵700 owing ("Partially Paid") |
| 2 | `BEGIN` → GH₵200 payment → `ROLLBACK` | Both the payment row and the balance change disappeared. Balance stayed at GH₵700 |
| 3 | Atomicity failure: insert GH₵5,000 payment, then the update breaks `CHECK (amount_paid <= total_amount)` | Error. The transaction was aborted, so the payment row was **not** kept |
| 4 | Same MoMo reference processed twice | First accepted. Second refused: *"Duplicate payment refused: reference MOMO-2026-000888 was already processed"*. A direct INSERT is also blocked by the UNIQUE constraint |
| 5 | Over-payment through the routine | Refused: *"Payment of GH₵1000.00 exceeds outstanding balance of GH₵400.00"* |
| 5b | Consistency check over all ≈156,600 bills | 0 bills where `amount_paid` ≠ sum of payments |
| 6 | `SAVEPOINT` | GH₵100 kept, GH₵50 undone with `ROLLBACK TO SAVEPOINT` |

## 3. ACID properties shown

| Property | Meaning | Where it is shown |
|---|---|---|
| **Atomicity** | All of the transaction happens, or none of it | Demo 3: the payment insert was undone when the balance update failed. Demo 2: ROLLBACK |
| **Consistency** | Every transaction moves the database from one valid state to another | CHECK constraints (no over-payment, positive amounts), UNIQUE reference, FK to bill. Demo 5b: 0 mismatches |
| **Isolation** | Concurrent transactions do not see each other's half-finished work | Inside demo 1, the new balance is visible only to that session until COMMIT. Section 4: row locking |
| **Durability** | Once committed, the change survives crashes | After COMMIT the payment is written to PostgreSQL's write-ahead log (WAL) and is permanent. It also appears in the backup/restore test |

## 4. Concurrency control: two users update the same bill at the same time

Two separate `psql` sessions ("Cashier-1" and "Cashier-2") each pay GH₵500 on the same GH₵2,000 bill at the same moment. Each one waits 2 seconds between reading and writing, like a slow network.

**Scenario A: no locking (read, then write).** This shows the problem.
```
23:24:18.38 Cashier-1 read amount_paid = 0.00
23:24:18.38 Cashier-2 read amount_paid = 0.00
23:24:20.39 Cashier-1 wrote amount_paid = 500.00
23:24:20.39 Cashier-2 wrote amount_paid = 500.00
Result: payment_rows = 2, sum_of_payments = 1000.00, but amount_paid = 500.00
```
This is a **lost update**. Both cashiers read the old value (0) before either wrote. The second write overwrote the first. The hospital received GH₵1,000, but the bill says only GH₵500 was paid.

**Scenario B: row lock with `SELECT … FOR UPDATE`.** This is the fix, and it is what `process_payment()` uses.
```
23:24:20.55 Cashier-1 asks for the lock
23:24:20.55 Cashier-1 got the lock, read amount_paid = 0.00
23:24:20.87 Cashier-2 asks for the lock                 <- blocked here
23:24:22.55 Cashier-1 wrote amount_paid = 500.00 and will COMMIT
23:24:22.55 Cashier-2 got the lock, read amount_paid = 500.00   <- waited 1.7 s
23:24:24.56 Cashier-2 wrote amount_paid = 1000.00 and will COMMIT
Result: amount_paid = 1000.00 = sum of payments
```
Cashier-2 had to **wait** until Cashier-1 committed. It then read the *new* value, so nothing was lost. This is pessimistic concurrency control with row-level locks, under PostgreSQL's default READ COMMITTED isolation level.

**Scenario C: both cashiers submit the same payment reference at once.**
The first is accepted. The second waits on the unique index. When the first commits, the second fails with *duplicate key value violates unique constraint "payments_payment_reference_key"*, and its whole transaction rolls back. Only one GH₵500 payment exists.

**Alternative approach.** You can run the transaction at `SERIALIZABLE` isolation (optimistic concurrency) without explicit locks. PostgreSQL then aborts one of the two conflicting transactions with a serialization error, and the application retries it. Row locks were chosen here because a payment is short, and waiting under a lock is simpler for a cashier than a retry.
