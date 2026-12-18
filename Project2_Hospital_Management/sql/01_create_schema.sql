-- =====================================================================
-- CPEN 211 Project 2 - Hospital Management and Patient Record System
-- File 01: Database + schema (Task 1). Normalised to 3NF.
-- Run with:  psql -d postgres -f sql/01_create_schema.sql
-- NOTE: indexes on foreign keys are deliberately NOT created here; they are
--       added in 04_indexing_performance.sql so the before/after can be measured.
-- =====================================================================

SELECT 'CREATE DATABASE hospital_db'
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'hospital_db')
\gexec

\c hospital_db

-- ---------------------------------------------------------------------
-- MEDICAL DEPARTMENTS
-- ---------------------------------------------------------------------
CREATE TABLE departments (
    department_id    SERIAL       PRIMARY KEY,
    department_name  VARCHAR(80)  NOT NULL UNIQUE,
    location         VARCHAR(80)  NOT NULL,
    phone_extension  VARCHAR(10)  UNIQUE
);

-- ---------------------------------------------------------------------
-- DOCTORS
--   db_username links a doctor to their PostgreSQL login (used by
--   row-level security so a doctor only sees their own consultations).
-- ---------------------------------------------------------------------
CREATE TABLE doctors (
    doctor_id        SERIAL        PRIMARY KEY,
    staff_number     VARCHAR(12)   NOT NULL UNIQUE,
    first_name       VARCHAR(50)   NOT NULL,
    last_name        VARCHAR(50)   NOT NULL,
    specialization   VARCHAR(80)   NOT NULL,
    email            VARCHAR(100)  NOT NULL UNIQUE CHECK (email LIKE '%@%'),
    phone            VARCHAR(20)   NOT NULL,
    consultation_fee NUMERIC(10,2) NOT NULL CHECK (consultation_fee >= 0),
    hire_date        DATE          NOT NULL,
    is_active        BOOLEAN       NOT NULL DEFAULT TRUE,
    db_username      VARCHAR(63)   UNIQUE,
    department_id    INT           NOT NULL REFERENCES departments(department_id)
                                   ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- PATIENTS  (synthetic data only)
--   Duplicate registrations are blocked by UNIQUE hospital number,
--   UNIQUE Ghana Card / NHIS numbers, and UNIQUE(name, dob, phone).
-- ---------------------------------------------------------------------
CREATE TABLE patients (
    patient_id        SERIAL       PRIMARY KEY,
    hospital_number   VARCHAR(12)  NOT NULL UNIQUE,         -- e.g. HSP0000123
    first_name        VARCHAR(50)  NOT NULL,
    last_name         VARCHAR(50)  NOT NULL,
    gender            CHAR(1)      NOT NULL CHECK (gender IN ('M', 'F')),
    date_of_birth     DATE         NOT NULL CHECK (date_of_birth <= CURRENT_DATE),
    phone             VARCHAR(20)  NOT NULL,
    email             VARCHAR(100) UNIQUE CHECK (email LIKE '%@%'),
    address           VARCHAR(150),
    ghana_card_number VARCHAR(20)  UNIQUE,
    nhis_number       VARCHAR(20)  UNIQUE,
    blood_group       VARCHAR(3)   CHECK (blood_group IN ('A+','A-','B+','B-','AB+','AB-','O+','O-')),
    emergency_contact_name  VARCHAR(100),
    emergency_contact_phone VARCHAR(20),
    registered_at     TIMESTAMP    NOT NULL DEFAULT now(),
    CONSTRAINT uq_patient_identity UNIQUE (first_name, last_name, date_of_birth, phone)
);

-- ---------------------------------------------------------------------
-- APPOINTMENTS
-- ---------------------------------------------------------------------
CREATE TABLE appointments (
    appointment_id   SERIAL       PRIMARY KEY,
    patient_id       INT          NOT NULL REFERENCES patients(patient_id)
                                  ON UPDATE CASCADE ON DELETE RESTRICT,
    doctor_id        INT          NOT NULL REFERENCES doctors(doctor_id)
                                  ON UPDATE CASCADE ON DELETE RESTRICT,
    scheduled_at     TIMESTAMP    NOT NULL,
    reason           VARCHAR(200),
    status           VARCHAR(12)  NOT NULL DEFAULT 'Scheduled'
                     CHECK (status IN ('Scheduled', 'Completed', 'Cancelled', 'No-Show')),
    created_at       TIMESTAMP    NOT NULL DEFAULT now()
);

-- A doctor cannot have two active appointments in the same time slot
-- (cancelled appointments free the slot). Fixes "inconsistent appointment records".
CREATE UNIQUE INDEX uq_doctor_slot ON appointments (doctor_id, scheduled_at)
    WHERE status <> 'Cancelled';

-- ---------------------------------------------------------------------
-- CONSULTATIONS  (1:1 with a completed appointment)
-- ---------------------------------------------------------------------
CREATE TABLE consultations (
    consultation_id   SERIAL       PRIMARY KEY,
    appointment_id    INT          NOT NULL UNIQUE REFERENCES appointments(appointment_id)
                                   ON UPDATE CASCADE ON DELETE RESTRICT,
    consultation_date TIMESTAMP    NOT NULL,
    symptoms          TEXT,
    diagnosis         VARCHAR(200) NOT NULL,
    notes             TEXT,
    temperature_c     NUMERIC(4,1) CHECK (temperature_c BETWEEN 30 AND 45),
    blood_pressure    VARCHAR(7)   CHECK (blood_pressure ~ '^[0-9]{2,3}/[0-9]{2,3}$')
);

-- ---------------------------------------------------------------------
-- MEDICATIONS (drug catalogue) and PRESCRIPTIONS (M:N consultation-medication)
-- ---------------------------------------------------------------------
CREATE TABLE medications (
    medication_id    SERIAL        PRIMARY KEY,
    medication_name  VARCHAR(80)   NOT NULL,
    dosage_form      VARCHAR(20)   NOT NULL CHECK (dosage_form IN ('Tablet','Capsule','Syrup','Injection','Cream','Inhaler')),
    strength         VARCHAR(20)   NOT NULL,
    unit_price       NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
    CONSTRAINT uq_medication UNIQUE (medication_name, dosage_form, strength)
);

CREATE TABLE prescriptions (
    prescription_id  SERIAL       PRIMARY KEY,
    consultation_id  INT          NOT NULL REFERENCES consultations(consultation_id)
                                  ON UPDATE CASCADE ON DELETE CASCADE,
    medication_id    INT          NOT NULL REFERENCES medications(medication_id)
                                  ON UPDATE CASCADE ON DELETE RESTRICT,
    dosage           VARCHAR(50)  NOT NULL,     -- e.g. '1 tablet'
    frequency        VARCHAR(50)  NOT NULL,     -- e.g. 'twice daily'
    duration_days    SMALLINT     NOT NULL CHECK (duration_days BETWEEN 1 AND 365),
    quantity         SMALLINT     NOT NULL CHECK (quantity > 0),
    CONSTRAINT uq_prescription UNIQUE (consultation_id, medication_id)
);

-- ---------------------------------------------------------------------
-- BILLS (one per consultation) and BILL_ITEMS (line items)
--   amount_paid is maintained by the payment transaction (Task 4);
--   balance and status are GENERATED so they can never disagree with it.
-- ---------------------------------------------------------------------
CREATE TABLE bills (
    bill_id          SERIAL        PRIMARY KEY,
    patient_id       INT           NOT NULL REFERENCES patients(patient_id)
                                   ON UPDATE CASCADE ON DELETE RESTRICT,
    consultation_id  INT           UNIQUE REFERENCES consultations(consultation_id)
                                   ON UPDATE CASCADE ON DELETE RESTRICT,
    bill_date        DATE          NOT NULL DEFAULT CURRENT_DATE,
    total_amount     NUMERIC(10,2) NOT NULL CHECK (total_amount >= 0),
    amount_paid      NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (amount_paid >= 0),
    balance          NUMERIC(10,2) GENERATED ALWAYS AS (total_amount - amount_paid) STORED,
    status           VARCHAR(15)   GENERATED ALWAYS AS (
                         CASE WHEN amount_paid = 0            THEN 'Unpaid'
                              WHEN amount_paid < total_amount THEN 'Partially Paid'
                              ELSE 'Paid' END) STORED,
    CONSTRAINT chk_not_overpaid CHECK (amount_paid <= total_amount)
);

CREATE TABLE bill_items (
    bill_item_id     SERIAL        PRIMARY KEY,
    bill_id          INT           NOT NULL REFERENCES bills(bill_id)
                                   ON UPDATE CASCADE ON DELETE CASCADE,
    item_type        VARCHAR(15)   NOT NULL CHECK (item_type IN ('Consultation','Medication','Laboratory','Procedure')),
    description      VARCHAR(150)  NOT NULL,
    quantity         SMALLINT      NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price       NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
    line_total       NUMERIC(10,2) GENERATED ALWAYS AS (quantity * unit_price) STORED
);

-- ---------------------------------------------------------------------
-- PAYMENTS
--   payment_reference is UNIQUE: the same MoMo/card/receipt reference can
--   never be processed twice (prevents duplicate payment processing).
-- ---------------------------------------------------------------------
CREATE TABLE payments (
    payment_id        SERIAL        PRIMARY KEY,
    bill_id           INT           NOT NULL REFERENCES bills(bill_id)
                                    ON UPDATE CASCADE ON DELETE RESTRICT,
    amount            NUMERIC(10,2) NOT NULL CHECK (amount > 0),
    payment_method    VARCHAR(15)   NOT NULL CHECK (payment_method IN ('Cash','Mobile Money','Card','NHIS','Bank Transfer')),
    payment_reference VARCHAR(40)   NOT NULL UNIQUE,
    paid_at           TIMESTAMP     NOT NULL DEFAULT now(),
    received_by       VARCHAR(63)   NOT NULL DEFAULT current_user
);
