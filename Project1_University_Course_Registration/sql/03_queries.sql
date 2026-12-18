-- =====================================================================
-- CPEN 211 Project 1 - File 03: SQL queries (Task 4)
-- Run with:  psql -d university_db -f sql/03_queries.sql
-- Sample values used: department 'Computer Engineering', student 22419129.
-- =====================================================================

\echo '==== Q1. All students in a particular department (Computer Engineering) [JOIN] ===='
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       p.programme_name,
       s.current_level,
       s.status
FROM   students s
JOIN   programmes  p ON p.programme_id  = s.programme_id
JOIN   departments d ON d.department_id = p.department_id
WHERE  d.department_name = 'Computer Engineering'
ORDER  BY s.last_name, s.first_name;

\echo '==== Q2. All courses offered by a department (Computer Engineering) [JOIN] ===='
SELECT c.course_code, c.course_title, c.credit_hours, c.course_level, c.course_type
FROM   courses c
JOIN   departments d ON d.department_id = c.department_id
WHERE  d.department_name = 'Computer Engineering'
ORDER  BY c.course_code;

\echo '==== Q3. All courses registered by a particular student (22419129) [JOIN] ===='
SELECT sem.academic_year,
       sem.semester_number AS sem,
       c.course_code,
       c.course_title,
       c.credit_hours,
       r.status
FROM   registrations r
JOIN   courses   c   ON c.course_id     = r.course_id
JOIN   semesters sem ON sem.semester_id = r.semester_id
WHERE  r.student_id = 22419129
ORDER  BY sem.academic_year, sem.semester_number, c.course_code;

\echo '==== Q4. Number of students registered for each course [LEFT JOIN + GROUP BY + COUNT] ===='
SELECT c.course_code,
       c.course_title,
       COUNT(DISTINCT r.student_id) AS students_registered
FROM   courses c
LEFT   JOIN registrations r ON r.course_id = c.course_id AND r.status = 'Registered'
GROUP  BY c.course_id, c.course_code, c.course_title
ORDER  BY students_registered DESC, c.course_code;

\echo '==== Q5. Lecturers and the courses they teach [multi-table JOIN + STRING_AGG] ===='
SELECT l.title || ' ' || l.first_name || ' ' || l.last_name AS lecturer,
       d.department_code                                    AS dept,
       STRING_AGG(DISTINCT c.course_code || ' ' || c.course_title, '; '
                  ORDER BY c.course_code || ' ' || c.course_title) AS courses_taught
FROM   lecturers l
JOIN   departments        d  ON d.department_id = l.department_id
LEFT   JOIN course_allocations ca ON ca.lecturer_id = l.lecturer_id
LEFT   JOIN courses       c  ON c.course_id = ca.course_id
GROUP  BY l.lecturer_id, lecturer, d.department_code
ORDER  BY lecturer;

\echo '==== Q6. Students who have NOT registered for any course [NOT EXISTS subquery] ===='
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.status
FROM   students s
WHERE  NOT EXISTS (SELECT 1
                   FROM   registrations r
                   WHERE  r.student_id = s.student_id);

\echo '==== Q7. Students who registered for more than three courses [GROUP BY + HAVING] ===='
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       COUNT(*)                           AS courses_registered
FROM   students s
JOIN   registrations r ON r.student_id = s.student_id
GROUP  BY s.student_id, student_name
HAVING COUNT(*) > 3
ORDER  BY courses_registered DESC, s.student_id;

\echo '==== Q8. Average score for each course [AVG + ROUND] ===='
SELECT c.course_code,
       c.course_title,
       COUNT(res.result_id)          AS results_recorded,
       ROUND(AVG(res.total_score), 2) AS average_score,
       MIN(res.total_score)          AS lowest,
       MAX(res.total_score)          AS highest
FROM   courses c
JOIN   registrations r   ON r.course_id = c.course_id
JOIN   results       res ON res.registration_id = r.registration_id
GROUP  BY c.course_id, c.course_code, c.course_title
ORDER  BY average_score DESC;

\echo '==== Q9. Student with the highest score in each course [correlated subquery] ===='
SELECT c.course_code,
       s.student_id,
       s.first_name || ' ' || s.last_name AS top_student,
       res.total_score
FROM   results res
JOIN   registrations r ON r.registration_id = res.registration_id
JOIN   students      s ON s.student_id      = r.student_id
JOIN   courses       c ON c.course_id       = r.course_id
WHERE  res.total_score = (SELECT MAX(res2.total_score)
                          FROM   results res2
                          JOIN   registrations r2 ON r2.registration_id = res2.registration_id
                          WHERE  r2.course_id = r.course_id)
ORDER  BY c.course_code;

\echo '==== Q10. Academic transcript for student 22419129 (with semester GPA) ===='
SELECT sem.academic_year,
       sem.semester_number AS sem,
       c.course_code,
       c.course_title,
       c.credit_hours AS cr,
       res.class_score,
       res.exam_score,
       res.total_score,
       g.grade,
       g.grade_point,
       ROUND( SUM(g.grade_point * c.credit_hours) OVER (PARTITION BY sem.semester_id)
            / SUM(c.credit_hours)               OVER (PARTITION BY sem.semester_id), 2) AS semester_gpa
FROM   registrations r
JOIN   courses     c   ON c.course_id       = r.course_id
JOIN   semesters   sem ON sem.semester_id   = r.semester_id
JOIN   results     res ON res.registration_id = r.registration_id
JOIN   grade_scale g   ON res.total_score BETWEEN g.min_score AND g.max_score
WHERE  r.student_id = 22419129
ORDER  BY sem.academic_year, sem.semester_number, c.course_code;

\echo '==== Q10b. Transcript summary: cumulative GPA (CGPA) for student 22419129 ===='
SELECT s.student_id,
       s.first_name || ' ' || s.last_name           AS student_name,
       p.programme_name,
       SUM(c.credit_hours)                          AS credits_completed,
       ROUND(SUM(g.grade_point * c.credit_hours) / SUM(c.credit_hours), 2) AS cgpa
FROM   students s
JOIN   programmes    p   ON p.programme_id     = s.programme_id
JOIN   registrations r   ON r.student_id       = s.student_id
JOIN   courses       c   ON c.course_id        = r.course_id
JOIN   results       res ON res.registration_id = r.registration_id
JOIN   grade_scale   g   ON res.total_score BETWEEN g.min_score AND g.max_score
WHERE  s.student_id = 22419129
GROUP  BY s.student_id, student_name, p.programme_name;
