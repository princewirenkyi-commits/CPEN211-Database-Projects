-- =====================================================================
-- CPEN 211 Database System Design - Project 1
-- University of Ghana Course Registration System
-- File 01: Database creation script (Task 3)
-- Run with:  psql -d postgres -f sql/01_create_database.sql
-- =====================================================================

-- Create the database only if it does not already exist
SELECT 'CREATE DATABASE university_db'
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'university_db')
\gexec

\c university_db

-- ---------------------------------------------------------------------
-- 1. DEPARTMENTS
--    One department has many lecturers, programmes and courses.
--    head_lecturer_id gives a ONE-TO-ONE relationship (one head per dept,
--    a lecturer can head at most one dept). Added after LECTURERS exists.
-- ---------------------------------------------------------------------
CREATE TABLE departments (
    department_id     SERIAL       PRIMARY KEY,
    department_code   VARCHAR(10)  NOT NULL UNIQUE,
    department_name   VARCHAR(100) NOT NULL UNIQUE,
    faculty           VARCHAR(100) NOT NULL,
    office_location   VARCHAR(100),
    phone             VARCHAR(20),
    email             VARCHAR(100) UNIQUE
                      CHECK (email LIKE '%@%'),
    head_lecturer_id  INT          UNIQUE      -- FK added below
);

-- ---------------------------------------------------------------------
-- 2. PROGRAMMES  (e.g. BSc Computer Engineering)
-- ---------------------------------------------------------------------
CREATE TABLE programmes (
    programme_id      SERIAL       PRIMARY KEY,
    programme_code    VARCHAR(10)  NOT NULL UNIQUE,
    programme_name    VARCHAR(120) NOT NULL UNIQUE,
    degree_type       VARCHAR(10)  NOT NULL
                      CHECK (degree_type IN ('BSc', 'BA', 'MSc', 'MPhil', 'PhD')),
    duration_years    SMALLINT     NOT NULL
                      CHECK (duration_years BETWEEN 1 AND 6),
    department_id     INT          NOT NULL
                      REFERENCES departments(department_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- 3. LECTURERS
-- ---------------------------------------------------------------------
CREATE TABLE lecturers (
    lecturer_id       SERIAL       PRIMARY KEY,
    staff_number      VARCHAR(10)  NOT NULL UNIQUE,
    title             VARCHAR(10)  NOT NULL
                      CHECK (title IN ('Mr', 'Mrs', 'Ms', 'Dr', 'Prof')),
    first_name        VARCHAR(50)  NOT NULL,
    last_name         VARCHAR(50)  NOT NULL,
    email             VARCHAR(100) NOT NULL UNIQUE
                      CHECK (email LIKE '%@%'),
    phone             VARCHAR(20),
    academic_rank     VARCHAR(30)  NOT NULL
                      CHECK (academic_rank IN ('Assistant Lecturer', 'Lecturer',
                             'Senior Lecturer', 'Associate Professor', 'Professor')),
    hire_date         DATE         NOT NULL,
    department_id     INT          NOT NULL
                      REFERENCES departments(department_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT
);

-- Now close the one-to-one "head of department" relationship
ALTER TABLE departments
    ADD CONSTRAINT fk_department_head
    FOREIGN KEY (head_lecturer_id) REFERENCES lecturers(lecturer_id)
    ON UPDATE CASCADE ON DELETE SET NULL;

-- ---------------------------------------------------------------------
-- 4. STUDENTS
--    student_id is the 8-digit UG student ID (e.g. 22444190).
--    UNIQUE email + UNIQUE (names, dob) stop duplicate student records.
-- ---------------------------------------------------------------------
CREATE TABLE students (
    student_id        INT          PRIMARY KEY
                      CHECK (student_id BETWEEN 10000000 AND 99999999),
    first_name        VARCHAR(50)  NOT NULL,
    last_name         VARCHAR(50)  NOT NULL,
    other_names       VARCHAR(50),
    gender            CHAR(1)      NOT NULL CHECK (gender IN ('M', 'F')),
    date_of_birth     DATE         NOT NULL
                      CHECK (date_of_birth < DATE '2012-01-01'),
    email             VARCHAR(100) NOT NULL UNIQUE
                      CHECK (email LIKE '%@%'),
    phone             VARCHAR(20),
    programme_id      INT          NOT NULL
                      REFERENCES programmes(programme_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT,
    current_level     SMALLINT     NOT NULL
                      CHECK (current_level IN (100, 200, 300, 400)),
    admission_year    SMALLINT     NOT NULL
                      CHECK (admission_year BETWEEN 2000 AND 2100),
    status            VARCHAR(15)  NOT NULL DEFAULT 'Active'
                      CHECK (status IN ('Active', 'Deferred', 'Graduated', 'Withdrawn')),
    CONSTRAINT uq_student_identity UNIQUE (first_name, last_name, date_of_birth)
);

-- ---------------------------------------------------------------------
-- 5. COURSES
-- ---------------------------------------------------------------------
CREATE TABLE courses (
    course_id         SERIAL       PRIMARY KEY,
    course_code       VARCHAR(10)  NOT NULL UNIQUE,
    course_title      VARCHAR(120) NOT NULL,
    credit_hours      SMALLINT     NOT NULL CHECK (credit_hours BETWEEN 1 AND 6),
    course_level      SMALLINT     NOT NULL CHECK (course_level IN (100, 200, 300, 400)),
    course_type       VARCHAR(10)  NOT NULL DEFAULT 'Core'
                      CHECK (course_type IN ('Core', 'Elective')),
    department_id     INT          NOT NULL
                      REFERENCES departments(department_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------
-- 6. SEMESTERS
-- ---------------------------------------------------------------------
CREATE TABLE semesters (
    semester_id       SERIAL       PRIMARY KEY,
    academic_year     VARCHAR(9)   NOT NULL
                      CHECK (academic_year ~ '^[0-9]{4}/[0-9]{4}$'),
    semester_number   SMALLINT     NOT NULL CHECK (semester_number IN (1, 2)),
    start_date        DATE         NOT NULL,
    end_date          DATE         NOT NULL,
    registration_deadline DATE     NOT NULL,
    CONSTRAINT uq_semester UNIQUE (academic_year, semester_number),
    CONSTRAINT chk_semester_dates CHECK (end_date > start_date
                                    AND registration_deadline BETWEEN start_date AND end_date)
);

-- ---------------------------------------------------------------------
-- 7. COURSE_ALLOCATIONS  (resolves LECTURER  M:N  COURSE)
--    Which lecturer teaches which course in which semester.
-- ---------------------------------------------------------------------
CREATE TABLE course_allocations (
    allocation_id     SERIAL       PRIMARY KEY,
    course_id         INT          NOT NULL REFERENCES courses(course_id)
                      ON UPDATE CASCADE ON DELETE CASCADE,
    lecturer_id       INT          NOT NULL REFERENCES lecturers(lecturer_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT,
    semester_id       INT          NOT NULL REFERENCES semesters(semester_id)
                      ON UPDATE CASCADE ON DELETE CASCADE,
    role              VARCHAR(15)  NOT NULL DEFAULT 'Lead'
                      CHECK (role IN ('Lead', 'Co-Lecturer')),
    CONSTRAINT uq_allocation UNIQUE (course_id, lecturer_id, semester_id)
);

-- ---------------------------------------------------------------------
-- 8. REGISTRATIONS  (resolves STUDENT  M:N  COURSE, per SEMESTER)
--    The UNIQUE constraint is a safety net; the trigger in file 04
--    gives the friendly business-rule error first.
-- ---------------------------------------------------------------------
CREATE TABLE registrations (
    registration_id   SERIAL       PRIMARY KEY,
    student_id        INT          NOT NULL REFERENCES students(student_id)
                      ON UPDATE CASCADE ON DELETE CASCADE,
    course_id         INT          NOT NULL REFERENCES courses(course_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT,
    semester_id       INT          NOT NULL REFERENCES semesters(semester_id)
                      ON UPDATE CASCADE ON DELETE RESTRICT,
    registration_date DATE         NOT NULL DEFAULT CURRENT_DATE,
    status            VARCHAR(10)  NOT NULL DEFAULT 'Registered'
                      CHECK (status IN ('Registered', 'Dropped')),
    CONSTRAINT uq_registration UNIQUE (student_id, course_id, semester_id)
);

-- ---------------------------------------------------------------------
-- 9. GRADE_SCALE  (UG grading scale - lookup table)
--    Kept separate so the grade is never stored redundantly (3NF).
-- ---------------------------------------------------------------------
CREATE TABLE grade_scale (
    grade             VARCHAR(2)   PRIMARY KEY,
    min_score         NUMERIC(5,2) NOT NULL UNIQUE CHECK (min_score BETWEEN 0 AND 100),
    max_score         NUMERIC(5,2) NOT NULL UNIQUE CHECK (max_score BETWEEN 0 AND 100),
    grade_point       NUMERIC(3,2) NOT NULL CHECK (grade_point BETWEEN 0 AND 4),
    remark            VARCHAR(20)  NOT NULL,
    CHECK (max_score >= min_score)
);

-- ---------------------------------------------------------------------
-- 10. RESULTS  (ONE-TO-ONE with REGISTRATIONS: one result per registration)
--     total_score is a generated column computed by PostgreSQL itself.
-- ---------------------------------------------------------------------
CREATE TABLE results (
    result_id         SERIAL       PRIMARY KEY,
    registration_id   INT          NOT NULL UNIQUE
                      REFERENCES registrations(registration_id)
                      ON UPDATE CASCADE ON DELETE CASCADE,
    class_score       NUMERIC(5,2) NOT NULL CHECK (class_score BETWEEN 0 AND 40),
    exam_score        NUMERIC(5,2) NOT NULL CHECK (exam_score  BETWEEN 0 AND 60),
    total_score       NUMERIC(5,2) GENERATED ALWAYS AS (class_score + exam_score) STORED,
    date_recorded     DATE         NOT NULL DEFAULT CURRENT_DATE
);

-- Helpful indexes on foreign keys used in joins
CREATE INDEX idx_students_programme     ON students(programme_id);
CREATE INDEX idx_lecturers_department   ON lecturers(department_id);
CREATE INDEX idx_courses_department     ON courses(department_id);
CREATE INDEX idx_registrations_student  ON registrations(student_id);
CREATE INDEX idx_registrations_course   ON registrations(course_id);
CREATE INDEX idx_allocations_lecturer   ON course_allocations(lecturer_id);
