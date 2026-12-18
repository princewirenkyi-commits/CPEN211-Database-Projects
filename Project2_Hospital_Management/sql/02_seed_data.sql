-- =====================================================================
-- CPEN 211 Project 2 - File 02: Sample data (Task 1) + bulk synthetic data (Task 3)
-- ALL PATIENT / DOCTOR DATA IS FICTIONAL. Emails use the reserved example.com domain.
-- Deterministic: setseed() makes random() return the same values every run.
-- Run with:  psql -d hospital_db -f sql/02_seed_data.sql
-- =====================================================================
\timing on
BEGIN;
SELECT setseed(0.211);

-- ---------------------------------------------------------------------
-- Departments, doctors, medications (hand-written reference data)
-- ---------------------------------------------------------------------
INSERT INTO departments (department_name, location, phone_extension) VALUES
  ('General Outpatient (OPD)', 'Block A, Ground Floor', '101'),
  ('Paediatrics',              'Block B, First Floor',  '201'),
  ('Obstetrics & Gynaecology', 'Block C, First Floor',  '301'),
  ('Internal Medicine',        'Block A, Second Floor', '102'),
  ('Surgery',                  'Block D, Ground Floor', '401'),
  ('Cardiology',               'Block A, Third Floor',  '103'),
  ('Dental',                   'Block E, Ground Floor', '501'),
  ('Eye Clinic',               'Block E, First Floor',  '502');

INSERT INTO doctors (staff_number, first_name, last_name, specialization, email, phone, consultation_fee, hire_date, db_username, department_id) VALUES
  ('DOC-001', 'Kwame',   'Asante',    'Family Medicine',        'k.asante@hospital.example.com',    '0244000101', 150.00, '2012-03-01', 'dr_asante', 1),
  ('DOC-002', 'Akosua',  'Mensah',    'Family Medicine',        'a.mensah@hospital.example.com',    '0244000102', 150.00, '2016-07-15', NULL, 1),
  ('DOC-003', 'Yaw',     'Boateng',   'General Practice',       'y.boateng@hospital.example.com',   '0244000103', 120.00, '2020-01-06', NULL, 1),
  ('DOC-004', 'Abena',   'Owusu',     'Paediatrics',            'a.owusu@hospital.example.com',     '0244000104', 200.00, '2010-09-01', 'dr_owusu', 2),
  ('DOC-005', 'Kojo',    'Darko',     'Neonatology',            'k.darko@hospital.example.com',     '0244000105', 250.00, '2014-02-10', NULL, 2),
  ('DOC-006', 'Efua',    'Quaye',     'Paediatrics',            'e.quaye@hospital.example.com',     '0244000106', 200.00, '2019-11-04', NULL, 2),
  ('DOC-007', 'Ama',     'Sarpong',   'Obstetrics',             'a.sarpong@hospital.example.com',   '0244000107', 300.00, '2008-05-20', NULL, 3),
  ('DOC-008', 'Esi',     'Addo',      'Gynaecology',            'e.addo@hospital.example.com',      '0244000108', 300.00, '2013-08-12', NULL, 3),
  ('DOC-009', 'Nana',    'Agyeman',   'Obstetrics',             'n.agyeman@hospital.example.com',   '0244000109', 280.00, '2021-03-01', NULL, 3),
  ('DOC-010', 'Kofi',    'Antwi',     'Internal Medicine',      'k.antwi@hospital.example.com',     '0244000110', 250.00, '2011-01-17', 'dr_antwi', 4),
  ('DOC-011', 'Adwoa',   'Nyarko',    'Endocrinology',          'a.nyarko@hospital.example.com',    '0244000111', 280.00, '2015-06-01', NULL, 4),
  ('DOC-012', 'Kwabena', 'Frimpong',  'Nephrology',             'k.frimpong@hospital.example.com',  '0244000112', 300.00, '2017-10-09', NULL, 4),
  ('DOC-013', 'Nii',     'Tetteh',    'General Surgery',        'n.tetteh@hospital.example.com',    '0244000113', 350.00, '2006-04-03', NULL, 5),
  ('DOC-014', 'Selorm',  'Dogbe',     'Orthopaedic Surgery',    's.dogbe@hospital.example.com',     '0244000114', 400.00, '2012-12-01', NULL, 5),
  ('DOC-015', 'Afua',    'Gyamfi',    'General Surgery',        'a.gyamfi@hospital.example.com',    '0244000115', 350.00, '2018-02-19', NULL, 5),
  ('DOC-016', 'Kwesi',   'Annan',     'Cardiology',             'k.annan@hospital.example.com',     '0244000116', 450.00, '2009-07-07', NULL, 6),
  ('DOC-017', 'Yaa',     'Opoku',     'Cardiology',             'y.opoku@hospital.example.com',     '0244000117', 450.00, '2016-01-11', NULL, 6),
  ('DOC-018', 'Ebo',     'Lamptey',   'Interventional Cardiology','e.lamptey@hospital.example.com', '0244000118', 500.00, '2022-05-02', NULL, 6),
  ('DOC-019', 'Dzifa',   'Ansah',     'Dentistry',              'd.ansah@hospital.example.com',     '0244000119', 180.00, '2015-03-23', NULL, 7),
  ('DOC-020', 'Mawuli',  'Bonsu',     'Orthodontics',           'm.bonsu@hospital.example.com',     '0244000120', 220.00, '2019-09-16', NULL, 7),
  ('DOC-021', 'Serwaa',  'Kuffour',   'Dentistry',              's.kuffour@hospital.example.com',   '0244000121', 180.00, '2023-01-09', NULL, 7),
  ('DOC-022', 'Fiifi',   'Acheampong','Ophthalmology',          'f.acheampong@hospital.example.com','0244000122', 250.00, '2011-11-14', NULL, 8),
  ('DOC-023', 'Maame',   'Tagoe',     'Ophthalmology',          'm.tagoe@hospital.example.com',     '0244000123', 250.00, '2017-04-24', NULL, 8),
  ('DOC-024', 'Jojo',    'Badu',      'Optometry',              'j.badu@hospital.example.com',      '0244000124', 150.00, '2020-08-03', NULL, 8);

INSERT INTO medications (medication_name, dosage_form, strength, unit_price) VALUES
  ('Paracetamol',            'Tablet',   '500mg',      0.50),
  ('Amoxicillin',            'Capsule',  '500mg',      2.00),
  ('Artemether-Lumefantrine','Tablet',   '20/120mg',   3.50),
  ('Ibuprofen',              'Tablet',   '400mg',      0.80),
  ('Metformin',              'Tablet',   '500mg',      1.20),
  ('Amlodipine',             'Tablet',   '5mg',        1.50),
  ('Lisinopril',             'Tablet',   '10mg',       1.80),
  ('Omeprazole',             'Capsule',  '20mg',       1.50),
  ('Ciprofloxacin',          'Tablet',   '500mg',      2.50),
  ('Metronidazole',          'Tablet',   '400mg',      0.90),
  ('Salbutamol',             'Inhaler',  '100mcg',    35.00),
  ('Ferrous Sulphate',       'Tablet',   '200mg',      0.40),
  ('Folic Acid',             'Tablet',   '5mg',        0.30),
  ('Cough Syrup (Dextromethorphan)','Syrup','15mg/5ml',25.00),
  ('Oral Rehydration Salts', 'Syrup',    '20.5g/L',    5.00),
  ('Ceftriaxone',            'Injection','1g',        30.00),
  ('Hydrocortisone',         'Cream',    '1%',        15.00),
  ('Atorvastatin',           'Tablet',   '20mg',       2.20),
  ('Chlorhexidine Mouthwash','Syrup',    '0.2%',      20.00),
  ('Chloramphenicol Eye Drops','Syrup',  '0.5%',      18.00);

-- ---------------------------------------------------------------------
-- 20,000 synthetic patients
-- ---------------------------------------------------------------------
INSERT INTO patients (hospital_number, first_name, last_name, gender, date_of_birth, phone, email,
                      address, ghana_card_number, nhis_number, blood_group,
                      emergency_contact_name, emergency_contact_phone, registered_at)
SELECT 'HSP' || lpad(g::text, 7, '0'),
       fn, ln, gender,
       DATE '1940-01-01' + (random() * 30000)::int,
       '0' || (ARRAY['24','54','55','20','50','27','57','26'])[1 + (g % 8)] || lpad((1000000 + g * 37 % 8999999)::text, 7, '0'),
       CASE WHEN random() < 0.6 THEN lower(fn || '.' || ln || g || '@mail.example.com') END,
       (ARRAY['Legon','Madina','East Legon','Adenta','Dansoman','Osu','Tema Comm. 1','Kasoa','Achimota','Spintex',
              'Labadi','Teshie','Dome','Haatso','Lapaz'])[1 + floor(random() * 15)::int] || ', Accra',
       'GHA-' || lpad((700000000 + g)::text, 9, '0') || '-' || (g % 10),
       CASE WHEN g % 5 <> 0 THEN 'NHIS' || lpad(g::text, 8, '0') END,
       (ARRAY['O+','O+','O+','A+','A+','B+','B+','AB+','O-','A-','B-','AB-'])[1 + floor(random() * 12)::int],
       (ARRAY['Kofi','Ama','Kwame','Akosua','Yaw','Abena'])[1 + floor(random() * 6)::int] || ' ' || ln,
       '020' || lpad((g * 53 % 9999999)::text, 7, '0'),
       TIMESTAMP '2024-01-01' + random() * INTERVAL '700 days'
FROM (
    SELECT g,
           CASE WHEN g % 2 = 0 THEN 'F' ELSE 'M' END AS gender,
           CASE WHEN g % 2 = 0
                THEN (ARRAY['Ama','Akosua','Abena','Adwoa','Efua','Esi','Akua','Yaa','Afua','Dzifa','Naa','Adjoa',
                            'Enyonam','Aseye','Maame','Serwaa','Gifty','Mercy','Comfort','Grace','Linda','Priscilla'])[1 + floor(random() * 22)::int]
                ELSE (ARRAY['Kwame','Kofi','Yaw','Kwabena','Kojo','Kwaku','Kwesi','Nana','Elikem','Selorm','Fiifi','Ebo',
                            'Nii','Akwasi','Jojo','Mawuli','Emmanuel','Samuel','Daniel','Isaac','Michael','Prince'])[1 + floor(random() * 22)::int]
           END AS fn,
           (ARRAY['Mensah','Owusu','Boateng','Asante','Agyeman','Osei','Appiah','Amoah','Ofori','Kumi','Adjei','Badu',
                  'Gyamfi','Acheampong','Opoku','Lamptey','Quartey','Dogbe','Ansah','Bonsu','Nkansah','Tagoe','Annan',
                  'Kuffour','Sackey','Tetteh','Addo','Darko','Quaye','Antwi'])[1 + floor(random() * 30)::int] AS ln
    FROM generate_series(1, 20000) AS g
) s;

-- ---------------------------------------------------------------------
-- 200,000 appointments, Jan 2025 - Dec 2026
--   Built from real 15-minute slots (08:00-16:45) per doctor per day, then a
--   random 200,000 of those slots are booked -> a doctor is never double-booked.
--   20% of bookings go to 4,000 "frequent" patients (chronic-care patients),
--   so some patients visit many times (Query 6).
--   Past appointments: 80% Completed, 10% Cancelled, 10% No-Show.
--   Future appointments (from 17 Dec 2026) stay 'Scheduled'.
-- ---------------------------------------------------------------------
INSERT INTO appointments (patient_id, doctor_id, scheduled_at, reason, status, created_at)
SELECT CASE WHEN random() < 0.2 THEN 1 + floor(random() * 4000)::int
            ELSE 1 + floor(random() * 20000)::int END,
       doctor_id, scheduled_at,
       (ARRAY['Fever and headache','Routine check-up','Follow-up visit','Cough and catarrh','Abdominal pain',
              'High blood pressure review','Diabetes review','Antenatal visit','Child immunisation review',
              'Toothache','Blurred vision','Chest pain','Joint pain','Skin rash','Malaria symptoms'])[1 + floor(random() * 15)::int],
       CASE WHEN scheduled_at >= TIMESTAMP '2026-12-17' THEN 'Scheduled'
            WHEN r < 0.80 THEN 'Completed'
            WHEN r < 0.90 THEN 'Cancelled'
            ELSE 'No-Show' END,
       scheduled_at - (1 + floor(random() * 14)) * INTERVAL '1 day'
FROM (
    -- r is drawn here, OUTSIDE the ORDER BY random() subquery, so it is an
    -- independent random number (otherwise PostgreSQL reuses the sort key).
    SELECT s.*, random() AS r
    FROM (
        SELECT d.doctor_id,
               day + INTERVAL '8 hours' + slot * INTERVAL '15 minutes' AS scheduled_at
        FROM   generate_series(1, 24) AS d(doctor_id),
               generate_series(DATE '2025-01-02', DATE '2026-12-31', INTERVAL '1 day') AS day,
               generate_series(0, 35) AS slot
        ORDER  BY random()
        LIMIT  200000
    ) s
) a;

-- ---------------------------------------------------------------------
-- Consultations for every completed appointment
-- ---------------------------------------------------------------------
INSERT INTO consultations (appointment_id, consultation_date, symptoms, diagnosis, notes, temperature_c, blood_pressure)
SELECT a.appointment_id,
       a.scheduled_at + INTERVAL '20 minutes',
       a.reason,
       (ARRAY['Uncomplicated malaria','Upper respiratory tract infection','Essential hypertension','Type 2 diabetes mellitus',
              'Gastritis','Typhoid fever','Dental caries','Refractive error','Normal pregnancy','Osteoarthritis',
              'Urinary tract infection','Allergic dermatitis','Anaemia','Healthy - no abnormality detected'])[1 + floor(random() * 14)::int],
       'Patient reviewed and advised. Return if symptoms persist.',
       round((36 + random() * 3)::numeric, 1),
       (100 + floor(random() * 60))::int || '/' || (60 + floor(random() * 35))::int
FROM appointments a
WHERE a.status = 'Completed';

-- Prescriptions: 1 medication for every consultation, a 2nd one for ~half
INSERT INTO prescriptions (consultation_id, medication_id, dosage, frequency, duration_days, quantity)
SELECT c.consultation_id, 1 + (c.consultation_id % 20), '1 unit', 'twice daily', 5, 10
FROM consultations c;

INSERT INTO prescriptions (consultation_id, medication_id, dosage, frequency, duration_days, quantity)
SELECT c.consultation_id, 1 + ((c.consultation_id * 7 + 3) % 20), '1 unit', 'once daily', 7, 7
FROM consultations c
WHERE c.consultation_id % 2 = 0
  AND (c.consultation_id * 7 + 3) % 20 <> c.consultation_id % 20;

-- ---------------------------------------------------------------------
-- Bills: one per consultation = doctor's fee + medications
-- ---------------------------------------------------------------------
INSERT INTO bills (patient_id, consultation_id, bill_date, total_amount)
SELECT a.patient_id, c.consultation_id, c.consultation_date::date,
       d.consultation_fee + COALESCE((SELECT SUM(p.quantity * m.unit_price)
                                      FROM prescriptions p JOIN medications m USING (medication_id)
                                      WHERE p.consultation_id = c.consultation_id), 0)
FROM consultations c
JOIN appointments a ON a.appointment_id = c.appointment_id
JOIN doctors      d ON d.doctor_id      = a.doctor_id;

INSERT INTO bill_items (bill_id, item_type, description, quantity, unit_price)
SELECT b.bill_id, 'Consultation', 'Consultation fee - ' || d.specialization, 1, d.consultation_fee
FROM bills b
JOIN consultations c ON c.consultation_id = b.consultation_id
JOIN appointments  a ON a.appointment_id  = c.appointment_id
JOIN doctors       d ON d.doctor_id       = a.doctor_id;

INSERT INTO bill_items (bill_id, item_type, description, quantity, unit_price)
SELECT b.bill_id, 'Medication', m.medication_name || ' ' || m.strength, p.quantity, m.unit_price
FROM bills b
JOIN prescriptions p ON p.consultation_id = b.consultation_id
JOIN medications   m ON m.medication_id   = p.medication_id;

-- ---------------------------------------------------------------------
-- Payments: ~80% paid in full, ~12% part-paid, ~8% unpaid (outstanding)
-- ---------------------------------------------------------------------
INSERT INTO payments (payment_id, bill_id, amount, payment_method, payment_reference, paid_at, received_by)
SELECT b.bill_id, b.bill_id,
       CASE WHEN r < 0.80 THEN b.total_amount ELSE round(b.total_amount * 0.5, 2) END,
       (ARRAY['Cash','Mobile Money','Mobile Money','Card','NHIS','Bank Transfer'])[1 + floor(random() * 6)::int],
       'RCPT-' || lpad(b.bill_id::text, 8, '0'),
       b.bill_date + (floor(random() * 10)) * INTERVAL '1 day' + INTERVAL '10 hours',
       'cashier_system'
FROM (SELECT bills.*, random() AS r FROM bills) b
WHERE b.r < 0.92;
SELECT setval('payments_payment_id_seq', (SELECT MAX(payment_id) FROM payments));

UPDATE bills b
SET    amount_paid = p.total
FROM  (SELECT bill_id, SUM(amount) AS total FROM payments GROUP BY bill_id) p
WHERE  p.bill_id = b.bill_id;

-- ---------------------------------------------------------------------
-- Demo bill for the Task 4 transaction scenario (patient HSP0000001)
-- ---------------------------------------------------------------------
WITH nb AS (
    INSERT INTO bills (patient_id, consultation_id, bill_date, total_amount)
    VALUES ((SELECT patient_id FROM patients WHERE hospital_number = 'HSP0000001'), NULL, DATE '2026-12-10', 1200.00)
    RETURNING bill_id
)
INSERT INTO bill_items (bill_id, item_type, description, quantity, unit_price)
SELECT bill_id, 'Procedure', 'Minor surgical procedure (Task 4 demo bill)', 1, 1200.00 FROM nb;

COMMIT;

ANALYZE;

\echo '==== Row counts ===='
SELECT 'departments' AS table_name, COUNT(*) FROM departments
UNION ALL SELECT 'doctors', COUNT(*) FROM doctors
UNION ALL SELECT 'patients', COUNT(*) FROM patients
UNION ALL SELECT 'appointments', COUNT(*) FROM appointments
UNION ALL SELECT 'consultations', COUNT(*) FROM consultations
UNION ALL SELECT 'medications', COUNT(*) FROM medications
UNION ALL SELECT 'prescriptions', COUNT(*) FROM prescriptions
UNION ALL SELECT 'bills', COUNT(*) FROM bills
UNION ALL SELECT 'bill_items', COUNT(*) FROM bill_items
UNION ALL SELECT 'payments', COUNT(*) FROM payments;
