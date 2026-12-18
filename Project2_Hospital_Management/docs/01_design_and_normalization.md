# Project 2: Database Design, ER Diagram and Normalization (Task 1)
**Hospital Management and Patient Record System: `hospital_db`**

![ER diagram](ER_diagram.svg)

## 1. How the design answers the hospital's problems

| Problem in the brief | Design response |
|---|---|
| Difficulty retrieving patient records | Every record hangs off `patient_id`. Indexes on patient lookups (see the indexing report) |
| Duplicate patient registrations | `UNIQUE` hospital number, Ghana Card number, NHIS number and (name, date of birth, phone) |
| Slow database queries | Indexes measured with `EXPLAIN ANALYZE` (Task 3). Queries ran up to 3,000× faster |
| Inconsistent appointment records | Status `CHECK` list. A doctor cannot be double-booked (partial unique index `uq_doctor_slot`). A consultation must belong to exactly one appointment |
| Unauthorized access to sensitive information | Three roles, column-level grants and row-level security (Task 5) |
| Difficulty tracking payments | `payments` table with a unique reference. `balance` and `status` are generated, so they are always correct |
| Poor backup procedures | Scripted `pg_dump` / `pg_restore` with verification (Task 5) |

## 2. Entities

| Table | Purpose | Key constraints |
|---|---|---|
| `departments` | Medical departments (OPD, Paediatrics, …) | PK; UNIQUE name, extension |
| `doctors` | Doctor registration | PK; UNIQUE staff no., email, db_username; FK department; CHECK fee ≥ 0 |
| `patients` | Patient registration (synthetic data) | PK; UNIQUE hospital no., Ghana Card, NHIS, email, (name, DOB, phone); CHECK gender, blood group, DOB ≤ today |
| `appointments` | Appointment scheduling | PK; FK patient, doctor; CHECK status ∈ {Scheduled, Completed, Cancelled, No-Show}; partial UNIQUE (doctor, time) for active bookings |
| `consultations` | What happened in the consulting room | PK; FK + UNIQUE appointment (1:1); CHECK temperature 30–45 °C, BP format |
| `medications` | Drug catalogue and prices | PK; UNIQUE (name, form, strength); CHECK price ≥ 0 |
| `prescriptions` | Drugs ordered in a consultation (junction table) | PK; FK consultation, medication; UNIQUE (consultation, medication); CHECK qty > 0 |
| `bills` | Medical billing (one per consultation) | PK; FK patient; FK + UNIQUE consultation; CHECK paid ≤ total; GENERATED balance, status |
| `bill_items` | Lines on a bill | PK; FK bill; GENERATED line_total |
| `payments` | Payment processing | PK; FK bill; UNIQUE payment_reference; CHECK amount > 0, method list |

## 3. Relationships and cardinality

| Relationship | Type |
|---|---|
| Department 1 → 0..* Doctors | one-to-many |
| Patient 1 → 0..* Appointments ← 0..* 1 Doctor | Patient ↔ Doctor is **many-to-many**, resolved by `appointments` |
| Appointment 1 → 0..1 Consultation | **one-to-one** |
| Consultation ↔ Medication | **many-to-many**, resolved by `prescriptions` |
| Consultation 0..1 → 0..1 Bill | **one-to-one** (a bill may also be for a procedure with no consultation) |
| Patient 1 → 0..* Bills; Bill 1 → 1..* Bill items; Bill 1 → 0..* Payments | one-to-many |

## 4. Normalization to 3NF

**Functional dependencies (main ones)**
- `patient_id → hospital_number, names, gender, date_of_birth, phone, email, address, ghana_card_number, nhis_number, blood_group, emergency contact`
- `doctor_id → staff_number, names, specialization, email, phone, consultation_fee, department_id`
- `department_id → department_name, location, phone_extension`
- `appointment_id → patient_id, doctor_id, scheduled_at, reason, status`
- `consultation_id → appointment_id, consultation_date, diagnosis, …`; `appointment_id → consultation_id` (1:1)
- `(consultation_id, medication_id) → dosage, frequency, duration_days, quantity`
- `medication_id → name, form, strength, unit_price`
- `bill_id → patient_id, consultation_id, bill_date, total_amount, amount_paid`
- `payment_reference → payment_id → bill_id, amount, method, paid_at`

**1NF.** Every column is atomic. A consultation's several drugs are stored as several `prescriptions` rows, not a list. A bill's lines are stored as `bill_items` rows. Every table has a primary key.

**2NF.** The only natural composite key is `(consultation_id, medication_id)` in `prescriptions`. Its non-key columns (dosage, frequency, days, quantity) describe *that drug in that consultation*, so they depend on the whole key. The drug's name and price depend on `medication_id` alone, so they live in `medications`.

**3NF.** No non-key column depends on another non-key column:
- A doctor's department name is not stored in `doctors`, only `department_id`.
- A patient's name is not stored in `appointments`, `bills` or `payments`, only `patient_id`.
- The patient on a consultation is reached through its appointment and is not copied into `consultations`.
- `balance`, `status` and `line_total` are **generated columns**. PostgreSQL computes them, so they can never contradict the values they come from.

**Deliberate, controlled redundancy.** `bills.amount_paid` equals the sum of that bill's `payments`. The brief explicitly asks the payment transaction to "update the outstanding balance", so the column is kept and is only changed inside the same transaction that inserts the payment (`process_payment`). A consistency check in `sql/05_transactions.sql` proves that `amount_paid` equals the sum of payments for **every** bill (result: 0 mismatches).

## 5. Data
All data is synthetic and generated deterministically by `sql/02_seed_data.sql`:

| Table | Rows |
|---|---|
| departments | 8 |
| doctors | 24 |
| medications | 20 |
| patients | 20,000 |
| appointments | 200,000 (Jan 2025 – Dec 2026) |
| consultations | ≈156,600 |
| prescriptions | ≈235,000 |
| bills | ≈156,600 |
| bill_items | ≈391,500 |
| payments | ≈143,900 |

The large volume is there so that the indexing tests in Task 3 are meaningful.
