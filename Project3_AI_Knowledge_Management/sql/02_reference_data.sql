-- =====================================================================
-- CPEN 211 Project 3 - File 02: reference data (fictional users)
-- Run with:  psql -d university_ai_db -f sql/02_reference_data.sql
-- =====================================================================
INSERT INTO departments (department_name, faculty) VALUES
  ('Computer Engineering',          'School of Engineering Sciences'),
  ('Agricultural Engineering',      'School of Engineering Sciences'),
  ('Academic Affairs Directorate',  'Central Administration'),
  ('Office of the Dean of Students','Central Administration'),
  ('Balme Library',                 'Central Administration')
ON CONFLICT (department_name) DO NOTHING;

INSERT INTO document_categories (category_name, description) VALUES
  ('Academic Regulations',   'Rules on registration, examinations, progression and graduation'),
  ('Student Handbook',       'Guidance on welfare, grading and student services'),
  ('Course Outline',         'Syllabus, prerequisites and assessment for a course'),
  ('Lecture Notes',          'Teaching material for a course'),
  ('Research Publication',   'Research papers and abstracts by staff and students'),
  ('Departmental Information','Programmes, facilities and contacts of a department'),
  ('FAQ',                    'Frequently asked questions')
ON CONFLICT (category_name) DO NOTHING;

INSERT INTO courses (course_code, course_title, department_id)
SELECT v.code, v.title, d.department_id
FROM (VALUES ('CPEN 211', 'Database System Design'),
             ('CPEN 203', 'Digital Circuits'),
             ('CPEN 213', 'Discrete Mathematics'),
             ('CPEN 215', 'C++ Programming')) AS v(code, title)
JOIN departments d ON d.department_name = 'Computer Engineering'
ON CONFLICT (course_code) DO NOTHING;

INSERT INTO users (username, full_name, email, role, department_id)
SELECT v.u, v.n, v.e, v.r, d.department_id
FROM (VALUES ('registry_admin', 'Registry Administrator', 'registry.admin@example.edu', 'admin', 'Academic Affairs Directorate'),
             ('cpen_staff',     'CPEN Departmental Officer','cpen.office@example.edu', 'staff', 'Computer Engineering'),
             ('student_demo',   'Demo Student',             'demo.student@example.edu','student','Computer Engineering')) AS v(u, n, e, r, dep)
JOIN departments d ON d.department_name = v.dep
ON CONFLICT (username) DO NOTHING;
