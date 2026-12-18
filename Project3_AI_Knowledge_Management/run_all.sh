#!/usr/bin/env bash
# Builds Project 3 from scratch and records the evidence files.
# Prerequisites: PostgreSQL with pgvector installed, Ollama running with llama3.2:3b pulled,
#                .venv created from requirements.txt (see README.md).
set -euo pipefail
cd "$(dirname "$0")"
PY=.venv/bin/python
# Project 3 runs on PostgreSQL 18 (port 5433): Homebrew's pgvector package supports PostgreSQL 18/19 only.
export PGPORT=${PGPORT:-5433}
mkdir -p evidence

psql -v ON_ERROR_STOP=1 -d postgres          -f sql/01_create_database.sql      | tee evidence/01_create_database_output.txt
psql -v ON_ERROR_STOP=1 -d university_ai_db  -f sql/02_reference_data.sql       | tee evidence/02_reference_data_output.txt
psql -v ON_ERROR_STOP=1 -d university_ai_db  -f sql/03_readonly_role_and_views.sql | tee evidence/03_readonly_role_output.txt
psql -d university_ai_db -c "SELECT extname, extversion FROM pg_extension WHERE extname='vector';" \
     -c "\d document_embeddings" | tee evidence/00_pgvector_installed.txt

$PY -m kms.ingest        2>&1 | grep -v -i warning | tee evidence/04_ingestion_output.txt
$PY -m kms.demo search   2>&1 | grep -v -i warning | tee evidence/05_semantic_search_output.txt
$PY -m kms.demo rag      2>&1 | grep -v -i warning | tee evidence/06_rag_output.txt
$PY -m kms.demo nl2sql   2>&1 | grep -v -i warning | tee evidence/07_nl2sql_output.txt
$PY -m evaluation.evaluate 2>&1 | grep -v -i warning | tee evidence/08_evaluation_output.txt
echo "Done. Start the web app with:  .venv/bin/uvicorn app.main:app --port 8000"
