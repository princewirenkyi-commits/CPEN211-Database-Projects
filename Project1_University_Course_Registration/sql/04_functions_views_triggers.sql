-- =====================================================================
-- CPEN 211 Project 1 - File 04: Function, View and Trigger (Task 5)
-- Run with:  psql -d university_db -f sql/04_functions_views_triggers.sql
-- =====================================================================

-- ---------------------------------------------------------------------
-- A. FUNCTION: accepts a student ID, returns that student's registered courses
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION get_student_courses(p_student_id INT)
RETURNS TABLE (
    academic_year   VARCHAR,
    semester_number SMALLINT,
    course_code     VARCHAR,
    course_title    VARCHAR,
    credit_hours    SMALLINT,
    status          VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM students WHERE student_id = p_student_id) THEN
        RAISE EXCEPTION 'Student % does not exist', p_student_id;
    END IF;

    RETURN QUERY
    SELECT sem.academic_year, sem.semester_number,
           c.course_code, c.course_title, c.credit_hours, r.status
    FROM   registrations r
    JOIN   courses   c   ON c.course_id     = r.course_id
    JOIN   semesters sem ON sem.semester_id = r.semester_id
    WHERE  r.student_id = p_student_id
    ORDER  BY sem.academic_year, sem.semester_number, c.course_code;
END;
$$;

-- ---------------------------------------------------------------------
-- B. VIEW: student details + registered courses + academic results
--    LEFT JOIN on results so courses without results yet still appear.
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_student_academic_records AS
SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS student_name,
       s.email,
       p.programme_name,
       d.department_name,
       s.current_level,
       sem.academic_year,
       sem.semester_number,
       c.course_code,
       c.course_title,
       c.credit_hours,
       res.class_score,
       res.exam_score,
       res.total_score,
       g.grade,
       g.grade_point,
       COALESCE(g.remark, 'Result pending') AS remark
FROM   students s
JOIN   programmes    p   ON p.programme_id     = s.programme_id
JOIN   departments   d   ON d.department_id    = p.department_id
JOIN   registrations r   ON r.student_id       = s.student_id
JOIN   courses       c   ON c.course_id        = r.course_id
JOIN   semesters     sem ON sem.semester_id    = r.semester_id
LEFT   JOIN results  res ON res.registration_id = r.registration_id
LEFT   JOIN grade_scale g ON res.total_score BETWEEN g.min_score AND g.max_score;

-- ---------------------------------------------------------------------
-- C. TRIGGER: stop a student registering for the same course twice
--    in the same semester.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trg_prevent_duplicate_registration()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (SELECT 1
               FROM   registrations
               WHERE  student_id  = NEW.student_id
               AND    course_id   = NEW.course_id
               AND    semester_id = NEW.semester_id
               AND    registration_id IS DISTINCT FROM NEW.registration_id) THEN
        RAISE EXCEPTION
            'Registration refused: student % is already registered for course % in semester %',
            NEW.student_id,
            (SELECT course_code FROM courses WHERE course_id = NEW.course_id),
            NEW.semester_id
            USING ERRCODE = 'unique_violation';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS prevent_duplicate_registration ON registrations;
CREATE TRIGGER prevent_duplicate_registration
BEFORE INSERT OR UPDATE OF student_id, course_id, semester_id ON registrations
FOR EACH ROW
EXECUTE FUNCTION trg_prevent_duplicate_registration();
