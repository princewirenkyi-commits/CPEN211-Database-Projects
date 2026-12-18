"""Draws docs/ER_diagram.svg for Project 1.   python3 tools/draw_erd.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "_shared_tools"))
from erd_svg import render  # noqa: E402

E = [
    dict(name="PROGRAMMES", x=40, y=80, attrs=[
        ("PK", "programme_id", "serial"), ("UK", "programme_code", "varchar(10)"),
        ("UK", "programme_name", "varchar(120)"), ("", "degree_type", "varchar(10)"),
        ("", "duration_years", "smallint"), ("FK", "department_id", "int")]),
    dict(name="DEPARTMENTS", x=540, y=80, attrs=[
        ("PK", "department_id", "serial"), ("UK", "department_code", "varchar(10)"),
        ("UK", "department_name", "varchar(100)"), ("", "faculty", "varchar(100)"),
        ("", "office_location", "varchar(100)"), ("", "phone", "varchar(20)"),
        ("UK", "email", "varchar(100)"), ("FK", "head_lecturer_id (unique)", "int")]),
    dict(name="LECTURERS", x=1040, y=80, attrs=[
        ("PK", "lecturer_id", "serial"), ("UK", "staff_number", "varchar(10)"),
        ("", "title", "varchar(10)"), ("", "first_name", "varchar(50)"),
        ("", "last_name", "varchar(50)"), ("UK", "email", "varchar(100)"),
        ("", "phone", "varchar(20)"), ("", "academic_rank", "varchar(30)"),
        ("", "hire_date", "date"), ("FK", "department_id", "int")]),
    dict(name="STUDENTS", x=40, y=420, attrs=[
        ("PK", "student_id", "int (8-digit)"), ("", "first_name", "varchar(50)"),
        ("", "last_name", "varchar(50)"), ("", "other_names", "varchar(50)"),
        ("", "gender", "char(1)"), ("", "date_of_birth", "date"),
        ("UK", "email", "varchar(100)"), ("", "phone", "varchar(20)"),
        ("FK", "programme_id", "int"), ("", "current_level", "smallint"),
        ("", "admission_year", "smallint"), ("", "status", "varchar(15)")]),
    dict(name="COURSES", x=540, y=420, attrs=[
        ("PK", "course_id", "serial"), ("UK", "course_code", "varchar(10)"),
        ("", "course_title", "varchar(120)"), ("", "credit_hours", "smallint"),
        ("", "course_level", "smallint"), ("", "course_type", "varchar(10)"),
        ("FK", "department_id", "int")]),
    dict(name="COURSE_ALLOCATIONS", x=1040, y=420, colour="#7a4f9a", attrs=[
        ("PK", "allocation_id", "serial"), ("FK", "course_id", "int"),
        ("FK", "lecturer_id", "int"), ("FK", "semester_id", "int"),
        ("", "role", "varchar(15)")]),
    dict(name="REGISTRATIONS", x=540, y=760, colour="#7a4f9a", attrs=[
        ("PK", "registration_id", "serial"), ("FK", "student_id", "int"),
        ("FK", "course_id", "int"), ("FK", "semester_id", "int"),
        ("", "registration_date", "date"), ("", "status", "varchar(10)")]),
    dict(name="SEMESTERS", x=1040, y=760, attrs=[
        ("PK", "semester_id", "serial"), ("", "academic_year", "varchar(9)"),
        ("", "semester_number", "smallint"), ("", "start_date", "date"),
        ("", "end_date", "date"), ("", "registration_deadline", "date")]),
    dict(name="RESULTS", x=540, y=1040, attrs=[
        ("PK", "result_id", "serial"), ("FK", "registration_id (unique)", "int"),
        ("", "class_score  (0-40)", "numeric(5,2)"), ("", "exam_score  (0-60)", "numeric(5,2)"),
        ("", "total_score (generated)", "numeric(5,2)"), ("", "date_recorded", "date")]),
    dict(name="GRADE_SCALE", x=40, y=1040, colour="#5b6b73", attrs=[
        ("PK", "grade", "varchar(2)"), ("UK", "min_score", "numeric(5,2)"),
        ("UK", "max_score", "numeric(5,2)"), ("", "grade_point", "numeric(3,2)"),
        ("", "remark", "varchar(20)")]),
]

R = [
    dict(**{"from": "DEPARTMENTS", "to": "PROGRAMMES"}, label="offers", from_card="1", to_card="0..*"),
    dict(**{"from": "DEPARTMENTS", "to": "LECTURERS"}, label="employs", from_card="1", to_card="0..*", offset=-22),
    dict(**{"from": "DEPARTMENTS", "to": "LECTURERS"}, label="headed by (1:1)", from_card="0..1", to_card="0..1", offset=22),
    dict(**{"from": "DEPARTMENTS", "to": "COURSES"}, label="owns", from_card="1", to_card="0..*"),
    dict(**{"from": "PROGRAMMES", "to": "STUDENTS"}, label="enrols", from_card="1", to_card="0..*"),
    dict(**{"from": "STUDENTS", "to": "REGISTRATIONS"}, label="makes", from_card="1", to_card="0..*"),
    dict(**{"from": "COURSES", "to": "REGISTRATIONS"}, label="taken in", from_card="1", to_card="0..*"),
    dict(**{"from": "SEMESTERS", "to": "REGISTRATIONS"}, label="during", from_card="1", to_card="0..*"),
    dict(**{"from": "REGISTRATIONS", "to": "RESULTS"}, label="earns (1:1)", from_card="1", to_card="0..1"),
    dict(**{"from": "GRADE_SCALE", "to": "RESULTS"}, label="grades by score range", from_card="1", to_card="0..*", dashed=True),
    dict(**{"from": "LECTURERS", "to": "COURSE_ALLOCATIONS"}, label="assigned", from_card="1", to_card="0..*"),
    dict(**{"from": "COURSES", "to": "COURSE_ALLOCATIONS"}, label="taught via", from_card="1", to_card="0..*"),
    dict(**{"from": "SEMESTERS", "to": "COURSE_ALLOCATIONS"}, label="in", from_card="1", to_card="0..*"),
]

svg = render("CPEN 211 Project 1: university_db ER Diagram", E, R, width=1380, height=1250,
             subtitle="Purple boxes are junction tables that resolve the many-to-many relationships "
                      "(Student-Course = REGISTRATIONS, Lecturer-Course = COURSE_ALLOCATIONS)")
out = HERE.parent / "docs" / "ER_diagram.svg"
out.write_text(svg)
print("Wrote", out)
