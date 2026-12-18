# CPEN 211 Database System Design: project outcomes

Each project is in its own folder with a `README.md` (technical), an `EXPLAINED_SIMPLY.md` (plain language) and a `run_all.sh` that rebuilds it and records evidence.

| # | Project | Folder | Status |
|---|---|---|---|
| 1 | University Course Registration Database | [Project1_University_Course_Registration](Project1_University_Course_Registration/README.md) | Built and verified (database `university_db`) |
| 2 | Hospital Management System (20,000 patients, 200,000 appointments, indexing, transactions, security, web/mobile app) | [Project2_Hospital_Management](Project2_Hospital_Management/README.md) | Built and verified (database `hospital_db`; app on port 5050) |
| 3 | AI-Powered University Knowledge Management System (pgvector, embeddings, RAG, NL→SQL, FastAPI) | [Project3_AI_Knowledge_Management](Project3_AI_Knowledge_Management/README.md) | Built and verified (database `university_ai_db` on PostgreSQL 18, port 5433; app on port 8000) |

Start with [EXPLAINED_SIMPLY.md](EXPLAINED_SIMPLY.md) for a one-page overview of all three.

`_shared_tools/erd_svg.py` draws the ER diagrams (offline, no internet needed).

## Environment used
- PostgreSQL 15 (Homebrew `postgresql@15`, port 5432): Projects 1 and 2
- PostgreSQL 18 + pgvector 1.0.0 (Homebrew `postgresql@18`, port 5433): Project 3
- Python 3 virtual environments inside Project 2 (`app/.venv`) and Project 3 (`.venv`)
- Ollama with `llama3.2:3b` (Project 3)

## Still to be done by you
- **Demo videos** (Projects 2 and 3) must be recorded by you; Project 2 has a script in `DEMO_VIDEO_SCRIPT.md`.
- **Screenshots**: Project 2 has 2 and Project 3 has 5 app screenshots in their `evidence/screenshots/` folders; Project 1 has none yet. Take more of your own if your lecturer wants one per task.
- **Project 3 needs its own database server**: PostgreSQL 18 on port 5433 was started by hand for this session and is not a background service, so it stops when the Mac restarts. To start it again, see the Setup section in `Project3_AI_Knowledge_Management/README.md`.
- The local PostgreSQL accepts connections without passwords (`trust` authentication in `pg_hba.conf`), so the role passwords in Projects 2 and 3 are **not enforced** on this machine; the *permissions* are. On a server with `scram-sha-256` authentication the passwords would be checked too.
