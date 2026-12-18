"""Draws docs/ER_diagram.svg for Project 2.   python3 tools/draw_erd.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "_shared_tools"))
from erd_svg import render  # noqa: E402

C1, C2, C3 = 40, 540, 1040
E = [
    dict(name="DEPARTMENTS", x=C1, y=80, attrs=[
        ("PK", "department_id", "serial"), ("UK", "department_name", "varchar(80)"),
        ("", "location", "varchar(80)"), ("UK", "phone_extension", "varchar(10)")]),
    dict(name="DOCTORS", x=C2, y=80, attrs=[
        ("PK", "doctor_id", "serial"), ("UK", "staff_number", "varchar(12)"),
        ("", "first_name", "varchar(50)"), ("", "last_name", "varchar(50)"),
        ("", "specialization", "varchar(80)"), ("UK", "email", "varchar(100)"),
        ("", "phone", "varchar(20)"), ("", "consultation_fee", "numeric(10,2)"),
        ("", "hire_date", "date"), ("", "is_active", "boolean"),
        ("UK", "db_username", "varchar(63)"), ("FK", "department_id", "int")]),
    dict(name="PATIENTS", x=C3, y=80, attrs=[
        ("PK", "patient_id", "serial"), ("UK", "hospital_number", "varchar(12)"),
        ("", "first_name", "varchar(50)"), ("", "last_name", "varchar(50)"),
        ("", "gender", "char(1)"), ("", "date_of_birth", "date"),
        ("", "phone", "varchar(20)"), ("UK", "email", "varchar(100)"),
        ("", "address", "varchar(150)"), ("UK", "ghana_card_number", "varchar(20)"),
        ("UK", "nhis_number", "varchar(20)"), ("", "blood_group", "varchar(3)"),
        ("", "emergency_contact_name", "varchar(100)"), ("", "emergency_contact_phone", "varchar(20)"),
        ("", "registered_at", "timestamp")]),
    dict(name="APPOINTMENTS", x=C2, y=470, attrs=[
        ("PK", "appointment_id", "serial"), ("FK", "patient_id", "int"),
        ("FK", "doctor_id", "int"), ("", "scheduled_at", "timestamp"),
        ("", "reason", "varchar(200)"), ("", "status", "varchar(12)"),
        ("", "created_at", "timestamp")]),
    dict(name="CONSULTATIONS", x=C2, y=760, attrs=[
        ("PK", "consultation_id", "serial"), ("FK", "appointment_id (unique)", "int"),
        ("", "consultation_date", "timestamp"), ("", "symptoms", "text"),
        ("", "diagnosis", "varchar(200)"), ("", "notes", "text"),
        ("", "temperature_c", "numeric(4,1)"), ("", "blood_pressure", "varchar(7)")]),
    dict(name="PRESCRIPTIONS", x=C1, y=760, colour="#7a4f9a", attrs=[
        ("PK", "prescription_id", "serial"), ("FK", "consultation_id", "int"),
        ("FK", "medication_id", "int"), ("", "dosage", "varchar(50)"),
        ("", "frequency", "varchar(50)"), ("", "duration_days", "smallint"),
        ("", "quantity", "smallint")]),
    dict(name="MEDICATIONS", x=C1, y=470, attrs=[
        ("PK", "medication_id", "serial"), ("", "medication_name", "varchar(80)"),
        ("", "dosage_form", "varchar(20)"), ("", "strength", "varchar(20)"),
        ("", "unit_price", "numeric(10,2)")]),
    dict(name="BILLS", x=C3, y=760, attrs=[
        ("PK", "bill_id", "serial"), ("FK", "patient_id", "int"),
        ("FK", "consultation_id (unique)", "int"), ("", "bill_date", "date"),
        ("", "total_amount", "numeric(10,2)"), ("", "amount_paid", "numeric(10,2)"),
        ("", "balance (generated)", "numeric(10,2)"), ("", "status (generated)", "varchar(15)")]),
    dict(name="BILL_ITEMS", x=C2, y=1090, attrs=[
        ("PK", "bill_item_id", "serial"), ("FK", "bill_id", "int"),
        ("", "item_type", "varchar(15)"), ("", "description", "varchar(150)"),
        ("", "quantity", "smallint"), ("", "unit_price", "numeric(10,2)"),
        ("", "line_total (generated)", "numeric(10,2)")]),
    dict(name="PAYMENTS", x=C3, y=1090, attrs=[
        ("PK", "payment_id", "serial"), ("FK", "bill_id", "int"),
        ("", "amount", "numeric(10,2)"), ("", "payment_method", "varchar(15)"),
        ("UK", "payment_reference", "varchar(40)"), ("", "paid_at", "timestamp"),
        ("", "received_by", "varchar(63)")]),
]
R = [
    dict(**{"from": "DEPARTMENTS", "to": "DOCTORS"}, label="employs", from_card="1", to_card="0..*"),
    dict(**{"from": "DOCTORS", "to": "APPOINTMENTS"}, label="attends", from_card="1", to_card="0..*"),
    dict(**{"from": "PATIENTS", "to": "APPOINTMENTS"}, label="books", from_card="1", to_card="0..*"),
    dict(**{"from": "APPOINTMENTS", "to": "CONSULTATIONS"}, label="results in (1:1)", from_card="1", to_card="0..1"),
    dict(**{"from": "CONSULTATIONS", "to": "PRESCRIPTIONS"}, label="orders", from_card="1", to_card="0..*"),
    dict(**{"from": "MEDICATIONS", "to": "PRESCRIPTIONS"}, label="prescribed in", from_card="1", to_card="0..*"),
    dict(**{"from": "CONSULTATIONS", "to": "BILLS"}, label="billed as (1:1)", from_card="0..1", to_card="0..1"),
    dict(**{"from": "PATIENTS", "to": "BILLS"}, label="owes", from_card="1", to_card="0..*"),
    dict(**{"from": "BILLS", "to": "BILL_ITEMS"}, label="itemised in", from_card="1", to_card="1..*"),
    dict(**{"from": "BILLS", "to": "PAYMENTS"}, label="settled by", from_card="1", to_card="0..*"),
]
svg = render("CPEN 211 Project 2: hospital_db ER Diagram", E, R, width=1380, height=1300,
             subtitle="PRESCRIPTIONS (purple) resolves the many-to-many CONSULTATIONS-MEDICATIONS relationship")
out = HERE.parent / "docs" / "ER_diagram.svg"
out.write_text(svg)
print("Wrote", out)
