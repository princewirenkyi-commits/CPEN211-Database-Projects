# Project 2: Indexing and Query Performance Report (Task 3)

Full raw output: [`evidence/04_indexing_performance_output.txt`](../evidence/04_indexing_performance_output.txt). Script: [`sql/04_indexing_performance.sql`](../sql/04_indexing_performance.sql).

**Test conditions:** PostgreSQL 15.20 on an Apple-silicon Mac. Data: 20,000 patients, 200,000 appointments, ≈156,600 bills, ≈391,500 bill items and ≈143,900 payments. Each query was run once to warm the cache, then measured with `EXPLAIN (ANALYZE, BUFFERS)`. Parallel workers were disabled so the plans are easy to compare. A *buffer* is one 8 KB page of table data that PostgreSQL had to touch.

## 1. Frequently executed queries chosen

| # | Who runs it | Query |
|---|---|---|
| P1 | Receptionist / doctor opening a patient file | appointments of one patient, newest first |
| P2 | Cashier | outstanding bills of one patient |
| P3 | Receptionist search box | patients by first + last name, case-insensitive |
| P4 | Monthly revenue report | sum of payments in one month |
| P5 | Invoice screen | line items of one bill |

## 2. Indexes created

| Index | Definition | Why |
|---|---|---|
| `idx_appointments_patient_time` | `appointments (patient_id, scheduled_at DESC)` | Finds one patient's rows **and** returns them already sorted |
| `idx_appointments_doctor` | `appointments (doctor_id)` | Doctor schedules and the doctor-ranking joins |
| `idx_bills_patient` | `bills (patient_id)` | FK lookup |
| `idx_bills_outstanding` | `bills (patient_id) WHERE balance > 0` | **Partial index.** Covers only the ~20% of bills still owing, so it is small (560 kB vs 1.5 MB) |
| `idx_patients_name_lower` | `patients (lower(last_name), lower(first_name))` | **Expression index.** Matches the `lower(...)` used by the search |
| `idx_payments_paid_at` | `payments (paid_at)` | Date-range scans |
| `idx_bill_items_bill` | `bill_items (bill_id)` | FK lookup |

PostgreSQL automatically indexes primary keys and UNIQUE columns, but **not foreign keys**. That is why these lookups were slow.

## 3. Results: before vs after

| Query | Plan before | Plan after | Time before | Time after | Speed-up | Pages read before → after |
|---|---|---|---|---|---|---|
| P1 patient history | Seq Scan on appointments | Bitmap Index Scan `idx_appointments_patient_time` | 10.175 ms | 0.043 ms | **≈237×** | 2,232 → 25 |
| P2 outstanding bills | Seq Scan on bills | Bitmap Index Scan `idx_bills_outstanding` (partial) | 15.200 ms | 0.022 ms | **≈690×** | 2,537 → 4 |
| P3 name search | Seq Scan on patients | Bitmap Index Scan `idx_patients_name_lower` | 4.534 ms | 0.018 ms | **≈250×** | 439 → 18 |
| P4 monthly revenue | Seq Scan on payments | Bitmap Index Scan `idx_payments_paid_at` | 10.345 ms | 2.124 ms | **≈4.9×** | 1,622 → 1,599 |
| P5 bill items | Seq Scan on bill_items | Index Scan `idx_bill_items_bill` | 23.589 ms | 0.007 ms | **≈3,370×** | 4,331 → 6 |

## 4. Explanation of the differences

- **Sequential scan vs index scan.** Without an index, PostgreSQL must read *every page* of the table and test every row. P5 read 4,331 pages (about 34 MB) to find 3 rows. With a B-tree index it walks down a few index pages (about 3) and jumps straight to the matching rows.
- **The more selective the query, the bigger the win.** P1, P2, P3 and P5 return a handful of rows out of tens or hundreds of thousands. That is the ideal case, with 237× to 3,370× speed-ups.
- **P4 improved least (≈5×).** A month of payments is about 6,100 rows (≈4% of the table). Because payments were inserted in bill order and not date order, those rows are spread across almost every page: 1,599 of 1,622. The index avoids testing every row, but it still has to visit nearly all pages. Further options are `CLUSTER payments USING idx_payments_paid_at` (store rows in date order) or a covering index `(paid_at) INCLUDE (amount)` that allows an index-only scan.
- **The composite index in P1 also removes a sort,** because the index already stores the rows in `scheduled_at DESC` order.
- **The partial index in P2** is smaller and faster to search because it contains only bills with `balance > 0`, exactly the rows the cashier cares about.
- **The expression index in P3** is needed because an ordinary index on `last_name` cannot be used for `lower(last_name) = 'mensah'`.

## 5. Costs of indexing (trade-offs)
- The 7 indexes use about 17.3 MB of extra disk space (sizes are listed in the evidence file).
- Every INSERT/UPDATE must also update the indexes, so writes become slightly slower. Building all 7 took about 0.47 s in total.
- So we index the columns that are **read often and filtered selectively**, not every column.
