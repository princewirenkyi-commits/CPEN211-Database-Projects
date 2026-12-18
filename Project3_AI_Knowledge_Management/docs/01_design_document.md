# Design document: AI-Powered University Knowledge Management System

## 1. Problem

University students and staff waste time searching scattered PDFs (regulations, handbooks, course outlines) for answers. Keyword search fails when the student's words differ from the document's ("graduate" vs "award of a degree"). The system stores the documents in PostgreSQL, indexes their **meaning** with pgvector, and lets users search and ask questions in plain English. Answers are grounded in, and cite, the approved documents.

## 2. Architecture

```
                 ┌──────────────────────────── FastAPI web app (app/main.py) ────────────────────────────┐
 Browser ──────▶ │ Dashboard │ Documents (upload/view/filter) │ Search │ AI Assistant │ Ask the Data (NL→SQL) │
                 └─────┬───────────────┬──────────────────────────┬──────────────┬──────────────┬────────┘
                       │               │ kms/ingest.py            │ kms/search.py│ kms/rag.py   │ kms/nl2sql.py
                       │     extract (pypdf) → chunk → embed      │              │              │
                       │               │        (all-MiniLM-L6-v2, 384-d, local CPU)            │
                       ▼               ▼                          ▼              ▼              ▼
              ┌────────────────────────────────────────────────────────────┐   ┌──────────────────────────┐
              │ PostgreSQL 18 + pgvector 1.0 (university_ai_db, port 5433)  │   │ Ollama (local LLM)       │
              │  documents · document_chunks · document_embeddings(VECTOR)  │   │  llama3.2:3b             │
              │  ai_queries · ai_responses · query_sources · users · ...    │   │  used by RAG and NL→SQL  │
              │  role kms_nl2sql: read-only, 4 views, 3 s timeout           │   └──────────────────────────┘
              └────────────────────────────────────────────────────────────┘
```

Everything runs **locally**: no document or question leaves the machine. That matters because student records and internal regulations are confidential.

| Layer | Choice | Why |
|---|---|---|
| Database | PostgreSQL 18 + pgvector 1.0.0 (port 5433) | relational + vector search in one ACID system (see `02_pgvector_and_embeddings.md`) |
| Embeddings | sentence-transformers `all-MiniLM-L6-v2` (384-d) | small (90 MB), fast on CPU, good quality for English sentences |
| LLM | `llama3.2:3b` via Ollama | free, runs on a laptop, follows instructions well enough for grounded answers |
| Backend | FastAPI + Jinja2 | required by the brief; gives HTML pages plus JSON API (`/docs`) |
| PDF text | pypdf | pure Python; no system dependencies |

## 3. Database design (Task 1)

ERD: [`ER_diagram.svg`](ER_diagram.svg). DDL: `sql/01_create_database.sql`.

| Table | Purpose | Key constraints |
|---|---|---|
| `departments` | academic/administrative units | `department_name` UNIQUE |
| `users` | students, staff, admins | `username`, `email` UNIQUE; `role` CHECK |
| `courses` | course catalogue | `course_code` UNIQUE; FK department |
| `document_categories` | Academic Regulations, Course Outline, FAQ, … | `category_name` UNIQUE |
| `documents` | one row per uploaded file + metadata | `checksum_sha256` UNIQUE (no duplicate uploads); FKs to category, department, course, uploader; `file_type` CHECK |
| `document_chunks` | the text split into passages | UNIQUE(document_id, chunk_index); `search_tsv` generated column for keyword search; ON DELETE CASCADE |
| `document_embeddings` | one `VECTOR(384)` per chunk per model | UNIQUE(chunk_id, model_name); HNSW cosine index |
| `ai_queries` | every question asked (search, RAG, NL→SQL) | `query_type` CHECK; response time |
| `ai_responses` | the answer, model, generated SQL, "insufficient" flag | `query_id` UNIQUE (1:1) |
| `query_sources` | which chunks were retrieved/cited for which question | PK(query_id, chunk_id); rank, similarity |

**Design decisions**

- **Embeddings in their own table**, not a column on chunks: we can store vectors from a second model later (`model_name`) without changing chunks, and re-embed without touching text.
- **`document_id` is duplicated in `document_embeddings`** (it can be derived through the chunk). This is a deliberate, controlled denormalisation so a search can filter by document without an extra join. It cannot drift: both FKs cascade from the same document and the ingestion transaction writes both together.
- **`query_sources`** makes every AI answer auditable: you can see exactly which passages the AI was given.
- **3NF:** every non-key column depends on the whole key and nothing else. Category, department and course names live only in their own tables; documents reference them by id.
- **Generated `search_tsv`** keeps the keyword index in sync automatically, with a GIN index.

## 4. Data flow

**Ingestion (Task 3)**, `kms/ingest.py`, one transaction per document:
1. read the file and compute SHA-256 (reject duplicates);
2. extract text page by page (`pypdf` for PDF, plain read for TXT/MD);
3. split into ~150-word chunks on paragraph or sentence boundaries, with a 30-word overlap;
4. embed all chunks in batches (normalised 384-d vectors);
5. insert `documents`, then `document_chunks`, then `document_embeddings`, and commit.

**Semantic search (Task 4):** question → embedding → `ORDER BY embedding <=> :q LIMIT 5` → passages, similarity scores and document links.

**RAG (Task 5):** retrieve the top 5 → drop passages below similarity 0.30 → if none remain, answer "not enough information" without calling the LLM. Otherwise send the numbered passages and a strict system prompt (use only the sources, cite [n], or say the information is insufficient) → store the answer and sources.

**NL→SQL (Task 6):** LLM sees only four read-only views → SQL is validated (single SELECT, no forbidden keywords, approved views only) → a LIMIT is enforced → it runs as role `kms_nl2sql` in a READ ONLY transaction with a 3-second timeout.

## 5. Security

- The AI never gets write access. NL→SQL uses a separate login role (`kms_nl2sql`) that can SELECT only from four views and has `default_transaction_read_only = on`. The views exclude emails, raw text and vectors.
- Uploads: extension whitelist (PDF/TXT/MD), 20 MB limit, files renamed with a checksum prefix.
- Parameterised SQL everywhere in the application (no string-built queries from user input).
- The local LLM means no confidential text is sent to a third party.

## 6. Folder map

| Path | Content |
|---|---|
| `sql/` | DDL, reference data, read-only role and views |
| `kms/` | Python package: extract, chunking, embeddings, ingest, search, rag, nl2sql, llm, db, demo |
| `app/` | FastAPI app, templates, CSS |
| `sample_documents/` | 13 sample university documents (TXT) |
| `evaluation/` | test questions, `evaluate.py`, results, evaluation report |
| `evidence/` | captured outputs and screenshots |
