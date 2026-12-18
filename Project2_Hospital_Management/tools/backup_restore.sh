#!/usr/bin/env bash
# =====================================================================
# CPEN 211 Project 2 - Task 5: database backup and restoration
#   ./tools/backup_restore.sh
# 1. Full backup of hospital_db with pg_dump (custom compressed format)
# 2. Schema-only plain SQL backup (human-readable)
# 3. Restore the full backup into a NEW database hospital_db_restored
# 4. Verify the restored copy has identical row counts
# The live database is never modified.
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p backups
# Use pg_dump/pg_restore whose major version matches the SERVER (a newer pg_dump
# writes settings an older server does not understand).
SERVER_MAJOR=$(psql -d postgres -Atc "SHOW server_version_num" | cut -c1-2)
for d in "/opt/homebrew/opt/postgresql@${SERVER_MAJOR}/bin" "/usr/local/opt/postgresql@${SERVER_MAJOR}/bin" "/usr/lib/postgresql/${SERVER_MAJOR}/bin"; do
  if [ -x "$d/pg_dump" ]; then PATH="$d:$PATH"; break; fi
done
echo "Server major version ${SERVER_MAJOR}; using $(pg_dump --version)"
STAMP=$(date +%Y%m%d_%H%M%S)
DUMP="backups/hospital_db_${STAMP}.dump"

echo "== 1. Full backup (pg_dump -Fc) =="
time pg_dump -Fc -d hospital_db -f "$DUMP"
ls -lh "$DUMP"

echo "== 2. Schema-only backup (plain SQL) =="
pg_dump -d hospital_db --schema-only -f "backups/hospital_db_schema_${STAMP}.sql"
ls -lh "backups/hospital_db_schema_${STAMP}.sql"

echo "== 3. Restore into hospital_db_restored =="
if psql -d postgres -Atc "SELECT 1 FROM pg_database WHERE datname='hospital_db_restored'" | grep -q 1; then
  echo "hospital_db_restored already exists - restoring with --clean (replaces its objects)"
  time pg_restore --clean --if-exists -d hospital_db_restored "$DUMP"
else
  createdb hospital_db_restored
  time pg_restore -d hospital_db_restored "$DUMP"
fi

echo "== 4. Verify: row counts in original vs restored =="
COUNT_SQL="SELECT 'patients' t, COUNT(*) FROM patients UNION ALL SELECT 'appointments', COUNT(*) FROM appointments
UNION ALL SELECT 'consultations', COUNT(*) FROM consultations UNION ALL SELECT 'bills', COUNT(*) FROM bills
UNION ALL SELECT 'payments', COUNT(*) FROM payments ORDER BY 1"
paste <(psql -d hospital_db -Atc "$COUNT_SQL") <(psql -d hospital_db_restored -Atc "$COUNT_SQL") \
  | awk -F'\t' 'BEGIN{printf "%-15s %12s %12s %s\n","table","original","restored","match"}
                {split($1,a,"|"); split($2,b,"|"); printf "%-15s %12s %12s %s\n",a[1],a[2],b[2],(a[2]==b[2]?"YES":"NO")}'

echo "== Checksum of payments (sum of amounts) =="
echo "original: $(psql -d hospital_db -Atc 'SELECT SUM(amount) FROM payments')"
echo "restored: $(psql -d hospital_db_restored -Atc 'SELECT SUM(amount) FROM payments')"
echo "== Security (roles/grants/RLS) restored too? =="
psql -d hospital_db_restored -Atc "SELECT 'RLS on appointments: ' || relrowsecurity FROM pg_class WHERE relname='appointments'"
psql -d hospital_db_restored -Atc "SELECT 'receptionist can read consultations: ' || has_table_privilege('hospital_receptionist','consultations','SELECT')"
echo "Done. Backup file: $DUMP"
