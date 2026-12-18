# CPEN 211 Project 1: University Course Registration Database (`university_db`)

New to databases? Read **[EXPLAINED_SIMPLY.md](EXPLAINED_SIMPLY.md)** first.

## What is in this folder

| Deliverable (from the brief) | File |
|---|---|
| 1. Database requirements document (Task 1) | [docs/01_requirements_and_entities.md](docs/01_requirements_and_entities.md) |
| 2. ER diagram (Task 2) | [docs/ER_diagram.svg](docs/ER_diagram.svg) and [docs/02_ER_diagram.md](docs/02_ER_diagram.md) |
| 3. PostgreSQL database creation script (Task 3) | [sql/01_create_database.sql](sql/01_create_database.sql) |
| 4. SQL insert statements (Task 3) | [sql/02_insert_data.sql](sql/02_insert_data.sql) |
| 5. SQL query scripts (Task 4) | [sql/03_queries.sql](sql/03_queries.sql) |
| 6. Functions, views and triggers (Task 5) | [sql/04_functions_views_triggers.sql](sql/04_functions_views_triggers.sql) |
| 7. Normalization report (Task 6) | [docs/03_normalization_report.md](docs/03_normalization_report.md) |
| 8. Evidence of successful execution | [evidence/](evidence/) (real output captured from PostgreSQL 15) |
| Test/demo script (trigger, function, constraints) | [sql/05_test_demo.sql](sql/05_test_demo.sql) |

## How to run it
Requirement: PostgreSQL 13 or newer, with `psql` on your PATH.

```bash
cd Project1_University_Course_Registration
./run_all.sh
```

Or run the steps by hand:

```bash
psql -d postgres      -f sql/01_create_database.sql
psql -d university_db -f sql/02_insert_data.sql
psql -d university_db -f sql/04_functions_views_triggers.sql
psql -d university_db -f sql/03_queries.sql
psql -d university_db -f sql/05_test_demo.sql
```

The same files can be opened and run in **pgAdmin's Query Tool**. Run the first file while connected to the `postgres` database, and the rest while connected to `university_db`.

To regenerate the sample data or the ER diagram:

```bash
python3 tools/generate_sample_data.py
python3 tools/draw_erd.py
```

## Design at a glance
- **10 tables:** departments, programmes, lecturers, students, courses, semesters, course_allocations, registrations, results, grade_scale.
- **One-to-one:** department ↔ head lecturer; registration ↔ result.
- **Many-to-many resolved:** student ↔ course via `registrations`; lecturer ↔ course via `course_allocations`.
- **Constraints:** PK, FK, NOT NULL, UNIQUE and CHECK on every table (score ranges, levels, ID format, dates, …).
- **Function** `get_student_courses(student_id)` · **View** `v_student_academic_records` · **Trigger** `prevent_duplicate_registration`.
- Sample data: 6 departments, 32 students, 12 lecturers, 16 courses, 3 semesters, 153 registrations, 139 results. All people are fictional.

## Screenshots
The `evidence/*.txt` files are the real terminal output. For screenshots, run the scripts in pgAdmin or psql and capture the result grid. Save your screenshots in an `evidence/screenshots/` folder.
