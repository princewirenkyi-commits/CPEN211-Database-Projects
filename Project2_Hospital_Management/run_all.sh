#!/usr/bin/env bash
# Builds hospital_db and regenerates every evidence file.
# Usage:  ./run_all.sh     (expects hospital_db NOT to contain the tables yet)
set -u
cd "$(dirname "$0")"
mkdir -p evidence
run () { echo "-> $1"; psql -v ON_ERROR_STOP=${3:-1} -d "$2" -f "sql/$1" > "evidence/$4" 2>&1 || echo "   (see evidence/$4)"; }

run 01_create_schema.sql        postgres    1 01_create_schema_output.txt
run 02_seed_data.sql            hospital_db 1 02_seed_data_output.txt
run 03_queries.sql              hospital_db 1 03_queries_output.txt
run 04_indexing_performance.sql hospital_db 1 04_indexing_performance_output.txt
run 05_transactions.sql         hospital_db 0 05_transactions_output.txt      # contains expected errors
./tools/concurrency_demo.sh > evidence/06_concurrency_demo_output.txt 2>&1
run 06_security.sql             hospital_db 1 07_security_setup_output.txt
run 07_security_tests.sql       hospital_db 0 08_security_tests_output.txt    # contains expected errors
run 08_app_support.sql          hospital_db 1 08b_app_support_output.txt
./tools/backup_restore.sh > evidence/09_backup_restore_output.txt 2>&1
echo "Done. Start the app with:  cd app && python3 -m venv .venv && .venv/bin/pip install -r requirements.txt && .venv/bin/python app.py"
