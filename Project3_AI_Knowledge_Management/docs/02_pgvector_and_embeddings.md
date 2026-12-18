# Task 2: pgvector, embeddings and vector search

## 1. Installing pgvector

pgvector is a PostgreSQL extension. It must be built for the **same major version** as the server it is loaded into.

**What was done on this machine:** this Mac runs PostgreSQL 15 (port 5432) for Projects 1 and 2. Building pgvector 0.8.1 from source for PostgreSQL 15 **failed** (`src/bitutils.c` did not compile with Apple clang 17 on macOS 27). Homebrew's ready-made package, pgvector 1.0.0, is built only for PostgreSQL 18 and 19. So Project 3 uses the Homebrew **PostgreSQL 18** that was already installed, started on **port 5433** so both servers run side by side:

```bash
brew install pgvector        # pgvector 1.0.0 for postgresql@18 and @19
LC_ALL=en_US.UTF-8 /opt/homebrew/opt/postgresql@18/bin/pg_ctl \
    -D /opt/homebrew/var/postgresql@18 -o "-p 5433" -l /tmp/pg18.log start
psql -p 5433 -d postgres -c "SELECT name, default_version FROM pg_available_extensions WHERE name = 'vector';"
#  name  | default_version
#  vector| 1.0.0
```

(`LC_ALL` is needed because without it PostgreSQL 18 on macOS stops with "postmaster became multithreaded during startup".)

Other platforms:

```bash
# Build from source for any version (needs a compiler and the server's pg_config):
git clone --branch v1.0.0 https://github.com/pgvector/pgvector.git && cd pgvector
make PG_CONFIG=/path/to/pg_config && make install PG_CONFIG=/path/to/pg_config
# Ubuntu/Debian:  sudo apt install postgresql-18-pgvector
# Windows:        pgvector installer / Stack Builder, or build with nmake (see pgvector README)
```

Then enable it in the database (this is done in `sql/01_create_database.sql`):

```sql
CREATE EXTENSION IF NOT EXISTS vector;
SELECT extname, extversion FROM pg_extension WHERE extname = 'vector';
```

The evidence is in `evidence/00_pgvector_installed.txt`.

## 2. What is an embedding?

An **embedding** is a list of numbers (a vector) that represents the *meaning* of a piece of text. A neural network (here `all-MiniLM-L6-v2`) has been trained on a billion sentence pairs so that texts with similar meaning get vectors that point in similar directions.

| Text | First 4 of its 384 numbers (illustrative) |
|---|---|
| "requirements for graduating" | 0.041, −0.087, 0.112, 0.006, … |
| "conditions for the award of a degree" | 0.038, −0.079, 0.120, 0.011, … (close) |
| "library opening hours" | −0.065, 0.031, −0.004, 0.092, … (far) |

The two graduation phrases share almost no words, yet their vectors are close. This is why embeddings find the regulation even when the student's wording differs from the document's.

## 3. Why embeddings are useful in AI applications

- **Search by meaning, not spelling:** synonyms, paraphrases and different phrasing still match ("drop out for a year" finds "deferment of programme").
- **Grounding a language model (RAG):** we can fetch the few passages relevant to a question and give only those to the LLM, so it answers from the university's own documents.
- **One representation for many tasks:** the same vectors support clustering, duplicate detection and recommendation ("related documents").
- **Cheap to compare:** comparing two 384-number vectors takes microseconds, so millions can be searched.

## 4. Vector database vs traditional relational database

| | Relational (plain PostgreSQL) | Vector database / vector search |
|---|---|---|
| Stores | rows of typed values | high-dimensional vectors (plus metadata) |
| Typical question | "documents WHERE department = 'Computer Engineering'" (exact match, ranges, joins) | "the 5 passages *most similar* to this question" (nearest neighbours) |
| Answer is | exactly true or false for each row | ranked by distance; "closest", not "equal" |
| Index | B-tree, hash, GIN | approximate-nearest-neighbour: HNSW, IVFFlat |
| Strength | consistency, transactions, constraints, joins | semantic similarity, unstructured data |

**pgvector gives us both in one system**: the same SQL query can filter by department (relational) *and* rank by meaning (vector), inside ACID transactions, with foreign keys from embeddings to chunks to documents. There is no second database to keep in sync.

## 5. How pgvector extends PostgreSQL

1. **A new data type:** `VECTOR(n)` stores n 32-bit floats (`document_embeddings.embedding VECTOR(384)`).
2. **Distance operators:**
   - `<=>` cosine distance (1 − cosine similarity). We use this one because MiniLM vectors are normalised and cosine measures the *direction* (meaning), not length.
   - `<->` Euclidean (L2) distance.
   - `<#>` negative inner product.
3. **Index types:** `HNSW` (hierarchical navigable small-world graph: fast and accurate, used here) and `IVFFlat` (clusters, faster to build).
   ```sql
   CREATE INDEX idx_embeddings_hnsw ON document_embeddings
       USING hnsw (embedding vector_cosine_ops) WITH (m = 16, ef_construction = 64);
   ```
4. **Works with everything PostgreSQL already has:** joins, WHERE filters, transactions, roles, backups (`pg_dump` includes the vectors).

Nearest-neighbour query used by the system (Task 4):

```sql
SELECT c.chunk_text, d.title, 1 - (e.embedding <=> $1) AS similarity
FROM document_embeddings e
JOIN document_chunks c ON c.chunk_id = e.chunk_id
JOIN documents d       ON d.document_id = c.document_id
ORDER BY e.embedding <=> $1      -- $1 = the question's 384-number vector
LIMIT 5;
```

## 6. What vector dimensions mean

The **dimension** is how many numbers are in each vector. `all-MiniLM-L6-v2` outputs **384** dimensions, so the column is `VECTOR(384)`, and pgvector rejects a vector of any other length. Each dimension is a learned "feature" of meaning. No single dimension means something a human would name; meaning is spread across all of them.

- **More dimensions** (e.g. 768 or 1536) can capture finer distinctions, but each vector takes more storage (384 × 4 bytes ≈ 1.5 KB; 1536 × 4 ≈ 6 KB) and comparisons are slower.
- **Fewer dimensions** are faster and smaller but may blur similar topics together.
- The question and the documents **must** be embedded by the *same* model, because vectors from different models live in different "spaces" and are not comparable. That is why `document_embeddings.model_name` is stored.

384 is a good balance for a university-sized collection: small, fast on a laptop CPU, and accurate enough (see the evaluation report).
