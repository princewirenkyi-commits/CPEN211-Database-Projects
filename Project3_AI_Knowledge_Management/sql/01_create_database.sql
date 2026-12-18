-- =====================================================================
-- CPEN 211 Project 3 - AI-Powered University Knowledge Management System
-- File 01: database, pgvector extension, tables and indexes (Tasks 1 and 2)
-- Run with:  psql -d postgres -f sql/01_create_database.sql
-- Requires the pgvector extension to be installed on the server
-- (see docs/02_pgvector_and_embeddings.md for installation).
-- =====================================================================

SELECT 'CREATE DATABASE university_ai_db'
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'university_ai_db')
\gexec

\c university_ai_db

-- Task 2: enable pgvector
CREATE EXTENSION IF NOT EXISTS vector;

-- ---------------------------------------------------------------------
-- Academic departments
-- ---------------------------------------------------------------------
CREATE TABLE departments (
    department_id    SERIAL        PRIMARY KEY,
    department_name  VARCHAR(100)  NOT NULL UNIQUE,
    faculty          VARCHAR(100)  NOT NULL
);

-- ---------------------------------------------------------------------
-- Users (students, staff who upload documents, administrators)
-- ---------------------------------------------------------------------
CREATE TABLE users (
    user_id          SERIAL        PRIMARY KEY,
    username         VARCHAR(50)   NOT NULL UNIQUE,
    full_name        VARCHAR(100)  NOT NULL,
    email            VARCHAR(100)  NOT NULL UNIQUE CHECK (email LIKE '%@%'),
    role             VARCHAR(10)   NOT NULL CHECK (role IN ('student', 'staff', 'admin')),
    department_id    INT           REFERENCES departments(department_id) ON DELETE SET NULL,
    created_at       TIMESTAMPTZ   NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------------
-- Courses
-- ---------------------------------------------------------------------
CREATE TABLE courses (
    course_id        SERIAL        PRIMARY KEY,
    course_code      VARCHAR(10)   NOT NULL UNIQUE,
    course_title     VARCHAR(120)  NOT NULL,
    department_id    INT           NOT NULL REFERENCES departments(department_id)
);

-- ---------------------------------------------------------------------
-- Document categories (Academic Regulations, Course Outline, FAQ, ...)
-- ---------------------------------------------------------------------
CREATE TABLE document_categories (
    category_id      SERIAL        PRIMARY KEY,
    category_name    VARCHAR(60)   NOT NULL UNIQUE,
    description      VARCHAR(200)
);

-- ---------------------------------------------------------------------
-- Documents and their metadata
--   checksum is UNIQUE so the same file cannot be uploaded twice.
-- ---------------------------------------------------------------------
CREATE TABLE documents (
    document_id      SERIAL        PRIMARY KEY,
    title            VARCHAR(200)  NOT NULL,
    file_name        VARCHAR(255)  NOT NULL,
    file_path        TEXT          NOT NULL,
    file_type        VARCHAR(5)    NOT NULL CHECK (file_type IN ('pdf', 'txt', 'md')),
    checksum_sha256  CHAR(64)      NOT NULL UNIQUE,
    category_id      INT           NOT NULL REFERENCES document_categories(category_id),
    department_id    INT           NOT NULL REFERENCES departments(department_id),
    course_id        INT           REFERENCES courses(course_id),
    uploaded_by      INT           REFERENCES users(user_id) ON DELETE SET NULL,
    uploaded_at      TIMESTAMPTZ   NOT NULL DEFAULT now(),
    page_count       INT           CHECK (page_count >= 0),
    char_count       INT           CHECK (char_count >= 0),
    is_approved      BOOLEAN       NOT NULL DEFAULT TRUE
);

-- ---------------------------------------------------------------------
-- Document chunks: the extracted text split into passages.
--   search_tsv supports the KEYWORD (full-text) search used for comparison.
-- ---------------------------------------------------------------------
CREATE TABLE document_chunks (
    chunk_id         BIGINT        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    document_id      INT           NOT NULL REFERENCES documents(document_id) ON DELETE CASCADE,
    chunk_index      INT           NOT NULL CHECK (chunk_index >= 0),
    page_number      INT,
    chunk_text       TEXT          NOT NULL,
    word_count       INT           NOT NULL CHECK (word_count > 0),
    search_tsv       TSVECTOR      GENERATED ALWAYS AS (to_tsvector('english', chunk_text)) STORED,
    CONSTRAINT uq_chunk UNIQUE (document_id, chunk_index)
);

-- ---------------------------------------------------------------------
-- Embeddings: one 384-dimensional vector per chunk per model.
--   all-MiniLM-L6-v2 produces 384 numbers, so the column is VECTOR(384).
-- ---------------------------------------------------------------------
CREATE TABLE document_embeddings (
    embedding_id     BIGINT        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    chunk_id         BIGINT        NOT NULL REFERENCES document_chunks(chunk_id) ON DELETE CASCADE,
    document_id      INT           NOT NULL REFERENCES documents(document_id) ON DELETE CASCADE,
    model_name       VARCHAR(100)  NOT NULL,
    embedding        VECTOR(384)   NOT NULL,
    created_at       TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT uq_chunk_model UNIQUE (chunk_id, model_name)
);

-- ---------------------------------------------------------------------
-- AI queries (every question asked) and AI responses (every answer)
-- ---------------------------------------------------------------------
CREATE TABLE ai_queries (
    query_id         BIGINT        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id          INT           REFERENCES users(user_id) ON DELETE SET NULL,
    question_text    TEXT          NOT NULL,
    query_type       VARCHAR(15)   NOT NULL CHECK (query_type IN ('semantic_search', 'keyword_search', 'rag', 'nl2sql')),
    asked_at         TIMESTAMPTZ   NOT NULL DEFAULT now(),
    response_time_ms INT           CHECK (response_time_ms >= 0)
);

CREATE TABLE ai_responses (
    response_id      BIGINT        GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    query_id         BIGINT        NOT NULL UNIQUE REFERENCES ai_queries(query_id) ON DELETE CASCADE,
    answer_text      TEXT          NOT NULL,
    model_name       VARCHAR(100)  NOT NULL,
    generated_sql    TEXT,                                   -- only for nl2sql
    is_insufficient  BOOLEAN       NOT NULL DEFAULT FALSE,   -- AI said "not enough information"
    created_at       TIMESTAMPTZ   NOT NULL DEFAULT now()
);

-- Which chunks were retrieved / cited for a query (M:N queries <-> chunks)
CREATE TABLE query_sources (
    query_id         BIGINT        NOT NULL REFERENCES ai_queries(query_id) ON DELETE CASCADE,
    chunk_id         BIGINT        NOT NULL REFERENCES document_chunks(chunk_id) ON DELETE CASCADE,
    rank             SMALLINT      NOT NULL CHECK (rank >= 1),
    similarity       NUMERIC(6,4),
    PRIMARY KEY (query_id, chunk_id)
);

-- ---------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------
-- Approximate-nearest-neighbour index for cosine distance (<=>)
CREATE INDEX idx_embeddings_hnsw ON document_embeddings
    USING hnsw (embedding vector_cosine_ops) WITH (m = 16, ef_construction = 64);
-- Full-text (keyword) search
CREATE INDEX idx_chunks_tsv        ON document_chunks USING gin (search_tsv);
CREATE INDEX idx_chunks_document   ON document_chunks (document_id);
CREATE INDEX idx_documents_dept    ON documents (department_id);
CREATE INDEX idx_documents_cat     ON documents (category_id);
CREATE INDEX idx_queries_asked     ON ai_queries (asked_at DESC);
