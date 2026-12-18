-- =====================================================================
-- CPEN 211 Project 3 - File 03: read-only role for AI-generated SQL (Task 6)
-- The natural-language-to-SQL feature connects as kms_nl2sql, which can
-- ONLY read the approved views below, in a read-only transaction with a
-- statement timeout. It cannot see users' emails, raw chunks or embeddings.
-- Run with:  psql -d university_ai_db -f sql/03_readonly_role_and_views.sql
-- The password is a TEST VALUE for a local classroom database.
-- =====================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'kms_nl2sql') THEN
        CREATE ROLE kms_nl2sql LOGIN PASSWORD 'ReadOnly#2026' CONNECTION LIMIT 5;
    END IF;
END $$;
ALTER ROLE kms_nl2sql SET default_transaction_read_only = on;
ALTER ROLE kms_nl2sql SET statement_timeout = '3s';

-- Approved views ("the only tables the AI may query")
CREATE OR REPLACE VIEW v_documents AS
SELECT d.document_id, d.title, d.file_type, d.uploaded_at, d.page_count, d.char_count,
       c.category_name, dp.department_name, co.course_code,
       (SELECT COUNT(*) FROM document_chunks ch WHERE ch.document_id = d.document_id) AS chunk_count
FROM documents d
JOIN document_categories c ON c.category_id = d.category_id
JOIN departments dp        ON dp.department_id = d.department_id
LEFT JOIN courses co       ON co.course_id = d.course_id
WHERE d.is_approved;

CREATE OR REPLACE VIEW v_departments AS
SELECT department_id, department_name, faculty FROM departments;

CREATE OR REPLACE VIEW v_courses AS
SELECT co.course_code, co.course_title, dp.department_name
FROM courses co JOIN departments dp USING (department_id);

CREATE OR REPLACE VIEW v_ai_query_log AS
SELECT q.query_id, q.query_type, q.asked_at, q.response_time_ms,
       r.model_name, r.is_insufficient
FROM ai_queries q LEFT JOIN ai_responses r USING (query_id);

-- Lock the role down to those views only
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM kms_nl2sql;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO kms_nl2sql;
GRANT CONNECT ON DATABASE university_ai_db TO kms_nl2sql;
GRANT SELECT ON v_documents, v_departments, v_courses, v_ai_query_log TO kms_nl2sql;
