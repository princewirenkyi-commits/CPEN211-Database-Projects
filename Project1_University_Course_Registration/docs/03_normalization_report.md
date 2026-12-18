# Project 1: Database Normalization Report (Task 6)

## 1. Starting point: the departmental spreadsheet
Before the database, a department might keep one large sheet like this:

| StudentID | StudentName | Programme | Dept | DeptOffice | Courses | Lecturer | LecturerEmail | Semester | Scores |
|---|---|---|---|---|---|---|---|---|---|
| 22419129 | Naa Appiah | BSc CPEN | Computer Eng. | Block A 3.1 | CPEN 201, CPEN 203, MATH 223 | Dr Asante, Mr Mensah, Prof Tetteh | kasante@…, kmensah@…, ntetteh@… | 2025/26 S1 | 62.1, 60.7, 69.6 |
| 22456820 | Kwesi Annan | BSc CPEN | Computer Eng | Block A 3.1 | CPEN 201, MATH 223 | Dr Asante, Prof Tetteh | kasante@…, ntetteh@… | 2025/26 S1 | 71.0, 66.2 |

Problems with this sheet:
- **Repeating groups.** Several courses, lecturers and scores are packed into one cell.
- **Redundancy.** Department office and lecturer emails are typed again on every row ("Computer Eng." vs "Computer Eng" is already inconsistent).
- **Update anomaly.** If Dr Asante's email changes, every row that mentions it must be edited.
- **Insertion anomaly.** A new course cannot be recorded until some student registers for it.
- **Deletion anomaly.** If the last student taking FPEN 203 leaves, everything known about FPEN 203 is lost.

## 2. Functional dependencies (FDs)
A → B means "if you know A, you know exactly one B".

| # | Functional dependency |
|---|---|
| FD1 | student_id → first_name, last_name, other_names, gender, date_of_birth, email, phone, programme_id, current_level, admission_year, status |
| FD2 | email (student) → student_id *(candidate key)* |
| FD3 | programme_id → programme_code, programme_name, degree_type, duration_years, department_id |
| FD4 | department_id → department_code, department_name, faculty, office_location, phone, email, head_lecturer_id |
| FD5 | lecturer_id → staff_number, title, first_name, last_name, email, phone, academic_rank, hire_date, department_id |
| FD6 | course_id → course_code, course_title, credit_hours, course_level, course_type, department_id |
| FD7 | course_code → course_id *(candidate key)* |
| FD8 | semester_id → academic_year, semester_number, start_date, end_date, registration_deadline |
| FD9 | (academic_year, semester_number) → semester_id *(candidate key)* |
| FD10 | (student_id, course_id, semester_id) → registration_id, registration_date, status |
| FD11 | registration_id → class_score, exam_score, date_recorded |
| FD12 | (class_score, exam_score) → total_score |
| FD13 | total_score → grade, grade_point, remark *(through grade_scale ranges)* |
| FD14 | (course_id, lecturer_id, semester_id) → allocation_id, role |

## 3. First Normal Form (1NF)
**Rule:** every column holds one atomic value, there are no repeating groups, and every row is uniquely identified by a primary key.

**What we did**
- The "Courses", "Lecturer" and "Scores" lists were split so that **each registration is its own row** in `registrations`, and each score is its own row in `results`.
- Names are split into `first_name`, `last_name` and `other_names`, so each column holds one fact.
- Every table has a primary key (`student_id`, `course_id`, `registration_id`, …).

**Evidence:** no column in any table is an array or a comma-separated list. See `sql/01_create_database.sql`.

## 4. Second Normal Form (2NF)
**Rule:** be in 1NF, and every non-key attribute depends on the **whole** primary key, not just part of a composite key.

After 1NF, a combined table keyed on `(student_id, course_id, semester_id)` would still contain partial dependencies:
- `student_name` depends only on `student_id` (FD1)
- `course_title` and `credit_hours` depend only on `course_id` (FD6)
- `academic_year` and `start_date` depend only on `semester_id` (FD8)

**What we did:** each partial dependency was moved to its own table: `students`, `courses`, `semesters`. The `registrations` table now holds only the three foreign keys plus the facts that depend on the whole combination (`registration_date`, `status`). A single surrogate key `registration_id` identifies the row, and `UNIQUE (student_id, course_id, semester_id)` keeps the natural key.

The other tables (`students`, `courses`, `departments`, …) have single-column primary keys, so a partial dependency cannot occur in them. They are automatically in 2NF once in 1NF.

## 5. Third Normal Form (3NF)
**Rule:** be in 2NF, and have **no transitive dependencies**. A non-key column must not depend on another non-key column.

Transitive dependencies found and removed:

| Transitive chain (before) | Fix (after) |
|---|---|
| student_id → programme_id → programme_name, department_id → department_name | `students` keeps only `programme_id`. Programme details live in `programmes`, and department details live in `departments`. |
| lecturer_id → department_id → department_name, faculty | `lecturers` keeps only `department_id`. |
| course_id → department_id → office_location | `courses` keeps only `department_id`. |
| registration_id → total_score → grade, grade_point (FD13) | The grade is **not stored**. It comes from the `grade_scale` lookup table at query time. Changing the grading scale means editing one row in `grade_scale`, and every transcript updates automatically. |

**Note on `total_score`:** total_score = class_score + exam_score (FD12) is a derived value. It is declared as a PostgreSQL **GENERATED ALWAYS … STORED** column, so the database calculates it and nobody can type a wrong value in. It therefore cannot cause an update anomaly, and storing it makes reports faster.

**Result:** in every table, every non-key attribute depends on "the key, the whole key and nothing but the key". The schema is in **3NF**. Because every determinant in our FDs is a candidate key of its table, it also meets **BCNF**.

## 6. How normalization reduces redundancy (with our data)

| Fact | Spreadsheet (unnormalized) | Normalized database |
|---|---|---|
| Name of the "Computer Engineering" department | Typed on every CPEN student row (dozens of times) | Stored **once** in `departments` |
| Dr Kwame Asante's email | Repeated on every row for every course he teaches | Stored **once** in `lecturers` |
| "CPEN 211 Database System Design, 3 credits" | Repeated for each of the students who registered | Stored **once** in `courses`. The 153 registrations point to course IDs. |
| Grade boundaries (A ≥ 80, …) | Each lecturer applies them by hand | Stored **once** in `grade_scale` |

Benefits:
- **No update anomalies.** Change a lecturer's email in one place.
- **No insertion anomalies.** A course can exist before anyone registers (e.g. a new elective).
- **No deletion anomalies.** Deleting a student's registration does not delete the course or the lecturer.
- **Consistency is enforced** by foreign keys. A registration cannot point to a course that does not exist (see the foreign-key test in `evidence/05_test_demo_output.txt`).
- **Less storage and faster, simpler reporting.** Transcripts are just joins (Query 10).
