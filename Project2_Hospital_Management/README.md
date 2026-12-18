# CPEN 211 Project 2: Hospital Management and Patient Record System (`hospital_db`)

New to databases? Read **[EXPLAINED_SIMPLY.md](EXPLAINED_SIMPLY.md)** first.

## Deliverables

| # | Deliverable (from the brief) | Where |
|---|---|---|
| 1 | ER diagram | [docs/ER_diagram.svg](docs/ER_diagram.svg) and [docs/01_design_and_normalization.md](docs/01_design_and_normalization.md) |
| 2 | PostgreSQL database scripts | [sql/01_create_schema.sql](sql/01_create_schema.sql) |
| 3 | Sample database records | [sql/02_seed_data.sql](sql/02_seed_data.sql) (20k patients, 200k appointments, all synthetic) |
| 4 | Advanced SQL queries (CTEs and window functions) | [sql/03_queries.sql](sql/03_queries.sql) → [evidence/03_queries_output.txt](evidence/03_queries_output.txt) |
| 5 | Indexing and query performance report | [docs/02_indexing_performance_report.md](docs/02_indexing_performance_report.md), [sql/04_indexing_performance.sql](sql/04_indexing_performance.sql) |
| 6 | Transaction demonstration | [docs/03_transactions_report.md](docs/03_transactions_report.md), [sql/05_transactions.sql](sql/05_transactions.sql), [tools/concurrency_demo.sh](tools/concurrency_demo.sh) |
| 7 | Database security configuration (+ backup/restore) | [docs/04_security_and_backup_report.md](docs/04_security_and_backup_report.md), [sql/06_security.sql](sql/06_security.sql), [sql/07_security_tests.sql](sql/07_security_tests.sql), [tools/backup_restore.sh](tools/backup_restore.sh) |
| 8 | Application source code (web + mobile) | [app/](app/) (Flask; responsive and installable on a phone as a web app) |
| 9 | Screenshots | [evidence/screenshots/](evidence/screenshots/) and the `evidence/*.txt` outputs |
| 10 | Short demonstration video | **To record yourself.** Follow [DEMO_VIDEO_SCRIPT.md](DEMO_VIDEO_SCRIPT.md) |

## Run it

Requirements: PostgreSQL 13+ (tested on 15), Python 3.10+.

```bash
cd Project2_Hospital_Management
./run_all.sh
```

Then start the app:

```bash
cd app
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/python app.py
```

Open http://127.0.0.1:5050. To test on a phone on the same Wi-Fi, run `HOST=0.0.0.0 .venv/bin/python app.py` and browse to `http://<your-computer-IP>:5050`. Use "Add to Home Screen" to install it like an app.

**Test logins** (fictional, local only; passwords are in `sql/06_security.sql`): `admin_kofi`, `dr_asante`, `dr_owusu`, `dr_antwi`, `reception_ama`.

## App features by role

| Role | Can do |
|---|---|
| Receptionist | search and register patients, book and cancel appointments, view the day's schedule |
| Doctor | see **only their own** appointments, record consultations and prescriptions (the bill is created automatically), mark no-shows |
| Administrator | everything, plus billing (record payments through the safe transaction, duplicate references refused) and reports (monthly revenue, department revenue, doctor ranking) |

The app connects to PostgreSQL **as the logged-in user**, so the database's own permissions and row-level security protect the data even if the app had a bug.

## Headline results
- **Indexing:** patient history 10.2 ms → 0.04 ms (237×); bill items 23.6 ms → 0.007 ms (≈3,370×).
- **Concurrency:** without locks, two simultaneous GH₵500 payments lost one update. With `SELECT … FOR UPDATE`, the second cashier waited and the bill was correct.
- **Security:** a doctor sees 8,394 of 200,000 appointments (their own). A receptionist is refused clinical and billing data.
- **Backup:** a 14 MB dump was restored into a separate database, and every row count and the payments checksum matched.
