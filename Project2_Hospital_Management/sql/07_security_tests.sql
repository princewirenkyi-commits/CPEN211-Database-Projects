-- =====================================================================
-- CPEN 211 Project 2 - File 07: Prove the security rules work (Task 5)
-- Uses SET ROLE to act as each user. Run as superuser / db owner:
--     psql -d hospital_db -f sql/07_security_tests.sql
-- Lines marked EXPECTED ERROR must fail with "permission denied".
-- =====================================================================
\pset pager off
\set VERBOSITY terse

\echo '#################### RECEPTIONIST (reception_ama) ####################'
SET ROLE reception_ama;
SELECT current_user;
\echo '-- can search patients (ALLOWED)'
SELECT hospital_number, first_name, last_name, phone FROM patients WHERE hospital_number = 'HSP0000010';
\echo '-- can register a patient and book an appointment (ALLOWED, rolled back to keep data clean)'
BEGIN;
INSERT INTO patients (hospital_number, first_name, last_name, gender, date_of_birth, phone)
VALUES ('HSP9999999', 'Test', 'Walkin', 'F', '1995-05-05', '0240000000') RETURNING patient_id, hospital_number;
INSERT INTO appointments (patient_id, doctor_id, scheduled_at, reason)
VALUES (currval('patients_patient_id_seq'), 1, '2027-01-05 09:00', 'New patient visit') RETURNING appointment_id, status;
ROLLBACK;
\echo '-- can see all appointments (ALLOWED)'
SELECT COUNT(*) AS appointments_visible FROM appointments;
\echo '-- read clinical consultations (EXPECTED ERROR)'
SELECT * FROM consultations LIMIT 1;
\echo '-- read payments (EXPECTED ERROR)'
SELECT * FROM payments LIMIT 1;
\echo '-- delete a patient (EXPECTED ERROR - permission was revoked)'
DELETE FROM patients WHERE hospital_number = 'HSP0000010';
\echo '-- see doctors fees (EXPECTED ERROR - column not granted)'
SELECT consultation_fee FROM doctors LIMIT 1;
RESET ROLE;

\echo '#################### DOCTOR (dr_asante = Dr Kwame Asante, DOC-001) ####################'
SET ROLE dr_asante;
SELECT current_user, current_doctor_id();
\echo '-- appointments visible: ONLY his own (row-level security)'
SELECT COUNT(*) AS my_appointments, COUNT(DISTINCT doctor_id) AS distinct_doctors_seen FROM appointments;
\echo '-- consultations visible: ONLY his own'
SELECT COUNT(*) AS my_consultations FROM consultations;
\echo '-- clinical record of one of his patients (ALLOWED)'
SELECT c.consultation_date, p.first_name || ' ' || p.last_name AS patient, c.diagnosis, c.blood_pressure
FROM consultations c JOIN appointments a USING (appointment_id) JOIN patients p USING (patient_id)
ORDER BY c.consultation_date DESC LIMIT 3;
\echo '-- read Ghana Card numbers (EXPECTED ERROR - column not granted)'
SELECT ghana_card_number FROM patients LIMIT 1;
\echo '-- read bills (EXPECTED ERROR)'
SELECT * FROM bills LIMIT 1;
\echo '-- change an appointment time (EXPECTED ERROR - only status may be updated)'
UPDATE appointments SET scheduled_at = scheduled_at + INTERVAL '1 hour' WHERE appointment_id = 1;
RESET ROLE;

\echo '#################### DOCTOR (dr_owusu = Dr Abena Owusu, Paediatrics) ####################'
SET ROLE dr_owusu;
SELECT COUNT(*) AS my_appointments, MIN(doctor_id) AS doctor_id FROM appointments;
\echo '-- try to open one of Dr Asante''s consultations: row is invisible (0 rows, no leak)'
SELECT COUNT(*) AS rows_returned
FROM consultations c WHERE c.appointment_id IN (SELECT appointment_id FROM appointments WHERE doctor_id = 1);
RESET ROLE;

\echo '#################### ADMINISTRATOR (admin_kofi) ####################'
SET ROLE admin_kofi;
SELECT COUNT(*) AS all_appointments FROM appointments;
SELECT COUNT(*) AS all_consultations FROM consultations;
SELECT SUM(amount) AS all_payments_ghs FROM payments;
RESET ROLE;
