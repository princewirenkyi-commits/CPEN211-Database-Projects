-- =====================================================================
-- CPEN 211 Project 2 - File 06: Database security (Task 5)
-- Roles: Administrator, Doctor, Receptionist
-- Run with:  psql -d hospital_db -f sql/06_security.sql   (as a superuser / db owner)
-- Passwords below are TEST VALUES for a local classroom database only.
-- =====================================================================
\pset pager off

-- ---------------------------------------------------------------------
-- 1. ROLE CREATION
--    Group roles (NOLOGIN) hold the permissions; login users are members.
-- ---------------------------------------------------------------------
DO $$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT * FROM (VALUES
        ('hospital_admin',        FALSE, NULL),
        ('hospital_doctor',       FALSE, NULL),
        ('hospital_receptionist', FALSE, NULL),
        ('admin_kofi',            TRUE,  'Admin#2026'),
        ('dr_asante',             TRUE,  'Doctor#2026'),
        ('dr_owusu',              TRUE,  'Doctor#2026'),
        ('dr_antwi',              TRUE,  'Doctor#2026'),
        ('reception_ama',         TRUE,  'Reception#2026')
    ) AS t(name, can_login, pw)
    LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r.name) THEN
            IF r.can_login THEN
                EXECUTE format('CREATE ROLE %I LOGIN PASSWORD %L CONNECTION LIMIT 10', r.name, r.pw);
            ELSE
                EXECUTE format('CREATE ROLE %I NOLOGIN', r.name);
            END IF;
        END IF;
    END LOOP;
END $$;

GRANT hospital_admin        TO admin_kofi;
GRANT hospital_doctor       TO dr_asante, dr_owusu, dr_antwi;
GRANT hospital_receptionist TO reception_ama;

-- ---------------------------------------------------------------------
-- 2. LOCK DOWN DEFAULTS (restricted database access)
--    Nobody may connect or read anything unless granted below.
-- ---------------------------------------------------------------------
REVOKE ALL ON DATABASE hospital_db FROM PUBLIC;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES    IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

GRANT CONNECT ON DATABASE hospital_db TO hospital_admin, hospital_doctor, hospital_receptionist;
GRANT USAGE   ON SCHEMA public        TO hospital_admin, hospital_doctor, hospital_receptionist;

-- ---------------------------------------------------------------------
-- 3. GRANTING PERMISSIONS
-- ---------------------------------------------------------------------
-- 3a. ADMINISTRATOR: full database administration
GRANT ALL PRIVILEGES ON ALL TABLES    IN SCHEMA public TO hospital_admin WITH GRANT OPTION;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO hospital_admin WITH GRANT OPTION;
GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA public TO hospital_admin;
GRANT CREATE ON SCHEMA public TO hospital_admin;
GRANT CREATE, TEMPORARY ON DATABASE hospital_db TO hospital_admin;

-- 3b. RECEPTIONIST: patient registration and appointments ONLY
GRANT SELECT, INSERT, UPDATE ON patients     TO hospital_receptionist;
GRANT SELECT, INSERT, UPDATE ON appointments TO hospital_receptionist;
GRANT SELECT ON departments TO hospital_receptionist;
GRANT SELECT (doctor_id, staff_number, first_name, last_name, specialization, department_id, is_active)
      ON doctors TO hospital_receptionist;      -- not doctors' phone/fees/usernames
GRANT USAGE ON SEQUENCE patients_patient_id_seq, appointments_appointment_id_seq TO hospital_receptionist;
-- (no access at all to consultations, prescriptions, bills, payments)

-- 3c. DOCTOR: authorised clinical records
GRANT SELECT ON departments, doctors, medications TO hospital_doctor;
GRANT SELECT (patient_id, hospital_number, first_name, last_name, gender, date_of_birth,
              blood_group, phone, emergency_contact_name, emergency_contact_phone)
      ON patients TO hospital_doctor;           -- not Ghana Card / NHIS / address
GRANT SELECT ON appointments TO hospital_doctor;
GRANT UPDATE (status) ON appointments TO hospital_doctor;   -- mark appointment Completed
GRANT SELECT, INSERT, UPDATE ON consultations, prescriptions TO hospital_doctor;
GRANT USAGE ON SEQUENCE consultations_consultation_id_seq, prescriptions_prescription_id_seq TO hospital_doctor;
-- (no access to bills or payments)

-- ---------------------------------------------------------------------
-- 4. ROW-LEVEL SECURITY: a doctor sees only THEIR OWN appointments and
--    consultations; receptionists see all appointments; admins see all.
--    The table owner bypasses RLS, so maintenance scripts are unaffected.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION current_doctor_id() RETURNS INT
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = public AS   -- INVOKER: current_user = the doctor
$$ SELECT doctor_id FROM doctors WHERE db_username = current_user $$;
REVOKE ALL ON FUNCTION current_doctor_id() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION current_doctor_id() TO hospital_doctor, hospital_admin;

ALTER TABLE appointments  ENABLE ROW LEVEL SECURITY;
ALTER TABLE consultations ENABLE ROW LEVEL SECURITY;
ALTER TABLE prescriptions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS admin_all          ON appointments;
DROP POLICY IF EXISTS reception_all      ON appointments;
DROP POLICY IF EXISTS doctor_own         ON appointments;
DROP POLICY IF EXISTS admin_all          ON consultations;
DROP POLICY IF EXISTS doctor_own         ON consultations;
DROP POLICY IF EXISTS admin_all          ON prescriptions;
DROP POLICY IF EXISTS doctor_own         ON prescriptions;

CREATE POLICY admin_all     ON appointments  TO hospital_admin        USING (true) WITH CHECK (true);
CREATE POLICY reception_all ON appointments  TO hospital_receptionist USING (true) WITH CHECK (true);
CREATE POLICY doctor_own    ON appointments  TO hospital_doctor
       USING (doctor_id = current_doctor_id());

CREATE POLICY admin_all     ON consultations TO hospital_admin USING (true) WITH CHECK (true);
CREATE POLICY doctor_own    ON consultations TO hospital_doctor
       USING      (appointment_id IN (SELECT appointment_id FROM appointments WHERE doctor_id = current_doctor_id()))
       WITH CHECK (appointment_id IN (SELECT appointment_id FROM appointments WHERE doctor_id = current_doctor_id()));

CREATE POLICY admin_all     ON prescriptions TO hospital_admin USING (true) WITH CHECK (true);
CREATE POLICY doctor_own    ON prescriptions TO hospital_doctor
       USING      (consultation_id IN (SELECT consultation_id FROM consultations))
       WITH CHECK (consultation_id IN (SELECT consultation_id FROM consultations));

-- ---------------------------------------------------------------------
-- 5. REVOKING PERMISSIONS
--    Scenario: receptionists were briefly allowed to delete patients; the
--    hospital decides this is too risky and takes the permission away.
-- ---------------------------------------------------------------------
GRANT DELETE ON patients TO hospital_receptionist;
\echo '-- receptionist can delete patients? (after GRANT)'
SELECT has_table_privilege('reception_ama', 'patients', 'DELETE') AS can_delete;
REVOKE DELETE ON patients FROM hospital_receptionist;
\echo '-- receptionist can delete patients? (after REVOKE)'
SELECT has_table_privilege('reception_ama', 'patients', 'DELETE') AS can_delete;

-- ---------------------------------------------------------------------
-- 6. SUMMARY OF PRIVILEGES
-- ---------------------------------------------------------------------
\echo '==== Role membership ===='
SELECT m.rolname AS login_user, r.rolname AS member_of
FROM   pg_auth_members am
JOIN   pg_roles r ON r.oid = am.roleid
JOIN   pg_roles m ON m.oid = am.member
WHERE  r.rolname LIKE 'hospital_%'
ORDER  BY r.rolname, m.rolname;

\echo '==== Table privileges per role (Y = allowed) ===='
SELECT t.table_name,
       CASE WHEN has_table_privilege('hospital_admin', t.table_name, 'SELECT') THEN 'SELECT/INSERT/UPDATE/DELETE' ELSE '-' END AS administrator,
       concat_ws(',',
         CASE WHEN has_table_privilege('hospital_doctor', t.table_name, 'SELECT')
                OR has_any_column_privilege('hospital_doctor', t.table_name, 'SELECT') THEN 'SELECT' END,
         CASE WHEN has_table_privilege('hospital_doctor', t.table_name, 'INSERT') THEN 'INSERT' END,
         CASE WHEN has_table_privilege('hospital_doctor', t.table_name, 'UPDATE')
                OR has_any_column_privilege('hospital_doctor', t.table_name, 'UPDATE') THEN 'UPDATE' END) AS doctor,
       concat_ws(',',
         CASE WHEN has_table_privilege('hospital_receptionist', t.table_name, 'SELECT')
                OR has_any_column_privilege('hospital_receptionist', t.table_name, 'SELECT') THEN 'SELECT' END,
         CASE WHEN has_table_privilege('hospital_receptionist', t.table_name, 'INSERT') THEN 'INSERT' END,
         CASE WHEN has_table_privilege('hospital_receptionist', t.table_name, 'UPDATE') THEN 'UPDATE' END) AS receptionist
FROM   information_schema.tables t
WHERE  t.table_schema = 'public' AND t.table_type = 'BASE TABLE'
ORDER  BY t.table_name;
