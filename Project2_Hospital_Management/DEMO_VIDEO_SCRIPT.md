# Demo Video Script (about 5 minutes)

Record your screen with QuickTime (File → New Screen Recording) or OBS. Speak over each step.

| Time | Show | Say |
|---|---|---|
| 0:00 | `docs/ER_diagram.svg` | "This is the hospital database: patients, doctors, appointments, consultations, prescriptions, bills and payments, normalised to 3NF." |
| 0:30 | Terminal: `./run_all.sh` (or show `evidence/02_seed_data_output.txt`) | "It loads 20,000 synthetic patients and 200,000 appointments." |
| 1:00 | `evidence/03_queries_output.txt`, Q3/Q7/Q8 | "These queries use CTEs and window functions: RANK, running totals and LAG." |
| 1:30 | `docs/02_indexing_performance_report.md` table | "Before indexing, a sequential scan took 10 ms. After it, 0.04 ms." |
| 2:00 | Terminal: `./tools/concurrency_demo.sh` | "Two cashiers pay at the same time. Without a lock one payment is lost. With FOR UPDATE the second waits and the total is correct." |
| 2:45 | Browser: log in as `reception_ama`, register a patient, book Dr Asante | "The receptionist registers and books, but cannot see clinical data." |
| 3:30 | Log in as `dr_asante`, open the appointment, record a consultation with a prescription | "The doctor sees only his own patients. Saving creates the bill automatically." |
| 4:15 | Log in as `admin_kofi`, Billing, pay GH₵100, then try the same reference again | "The payment is one transaction. A duplicate reference is refused." |
| 4:45 | Phone (or browser at phone width) | "The same app works on a phone and can be added to the home screen." |
| 5:00 | `evidence/09_backup_restore_output.txt` | "The backup was restored into a separate database and all counts matched." |
