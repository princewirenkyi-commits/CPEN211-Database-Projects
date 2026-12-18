"""
Generates sql/02_insert_data.sql for Project 1 (fictional sample data).
Deterministic: the same file is produced every time (fixed random seed).

    python3 tools/generate_sample_data.py
"""
import random
from datetime import date, timedelta
from pathlib import Path

random.seed(211)
OUT = Path(__file__).resolve().parent.parent / "sql" / "02_insert_data.sql"


def q(s):
    return "NULL" if s is None else "'" + str(s).replace("'", "''") + "'"


departments = [
    # code, name, faculty, office, phone, email
    ("CPEN", "Computer Engineering", "School of Engineering Sciences", "Engineering Block A, Rm 3.1", "0302-213-001", "cpen@ug.edu.gh"),
    ("BMEN", "Biomedical Engineering", "School of Engineering Sciences", "Engineering Block B, Rm 2.4", "0302-213-002", "bmen@ug.edu.gh"),
    ("FPEN", "Food Process Engineering", "School of Engineering Sciences", "Engineering Block C, Rm 1.2", "0302-213-003", "fpen@ug.edu.gh"),
    ("MTEN", "Materials Science and Engineering", "School of Engineering Sciences", "Engineering Block D, Rm 2.1", "0302-213-004", "mten@ug.edu.gh"),
    ("AREN", "Agricultural Engineering", "School of Engineering Sciences", "Engineering Block E, Rm 1.5", "0302-213-005", "aren@ug.edu.gh"),
    ("MATH", "Mathematics", "School of Physical and Mathematical Sciences", "Maths Building, Rm 1.1", "0302-213-006", "maths@ug.edu.gh"),
]

programmes = [
    ("BSCPE", "BSc Computer Engineering", "BSc", 4, 1),
    ("BSBME", "BSc Biomedical Engineering", "BSc", 4, 2),
    ("BSFPE", "BSc Food Process Engineering", "BSc", 4, 3),
    ("BSMSE", "BSc Materials Science and Engineering", "BSc", 4, 4),
    ("BSAGE", "BSc Agricultural Engineering", "BSc", 4, 5),
    ("BSMTH", "BSc Mathematics", "BSc", 4, 6),
]

# staff_no, title, first, last, rank, hire_date, dept
lecturers = [
    ("UG1001", "Dr", "Kwame", "Asante", "Senior Lecturer", "2012-08-01", 1),
    ("UG1002", "Prof", "Abena", "Owusu", "Professor", "2005-01-15", 1),
    ("UG1003", "Mr", "Kofi", "Mensah", "Lecturer", "2018-09-01", 1),
    ("UG1004", "Dr", "Akosua", "Boateng", "Senior Lecturer", "2011-03-10", 2),
    ("UG1005", "Dr", "Yaw", "Darko", "Lecturer", "2016-08-20", 2),
    ("UG1006", "Prof", "Efua", "Quaye", "Associate Professor", "2008-02-01", 3),
    ("UG1007", "Dr", "Kojo", "Antwi", "Lecturer", "2019-01-07", 3),
    ("UG1008", "Dr", "Ama", "Sarpong", "Senior Lecturer", "2010-10-01", 4),
    ("UG1009", "Mr", "Kwabena", "Frimpong", "Assistant Lecturer", "2022-09-01", 4),
    ("UG1010", "Dr", "Adwoa", "Nyarko", "Lecturer", "2017-05-15", 5),
    ("UG1011", "Prof", "Nii", "Tetteh", "Professor", "2003-08-01", 6),
    ("UG1012", "Dr", "Esi", "Addo", "Senior Lecturer", "2013-01-20", 6),
]
heads = {1: 2, 2: 4, 3: 6, 4: 8, 5: 10, 6: 11}  # dept -> lecturer

# code, title, credits, level, type, dept
courses = [
    ("CPEN 201", "Introduction to Computer Engineering", 3, 200, "Core", 1),     # 1
    ("CPEN 203", "Digital Circuits", 3, 200, "Core", 1),                         # 2
    ("CPEN 211", "Database System Design", 3, 200, "Core", 1),                   # 3
    ("CPEN 213", "Discrete Mathematics", 3, 200, "Core", 1),                     # 4
    ("CPEN 215", "C++ Programming", 3, 200, "Core", 1),                          # 5
    ("BMEN 201", "Human Anatomy for Engineers", 3, 200, "Core", 2),              # 6
    ("BMEN 203", "Biomaterials I", 2, 200, "Elective", 2),                       # 7
    ("FPEN 201", "Food Chemistry", 3, 200, "Core", 3),                           # 8
    ("FPEN 203", "Unit Operations I", 3, 200, "Core", 3),                        # 9
    ("MTEN 201", "Structure of Materials", 3, 200, "Core", 4),                   # 10
    ("MTEN 203", "Thermodynamics of Materials", 3, 200, "Core", 4),              # 11
    ("AREN 201", "Farm Power and Machinery", 3, 200, "Core", 5),                 # 12
    ("AREN 203", "Soil and Water Engineering", 2, 200, "Elective", 5),           # 13
    ("MATH 223", "Calculus II", 3, 200, "Core", 6),                              # 14
    ("MATH 225", "Linear Algebra", 3, 200, "Core", 6),                           # 15
    ("UGRC 220", "Introduction to African Studies", 3, 200, "Core", 6),          # 16
]
course_lecturer = {1: 1, 2: 3, 3: 2, 4: 1, 5: 3, 6: 4, 7: 5, 8: 6, 9: 7,
                   10: 8, 11: 9, 12: 10, 13: 10, 14: 11, 15: 12, 16: 12}

semesters = [
    ("2025/2026", 1, "2025-08-11", "2025-12-12", "2025-08-29"),
    ("2025/2026", 2, "2026-01-19", "2026-05-22", "2026-02-06"),
    ("2026/2027", 1, "2026-08-10", "2026-12-18", "2026-08-28"),
]

first_m = ["Kwame", "Kofi", "Yaw", "Kwabena", "Kojo", "Kwaku", "Kwesi", "Nana", "Elikem", "Selorm",
           "Fiifi", "Ebo", "Nii", "Akwasi", "Jojo", "Mawuli"]
first_f = ["Ama", "Akosua", "Abena", "Adwoa", "Efua", "Esi", "Akua", "Yaa", "Afua", "Dzifa",
           "Naa", "Adjoa", "Enyonam", "Aseye", "Maame", "Serwaa"]
lasts = ["Mensah", "Owusu", "Boateng", "Asante", "Agyeman", "Osei", "Appiah", "Amoah", "Ofori",
         "Kumi", "Adjei", "Badu", "Gyamfi", "Acheampong", "Opoku", "Lamptey", "Quartey", "Dogbe",
         "Ansah", "Bonsu", "Nkansah", "Tagoe", "Annan", "Kuffour"]

students = []
used = set()
# 32 students: programme spread weighted toward Computer Engineering
prog_cycle = [1] * 10 + [2] * 5 + [3] * 5 + [4] * 5 + [5] * 4 + [6] * 3
for i, prog in enumerate(prog_cycle):
    while True:
        g = random.choice("MF")
        fn = random.choice(first_m if g == "M" else first_f)
        ln = random.choice(lasts)
        if (fn, ln) not in used:
            used.add((fn, ln))
            break
    sid = 22400000 + random.randint(10000, 99999)
    while any(s[0] == sid for s in students):
        sid += 1
    dob = date(2003, 1, 1) + timedelta(days=random.randint(0, 3 * 365))
    email = f"{fn.lower()}.{ln.lower()}{sid % 1000:03d}@st.ug.edu.gh"
    phone = f"024{random.randint(1000000, 9999999)}"
    status = "Active"
    students.append((sid, fn, ln, None, g, dob.isoformat(), email, phone, prog, 200, 2025, status))
# make one student Deferred (still in the table, no registrations)
students[-1] = students[-1][:-1] + ("Deferred",)

# ---- registrations --------------------------------------------------
dept_courses = {d: [i + 1 for i, c in enumerate(courses) if c[5] == d] for d in range(1, 7)}
sem1_plan = {  # programme -> course ids, semester 1 (2025/2026)
    1: [1, 2, 4, 14], 2: [6, 7, 14, 16], 3: [8, 9, 14], 4: [10, 11, 14],
    5: [12, 13, 14], 6: [14, 15, 16],
}
sem2_plan = {  # semester 2 (2025/2026)
    1: [3, 5, 15], 2: [15, 4], 3: [16], 4: [16], 5: [16], 6: [4],
}
sem3_plan = {  # semester 1 (2026/2027) - current, results not yet out
    1: [16], 2: [13], 3: [15], 4: [15], 5: [15], 6: [5],
}

registrations = []  # (student, course, semester, date)
no_reg = {students[-1][0], students[-2][0]}  # 2 students with no registrations (Task 4 Q6)
for s in students:
    sid, prog = s[0], s[8]
    if sid in no_reg:
        continue
    for c in sem1_plan[prog]:
        registrations.append((sid, c, 1, "2025-08-" + str(random.randint(12, 28))))
    # roughly 2 in 3 students also take semester-2 courses
    if random.random() < 0.7:
        for c in sem2_plan[prog]:
            registrations.append((sid, c, 2, "2026-01-" + str(random.randint(20, 31))))
    if random.random() < 0.5:
        for c in sem3_plan[prog]:
            registrations.append((sid, c, 3, "2026-08-" + str(random.randint(11, 27))))

results = []  # (registration_no, class, exam, date)
for idx, (sid, c, sem, _) in enumerate(registrations, start=1):
    if sem == 3:
        continue  # current semester - no results yet
    ability = (sid % 37) / 37  # stable per-student ability
    cls = round(min(40, max(8, random.gauss(26 + 10 * ability, 5))), 1)
    exm = round(min(60, max(10, random.gauss(34 + 16 * ability, 9))), 1)
    results.append((idx, cls, exm, "2025-12-20" if sem == 1 else "2026-05-30"))

# ---- write SQL -------------------------------------------------------
L = []
L.append("-- =====================================================================")
L.append("-- CPEN 211 Project 1 - File 02: Sample data (Task 3)")
L.append("-- All people in this file are FICTIONAL. Generated by tools/generate_sample_data.py")
L.append("-- Run with:  psql -d university_db -f sql/02_insert_data.sql")
L.append("-- =====================================================================\n")
L.append("BEGIN;\n")

L.append("-- Departments (head is set after lecturers exist)")
L.append("INSERT INTO departments (department_code, department_name, faculty, office_location, phone, email) VALUES")
L.append(",\n".join("  (" + ", ".join(q(x) for x in d) + ")" for d in departments) + ";\n")

L.append("INSERT INTO programmes (programme_code, programme_name, degree_type, duration_years, department_id) VALUES")
L.append(",\n".join(f"  ({q(p[0])}, {q(p[1])}, {q(p[2])}, {p[3]}, {p[4]})" for p in programmes) + ";\n")

L.append("INSERT INTO lecturers (staff_number, title, first_name, last_name, email, phone, academic_rank, hire_date, department_id) VALUES")
rows = []
for i, l in enumerate(lecturers):
    email = f"{l[2][0].lower()}{l[3].lower()}@ug.edu.gh"
    phone = f"020{2000000 + i * 1371:07d}"
    rows.append(f"  ({q(l[0])}, {q(l[1])}, {q(l[2])}, {q(l[3])}, {q(email)}, {q(phone)}, {q(l[4])}, {q(l[5])}, {l[6]})")
L.append(",\n".join(rows) + ";\n")

L.append("-- One-to-one: head of department")
for d, lec in heads.items():
    L.append(f"UPDATE departments SET head_lecturer_id = {lec} WHERE department_id = {d};")
L.append("")

L.append("INSERT INTO courses (course_code, course_title, credit_hours, course_level, course_type, department_id) VALUES")
L.append(",\n".join(f"  ({q(c[0])}, {q(c[1])}, {c[2]}, {c[3]}, {q(c[4])}, {c[5]})" for c in courses) + ";\n")

L.append("INSERT INTO semesters (academic_year, semester_number, start_date, end_date, registration_deadline) VALUES")
L.append(",\n".join(f"  ({q(s[0])}, {s[1]}, {q(s[2])}, {q(s[3])}, {q(s[4])})" for s in semesters) + ";\n")

L.append("-- Course allocations: lecturer teaches course in a semester (M:N bridge)")
alloc = []
for sem in (1, 2, 3):
    for c, lec in course_lecturer.items():
        alloc.append(f"  ({c}, {lec}, {sem}, 'Lead')")
# a co-lecturer example: CPEN 211 is co-taught
alloc.append("  (3, 1, 3, 'Co-Lecturer')")
alloc.append("  (2, 1, 1, 'Co-Lecturer')")
L.append("INSERT INTO course_allocations (course_id, lecturer_id, semester_id, role) VALUES")
L.append(",\n".join(alloc) + ";\n")

L.append("INSERT INTO students (student_id, first_name, last_name, other_names, gender, date_of_birth, email, phone, programme_id, current_level, admission_year, status) VALUES")
L.append(",\n".join("  (" + ", ".join(str(x) if isinstance(x, int) else q(x) for x in s) + ")" for s in students) + ";\n")

L.append("-- University of Ghana grading scale")
L.append("""INSERT INTO grade_scale (grade, min_score, max_score, grade_point, remark) VALUES
  ('A',  80, 100, 4.00, 'Excellent'),
  ('B+', 75, 79.99, 3.50, 'Very Good'),
  ('B',  70, 74.99, 3.00, 'Good'),
  ('C+', 65, 69.99, 2.50, 'Fairly Good'),
  ('C',  60, 64.99, 2.00, 'Average'),
  ('D+', 55, 59.99, 1.50, 'Below Average'),
  ('D',  50, 54.99, 1.00, 'Marginal Pass'),
  ('E',  45, 49.99, 0.50, 'Fail'),
  ('F',   0, 44.99, 0.00, 'Fail');
""")

L.append(f"-- {len(registrations)} course registrations")
L.append("INSERT INTO registrations (student_id, course_id, semester_id, registration_date) VALUES")
L.append(",\n".join(f"  ({r[0]}, {r[1]}, {r[2]}, {q(r[3])})" for r in registrations) + ";\n")

L.append(f"-- {len(results)} academic results (registration_id refers to the rows above, in order)")
L.append("INSERT INTO results (registration_id, class_score, exam_score, date_recorded) VALUES")
L.append(",\n".join(f"  ({r[0]}, {r[1]}, {r[2]}, {q(r[3])})" for r in results) + ";\n")

L.append("COMMIT;")
OUT.write_text("\n".join(L) + "\n")
print(f"Wrote {OUT}")
print(f"departments={len(departments)} students={len(students)} lecturers={len(lecturers)} "
      f"courses={len(courses)} semesters={len(semesters)} registrations={len(registrations)} results={len(results)}")
