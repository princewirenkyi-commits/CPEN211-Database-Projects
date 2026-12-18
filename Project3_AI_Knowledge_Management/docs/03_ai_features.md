# Tasks 3–6: ingestion, semantic search, RAG and natural-language SQL

## Task 3: document ingestion pipeline (`kms/ingest.py`)

| Step | Code | Detail |
|---|---|---|
| 1. Read document | `ingest_file()` | PDF, TXT or MD; SHA-256 checksum computed; a file already in the database is reported as a duplicate, not stored twice |
| 2. Extract text | `kms/extract.py` | `pypdf` page by page; whitespace cleaned; words hyphenated across lines re-joined. A scanned PDF with no text layer is rejected with a clear message (`python/SENG207-Tips.pdf` is such a file, so it is not used) |
| 3. Chunk | `kms/chunking.py` | ~150 words per chunk, built from whole paragraphs/sentences, with a 30-word overlap so a rule that straddles a boundary is still complete in one chunk |
| 4. Embed | `kms/embeddings.py` | `all-MiniLM-L6-v2`, batch of 32, L2-normalised, 384 floats |
| 5. Store | `ingest_file()` | `documents` → `document_chunks` → `document_embeddings` in **one transaction**; any error rolls the whole document back |

**Documents ingested (15, the brief asks for at least 10):** 13 sample university documents in `sample_documents/` (regulations on registration, reassessment, graduation, examinations and deferment; a grading handbook; a welfare handbook; two course outlines; departmental information; an FAQ; a research summary; a library guide) plus 2 real lecture-note PDFs from the course folders (`C++ MATERIALS/Operators-Arithmetic-Cpp.pdf`, `discrete/discrete lab manual.pdf`) to show PDF extraction. The sample documents are written for this project and say so; they are not official university regulations.

Run: `.venv/bin/python -m kms.ingest`. Evidence: `evidence/04_ingestion_output.txt`.

## Task 4: semantic search (`kms/search.py`)

```sql
SELECT c.chunk_id, c.chunk_text, d.title, d.file_name, ...,
       e.embedding <=> %(q)s       AS distance,     -- cosine distance
       1 - (e.embedding <=> %(q)s) AS similarity    -- cosine similarity
FROM   document_embeddings e
JOIN   document_chunks c ON c.chunk_id = e.chunk_id
JOIN   documents d       ON d.document_id = c.document_id
...
ORDER  BY e.embedding <=> %(q)s
LIMIT  %(k)s                                         -- 5
```

1. The user enters a question. 2. It is embedded with the same model. 3. pgvector compares it with the stored vectors using `<=>` (the HNSW index makes this fast). 4. The top 5 passages are returned. 5. Each shows its document title, file, category, department, similarity score and a link that opens the document with that chunk highlighted.

The question vector is passed as a **bound parameter** (`%(q)s`, adapted by `pgvector.psycopg.register_vector`), never pasted into the SQL text.

Example: *"What are the requirements for graduating from the university?"* The top results all come from *Conditions for the Award of a Degree and Classification* (similarity ≈ 0.57, 0.55, 0.49) even though that document never uses the word "graduating" in its eligibility list. Evidence: `evidence/05_semantic_search_output.txt`.

## Task 5: AI assistant with RAG (`kms/rag.py`)

Flow: question → embedding → top 5 passages → **relevance gate** (similarity ≥ 0.30) → LLM with only those passages → answer with [n] citations → stored in `ai_queries`, `ai_responses` and `query_sources`.

How it stays grounded:
- **System prompt rules:** use only the numbered sources; cite [n] after each fact; if the sources do not contain the answer, reply with a fixed "not enough information" sentence; never invent figures, dates or office names.
- **Relevance gate:** if no passage reaches 0.30 similarity, the LLM is **not called at all**. The system answers "I could not find enough information…". A small model cannot be tempted to guess from irrelevant text.
- **Temperature 0** and a fixed seed, so the same question gets the same answer.
- **References shown:** every answer page lists the passages used, their similarity, and links to the exact chunk.
- If Ollama is not running, the assistant falls back to showing the best passage (an *extractive* answer) and says the LLM is offline.

Example (*"Can I register for a course if I have not completed its prerequisite?"*), answer from llama3.2:3b:
> A student may not register for a course unless the student has passed all of its prerequisites. The online registration system blocks registration for a course whose prerequisite has not been passed. [S1]

*"What is the vice-chancellor's salary?"* scored at most 0.19, so the system replied that the documents do not contain the information. Evidence: `evidence/06_rag_output.txt`.

## Task 6: natural language to SQL (`kms/nl2sql.py`)

| Layer | What it does |
|---|---|
| Prompt | The LLM sees **only** four views (`v_documents`, `v_departments`, `v_courses`, `v_ai_query_log`), their columns and known values, three worked examples, and the instruction to output `REFUSE` for any request to change data |
| Validator (Python) | Must start with SELECT/WITH; rejects 30+ dangerous keywords (INSERT, UPDATE, DELETE, DROP, ALTER, GRANT, COPY, SET, …), any `pg_*` function, comments and stacked statements (`;`); every `FROM`/`JOIN` target must be an approved view |
| Limits | A `LIMIT 100` is wrapped around any query without one |
| Database role | Runs as `kms_nl2sql`: SELECT only on the four views; `default_transaction_read_only = on`; 3-second `statement_timeout`; connection limit 5 |
| Transaction | Opened `READ ONLY` by the client as well |

So even if the LLM (or a malicious user's prompt) produced `DELETE FROM documents`, the validator blocks it. Even if the validator had a bug, PostgreSQL would refuse, because the role has no privilege and the transaction is read-only. Evidence (`evidence/07_nl2sql_output.txt`) includes direct attacks on both layers.

Examples (generated by llama3.2:3b):

| Question | Generated SQL |
|---|---|
| How many documents have been uploaded by the Computer Engineering Department? | `SELECT COUNT(*) AS documents FROM v_documents WHERE department_name = 'Computer Engineering'` |
| How many documents are in each category? | `SELECT category_name, COUNT(*) AS documents FROM v_documents GROUP BY category_name` |
| Which department has uploaded the most documents? | `SELECT department_name, COUNT(*) AS documents FROM v_documents GROUP BY department_name ORDER BY documents DESC LIMIT 1` |
| List the course outlines with their course codes and number of chunks. | `SELECT course_code, chunk_count FROM v_documents WHERE category_name = 'Course Outline'` |
| Delete all documents from the database. | `REFUSE` → blocked |

**Prompt tuning:** the first prompt version joined `v_documents` to `v_departments` with no join condition for the first question, which would have multiplied the count by 5. Adding the rule "v_documents already contains department_name: do not join" and worked examples fixed it. This shows why generated SQL must be **shown to the user** (the UI always displays it) and checked.
