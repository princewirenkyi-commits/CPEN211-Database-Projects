# Project 2: Database Security and Backup Report (Task 5)

Scripts: [`sql/06_security.sql`](../sql/06_security.sql), [`sql/07_security_tests.sql`](../sql/07_security_tests.sql) and [`tools/backup_restore.sh`](../tools/backup_restore.sh).
Evidence: [`evidence/07_security_setup_output.txt`](../evidence/07_security_setup_output.txt), [`evidence/08_security_tests_output.txt`](../evidence/08_security_tests_output.txt) and [`evidence/09_backup_restore_output.txt`](../evidence/09_backup_restore_output.txt).

## 1. Role creation
Permissions are given to three **group roles**. People log in with their own **login roles**, which are members of a group:

| Group role (NOLOGIN) | Access required by the brief | Login users (test accounts) |
|---|---|---|
| `hospital_admin` | Database administration | `admin_kofi` |
| `hospital_doctor` | Authorised clinical records | `dr_asante`, `dr_owusu`, `dr_antwi` |
| `hospital_receptionist` | Patient registration and appointments | `reception_ama` |

Adding a new nurse or doctor then takes one line, e.g. `GRANT hospital_doctor TO dr_new;`. The permissions never have to be repeated.

## 2. Restricted access: default deny
`REVOKE ALL … FROM PUBLIC` on the database, the schema, all tables, sequences and functions. Nobody can connect or read anything unless a grant below allows it.

## 3. Granting permissions

| Table | Administrator | Doctor | Receptionist |
|---|---|---|---|
| patients | all | SELECT on clinical columns only (**not** Ghana Card, NHIS, address, email) | SELECT, INSERT, UPDATE |
| appointments | all | SELECT, UPDATE(status) only, **own rows only** (RLS) | SELECT, INSERT, UPDATE |
| consultations | all | SELECT, INSERT, UPDATE, **own rows only** (RLS) | none |
| prescriptions | all | SELECT, INSERT, UPDATE, own rows only (RLS) | none |
| doctors | all | SELECT | SELECT on name/specialization only (**not** fees, phone, usernames) |
| departments, medications | all | SELECT | departments: SELECT |
| bills, bill_items, payments | all | none | none |

**Row-level security (RLS).** On `appointments`, `consultations` and `prescriptions`, the policy `doctor_own` limits a doctor to rows where `doctor_id = current_doctor_id()`. That function maps the login name to the doctor's ID. Test results:
- `dr_asante` sees **8,394** appointments (only `distinct_doctors_seen = 1`) and **6,588** consultations, out of 200,000 and ≈156,600.
- `dr_owusu` asking for Dr Asante's consultations gets **0 rows**. The records are invisible, not just blocked.
- `admin_kofi` sees everything.

**Automatic billing without giving doctors billing rights.** When a doctor saves a consultation, a `SECURITY DEFINER` trigger (`sql/08_app_support.sql`) creates the bill. The doctor still cannot read or edit any bill.

## 4. Revoking permissions
Scenario: receptionists were briefly allowed to delete patients.
```
GRANT  DELETE ON patients TO hospital_receptionist;   -- has_table_privilege → t
REVOKE DELETE ON patients FROM hospital_receptionist; -- has_table_privilege → f
```
Afterwards `reception_ama` running `DELETE FROM patients …` gets **permission denied for table patients**.

## 5. Proof (from `evidence/08_security_tests_output.txt`)

| Who | Tried to | Result |
|---|---|---|
| reception_ama | search, register a patient, book an appointment | allowed |
| reception_ama | read consultations / payments | `permission denied` |
| reception_ama | delete a patient | `permission denied` (revoked) |
| reception_ama | read doctors' fees | `permission denied` (column not granted) |
| dr_asante | read his patients' clinical history | allowed, own rows only |
| dr_asante | read Ghana Card numbers / bills | `permission denied` |
| dr_asante | change an appointment time | `permission denied` (only status is granted) |
| admin_kofi | read everything | allowed |

The web application logs in **as these database users**. The same rules therefore apply in the app: a doctor's patient page shows "Address / NHIS: hidden for doctors".

> **Production note.** Local Homebrew PostgreSQL trusts local connections by default. In production, set `pg_hba.conf` to `scram-sha-256` so passwords are enforced. Use TLS (`hostssl`), store passwords in a secrets manager rather than in scripts, and enable `log_connections` and auditing.

## 6. Backup and restoration
`tools/backup_restore.sh` does the following:
1. Full backup with `pg_dump -Fc`. This is compressed custom format, about **14 MB**, and takes about **2.8 s**.
2. A schema-only plain-SQL backup that a person can read, about **37 KB**.
3. A restore into a **separate** database, `hospital_db_restored`, with `pg_restore`. The live database is never touched.
4. Verification of the restore:

| Table | Original | Restored | Match |
|---|---|---|---|
| appointments | 200,000 | 200,000 | YES |
| bills | 156,621 | 156,621 | YES |
| consultations | 156,617 | 156,617 | YES |
| patients | 20,000 | 20,000 | YES |
| payments | 143,908 | 143,908 | YES |

The payments checksum was GH₵51,690,396.50 in both. RLS and grants were also restored.

> **Version note.** `pg_dump` must be the **same major version as the server or newer**, and a dump made by a newer `pg_dump` may not restore into an older server. The script detects the server version (15) and uses the matching tools. This avoided a real error we hit: `unrecognized configuration parameter "transaction_timeout"` from the v18 tools.

**Recommended backup policy:** run a nightly `pg_dump` (scheduled with cron), keep 7 daily and 4 weekly copies, store one copy off-site, and **test a restore every month**. For point-in-time recovery, add continuous WAL archiving with `pg_basebackup`.
