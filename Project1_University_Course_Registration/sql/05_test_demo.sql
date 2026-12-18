-- =====================================================================
-- CPEN 211 Project 1 - File 05: Demonstration / evidence of execution
-- Run with:  psql -d university_db -f sql/05_test_demo.sql
-- (Do NOT use ON_ERROR_STOP: some tests are EXPECTED to fail.)
-- =====================================================================

\echo '==== Record counts per table (meets the minimums in Task 3) ===='
SELECT 'departments'        AS table_name, COUNT(*) AS records, 5  AS minimum_required FROM departments
UNION ALL SELECT 'students',           COUNT(*), 30 FROM students
UNION ALL SELECT 'lecturers',          COUNT(*), 10 FROM lecturers
UNION ALL SELECT 'courses',            COUNT(*), 15 FROM courses
UNION ALL SELECT 'semesters',          COUNT(*), 3  FROM semesters
UNION ALL SELECT 'registrations',      COUNT(*), 60 FROM registrations
UNION ALL SELECT 'results',            COUNT(*), 40 FROM results
UNION ALL SELECT 'programmes',         COUNT(*), NULL FROM programmes
UNION ALL SELECT 'course_allocations', COUNT(*), NULL FROM course_allocations;

\echo '==== Task 5A. Function: get_student_courses(22419129) ===='
SELECT * FROM get_student_courses(22419129);

\echo '==== Task 5A. Function with a non-existent student (EXPECTED ERROR) ===='
SELECT * FROM get_student_courses(11111111);

\echo '==== Task 5B. View: v_student_academic_records (first 10 rows) ===='
SELECT student_id, student_name, course_code, academic_year, semester_number,
       total_score, grade, remark
FROM   v_student_academic_records
ORDER  BY student_id, academic_year, semester_number, course_code
LIMIT  10;

\echo '==== Task 5C. Trigger: register 22419129 for CPEN 201 in semester 1 AGAIN (EXPECTED ERROR) ===='
INSERT INTO registrations (student_id, course_id, semester_id)
VALUES (22419129, (SELECT course_id FROM courses WHERE course_code = 'CPEN 201'), 1);

\echo '==== Task 5C. Same student + same course in a DIFFERENT semester is allowed (then rolled back) ===='
BEGIN;
INSERT INTO registrations (student_id, course_id, semester_id)
VALUES (22419129, (SELECT course_id FROM courses WHERE course_code = 'CPEN 201'), 3)
RETURNING registration_id, student_id, course_id, semester_id;
ROLLBACK;

\echo '==== Constraint tests (all EXPECTED to fail) ===='
\echo '-- CHECK: exam score above 60'
INSERT INTO results (registration_id, class_score, exam_score) VALUES (150, 30, 75);
\echo '-- UNIQUE: duplicate student email'
INSERT INTO students (student_id, first_name, last_name, gender, date_of_birth, email, programme_id, current_level, admission_year)
SELECT 22999999, 'Test', 'Duplicate', 'M', '2004-01-01', email, 1, 200, 2025 FROM students LIMIT 1;
\echo '-- FOREIGN KEY: course that does not exist'
INSERT INTO registrations (student_id, course_id, semester_id) VALUES (22419129, 999, 1);
\echo '-- NOT NULL: lecturer without a last name'
INSERT INTO lecturers (staff_number, title, first_name, email, academic_rank, hire_date, department_id)
VALUES ('UG9999', 'Dr', 'Test', 'test@ug.edu.gh', 'Lecturer', '2020-01-01', 1);
