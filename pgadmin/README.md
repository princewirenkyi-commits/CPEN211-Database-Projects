# Using the projects in pgAdmin 4

## 1. Servers (already imported on this Mac)

`servers.json` registers all three projects under a **CPEN 211 Projects** group in pgAdmin:

| pgAdmin entry | Port | Databases shown |
|---|---|---|
| P1 University Registration (PG15) | 5432 | `university_db` |
| P2 Hospital Management (PG15) | 5432 | `hospital_db`, `hospital_db_restored` |
| P3 AI Knowledge System (PG18 + pgvector) | 5433 | `university_ai_db` |

On another computer: pgAdmin → **Tools → Import/Export Servers** → Import → choose `servers.json` (edit `Username` to your PostgreSQL user).

Project 3's server (PostgreSQL 18, port 5433) must be running before pgAdmin can connect to it. See *Setup* in `Project3_AI_Knowledge_Management/README.md`.

## 2. What to run in the Query Tool (for screenshots)

Right-click the database → **Query Tool** → open the file (folder icon) → run with **F5**. Take a screenshot of the result grid or the Messages tab.

| Project | Database | Open and run | Screenshot this |
|---|---|---|---|
| 1 | `university_db` | `Project1_University_Course_Registration/sql/03_queries.sql` | each query's result (select one query and press F5 to run only it) |
| 1 | `university_db` | `Project1_…/sql/05_test_demo.sql` | the trigger refusing a duplicate registration; constraint errors |
| 1 | `university_db` | ERD: right-click `university_db` → **ERD For Database** | the generated diagram (compare with `docs/ER_diagram.svg`) |
| 2 | `hospital_db` | `Project2_Hospital_Management/sql/03_queries.sql` | the 10 query results |
| 2 | `hospital_db` | `Project2_…/sql/04_indexing_performance.sql` | EXPLAIN ANALYZE before/after (use the **Explain** tab for a graphical plan) |
| 2 | `hospital_db` | `Project2_…/sql/05_transactions.sql` | the payment demos (COMMIT/ROLLBACK) |
| 2 | `hospital_db` | **Login/Group Roles** node | `hospital_admin`, `hospital_doctor`, `hospital_receptionist` and their members |
| 3 | `university_ai_db` | `SELECT extname, extversion FROM pg_extension;` | pgvector installed (`vector 1.0.0`) |
| 3 | `university_ai_db` | `SELECT d.title, count(*) FROM documents d JOIN document_chunks c USING (document_id) GROUP BY d.title;` | documents and chunk counts |
| 3 | `university_ai_db` | view `document_embeddings` (right-click → View/Edit Data → First 100 Rows) | the 384-number vectors |

Do **not** re-run the `01_create_*` / seed files on a database that already has data. They are meant for a fresh build (`run_all.sh`).
