#!/usr/bin/env bash
# Builds university_db from scratch-free state and saves all outputs to evidence/.
# Usage:  ./run_all.sh          (database must NOT already contain the tables)
set -u
cd "$(dirname "$0")"
mkdir -p evidence

psql -v ON_ERROR_STOP=1 -d postgres      -f sql/01_create_database.sql          > evidence/01_create_database_output.txt 2>&1
psql -v ON_ERROR_STOP=1 -d university_db -f sql/02_insert_data.sql              > evidence/02_insert_data_output.txt 2>&1
psql -v ON_ERROR_STOP=1 -d university_db -f sql/04_functions_views_triggers.sql > evidence/04_functions_views_triggers_output.txt 2>&1
psql -v ON_ERROR_STOP=1 -d university_db -f sql/03_queries.sql                  > evidence/03_queries_output.txt 2>&1
psql                    -d university_db -f sql/05_test_demo.sql                > evidence/05_test_demo_output.txt 2>&1   # contains expected errors
psql -d university_db -c '\d+ registrations' -c '\d results' -c '\dt' -c '\dv' -c '\df get_student_courses' \
     > evidence/00_schema_description.txt 2>&1

echo "Done. See the evidence/ folder."
