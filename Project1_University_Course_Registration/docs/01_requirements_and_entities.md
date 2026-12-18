# Project 1: Database Requirements Document
**CPEN 211 Database System Design: University of Ghana Course Registration System**

## 1. Problem statement
Some departments keep student, course, lecturer and registration records in separate spreadsheets. This causes:

| Problem | How the database fixes it |
|---|---|
| Duplicate student records | One `students` table. The primary key is the student ID. `UNIQUE` is set on email and on (first name, last name, date of birth). |
| Hard to see which courses a student registered for | One `registrations` table links students, courses and semesters, so a single query finds them (Q3, function `get_student_courses`). |
| Inconsistent lecturer and course information | Each lecturer and each course is stored once. Everything else points to it with a foreign key. |
| Hard to produce academic reports | `results` + `grade_scale` + the view `v_student_academic_records` produce transcripts and GPA (Q10). |
| Registration rules are hard to enforce | CHECK constraints, foreign keys, a UNIQUE constraint and the trigger `prevent_duplicate_registration` |

## 2. Functional requirements
The system must support:
1. **Student registration**: add students and link each one to a programme.
2. **Department management**: departments, their faculty, contact details and head of department.
3. **Lecturer information**: staff details, rank and department.
4. **Course management**: course code, title, credits, level, type and owning department.
5. **Semester management**: academic year, semester number, dates and registration deadline.
6. **Student course registration**: a student registers for a course in a semester.
7. **Student academic results**: class score (out of 40), exam score (out of 60), total, grade and GPA.

## 3. Business rules
- Each student belongs to exactly one programme, and each programme belongs to exactly one department.
- Each lecturer belongs to exactly one department. Each department has at most one head, and a lecturer can head at most one department.
- Each course is owned by one department.
- A lecturer can teach many courses, and a course can be taught by many lecturers (in different semesters or as co-lecturers).
- A student can register for many courses, and a course has many students. **A student cannot register for the same course twice in the same semester.**
- A registration has at most one result.
- Class score is 0–40, exam score is 0–60, and total = class + exam (0–100).
- Grades follow the UG scale: A ≥ 80, B+ 75–79, B 70–74, C+ 65–69, C 60–64, D+ 55–59, D 50–54, E 45–49, F < 45.

## 4. Entities, attributes and purpose (Task 1)

### DEPARTMENTS
**Purpose:** academic departments that own programmes, courses and staff.

| Attribute | Type | Notes |
|---|---|---|
| department_id | SERIAL | **PK** |
| department_code | VARCHAR(10) | NOT NULL, UNIQUE (e.g. CPEN) |
| department_name | VARCHAR(100) | NOT NULL, UNIQUE |
| faculty | VARCHAR(100) | NOT NULL |
| office_location, phone | VARCHAR | optional |
| email | VARCHAR(100) | UNIQUE, CHECK contains '@' |
| head_lecturer_id | INT | **FK → lecturers**, UNIQUE (one-to-one) |

### PROGRAMMES
**Purpose:** degree programmes students enrol in (e.g. BSc Computer Engineering).

| Attribute | Type | Notes |
|---|---|---|
| programme_id | SERIAL | **PK** |
| programme_code | VARCHAR(10) | NOT NULL, UNIQUE |
| programme_name | VARCHAR(120) | NOT NULL, UNIQUE |
| degree_type | VARCHAR(10) | CHECK IN (BSc, BA, MSc, MPhil, PhD) |
| duration_years | SMALLINT | CHECK 1–6 |
| department_id | INT | **FK → departments** |

### LECTURERS
**Purpose:** teaching staff.

| Attribute | Type | Notes |
|---|---|---|
| lecturer_id | SERIAL | **PK** |
| staff_number | VARCHAR(10) | NOT NULL, UNIQUE |
| title | VARCHAR(10) | CHECK IN (Mr, Mrs, Ms, Dr, Prof) |
| first_name, last_name | VARCHAR(50) | NOT NULL |
| email | VARCHAR(100) | NOT NULL, UNIQUE |
| phone | VARCHAR(20) | |
| academic_rank | VARCHAR(30) | CHECK IN (Assistant Lecturer … Professor) |
| hire_date | DATE | NOT NULL |
| department_id | INT | **FK → departments** |

### STUDENTS
**Purpose:** one row per student. This is the single source of truth that prevents duplicates.

| Attribute | Type | Notes |
|---|---|---|
| student_id | INT | **PK**, 8-digit UG ID (CHECK) |
| first_name, last_name | VARCHAR(50) | NOT NULL |
| other_names | VARCHAR(50) | optional |
| gender | CHAR(1) | CHECK IN ('M','F') |
| date_of_birth | DATE | NOT NULL |
| email | VARCHAR(100) | NOT NULL, UNIQUE |
| phone | VARCHAR(20) | |
| programme_id | INT | **FK → programmes** |
| current_level | SMALLINT | CHECK IN (100,200,300,400) |
| admission_year | SMALLINT | CHECK 2000–2100 |
| status | VARCHAR(15) | CHECK IN (Active, Deferred, Graduated, Withdrawn) |
| *(first_name, last_name, date_of_birth)* | | UNIQUE: stops the same person being entered twice |

### COURSES
**Purpose:** the course catalogue.

| Attribute | Type | Notes |
|---|---|---|
| course_id | SERIAL | **PK** |
| course_code | VARCHAR(10) | NOT NULL, UNIQUE (e.g. CPEN 211) |
| course_title | VARCHAR(120) | NOT NULL |
| credit_hours | SMALLINT | CHECK 1–6 |
| course_level | SMALLINT | CHECK IN (100…400) |
| course_type | VARCHAR(10) | CHECK IN (Core, Elective) |
| department_id | INT | **FK → departments** |

### SEMESTERS
**Purpose:** academic periods in which courses run.

| Attribute | Type | Notes |
|---|---|---|
| semester_id | SERIAL | **PK** |
| academic_year | VARCHAR(9) | CHECK format `YYYY/YYYY` |
| semester_number | SMALLINT | CHECK IN (1,2) |
| start_date, end_date, registration_deadline | DATE | CHECK end > start and the deadline falls inside the semester |
| *(academic_year, semester_number)* | | UNIQUE |

### COURSE_ALLOCATIONS (associative entity)
**Purpose:** records which lecturer teaches which course in which semester. It resolves Lecturer M:N Course.

| Attribute | Type | Notes |
|---|---|---|
| allocation_id | SERIAL | **PK** |
| course_id | INT | **FK → courses** |
| lecturer_id | INT | **FK → lecturers** |
| semester_id | INT | **FK → semesters** |
| role | VARCHAR(15) | CHECK IN (Lead, Co-Lecturer) |
| *(course_id, lecturer_id, semester_id)* | | UNIQUE |

### REGISTRATIONS (associative entity)
**Purpose:** a student taking a course in a semester. It resolves Student M:N Course.

| Attribute | Type | Notes |
|---|---|---|
| registration_id | SERIAL | **PK** |
| student_id | INT | **FK → students** |
| course_id | INT | **FK → courses** |
| semester_id | INT | **FK → semesters** |
| registration_date | DATE | default today |
| status | VARCHAR(10) | CHECK IN (Registered, Dropped) |
| *(student_id, course_id, semester_id)* | | UNIQUE, also enforced by a trigger |

### RESULTS
**Purpose:** the mark a student earned for one registration.

| Attribute | Type | Notes |
|---|---|---|
| result_id | SERIAL | **PK** |
| registration_id | INT | **FK → registrations**, UNIQUE (one-to-one) |
| class_score | NUMERIC(5,2) | CHECK 0–40 |
| exam_score | NUMERIC(5,2) | CHECK 0–60 |
| total_score | NUMERIC(5,2) | GENERATED ALWAYS AS (class + exam) |
| date_recorded | DATE | |

### GRADE_SCALE (lookup)
**Purpose:** maps a total score to a letter grade and grade point, so grades are never typed in by hand.

| Attribute | Type | Notes |
|---|---|---|
| grade | VARCHAR(2) | **PK** |
| min_score, max_score | NUMERIC(5,2) | UNIQUE, CHECK 0–100 |
| grade_point | NUMERIC(3,2) | CHECK 0–4 |
| remark | VARCHAR(20) | |

## 5. Sample data loaded (Task 3)

| Entity | Required | Loaded |
|---|---|---|
| Departments | 5 | **6** |
| Students | 30 | **32** (2 deliberately have no registrations, for Query 6) |
| Lecturers | 10 | **12** |
| Courses | 15 | **16** |
| Semesters | 3 | **3** |
| Course registrations | 60 | **153** |
| Academic results | 40 | **139** |

All names and IDs are fictional.
