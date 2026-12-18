"""Task 4: semantic similarity search with pgvector (+ keyword search for comparison)."""
import re
import time

from . import config, db
from .embeddings import embed_one

SEMANTIC_SQL = """
SELECT c.chunk_id, c.document_id, c.chunk_index, c.page_number, c.chunk_text,
       d.title, d.file_name, cat.category_name, dp.department_name,
       e.embedding <=> %(q)s            AS distance,       -- cosine distance (0 = same meaning)
       1 - (e.embedding <=> %(q)s)      AS similarity      -- cosine similarity
FROM   document_embeddings e
JOIN   document_chunks     c   ON c.chunk_id = e.chunk_id
JOIN   documents           d   ON d.document_id = c.document_id
JOIN   document_categories cat ON cat.category_id = d.category_id
JOIN   departments         dp  ON dp.department_id = d.department_id
WHERE  d.is_approved
ORDER  BY e.embedding <=> %(q)s
LIMIT  %(k)s
"""

# Keyword baseline: PostgreSQL full-text search. Words are OR-ed (a fair, forgiving
# baseline); ranking favours chunks that contain more of the exact words.
KEYWORD_SQL = """
SELECT c.chunk_id, c.document_id, c.chunk_index, c.page_number, c.chunk_text,
       d.title, d.file_name, cat.category_name, dp.department_name,
       ts_rank_cd(c.search_tsv, q) AS similarity, NULL::float AS distance
FROM   document_chunks c
JOIN   documents d ON d.document_id = c.document_id
JOIN   document_categories cat ON cat.category_id = d.category_id
JOIN   departments dp ON dp.department_id = d.department_id,
       to_tsquery('english', %(tsq)s) AS q
WHERE  c.search_tsv @@ q AND d.is_approved
ORDER  BY similarity DESC
LIMIT  %(k)s
"""


def semantic_search(question: str, k: int = config.TOP_K, log: bool = True, user_id=None) -> dict:
    t0 = time.perf_counter()
    q = embed_one(question)                                          # 2. question -> vector
    t_embed = time.perf_counter()
    with db.transaction() as conn:
        rows = conn.execute(SEMANTIC_SQL, {"q": q, "k": k}).fetchall()   # 3-4. compare, top k
        elapsed = (time.perf_counter() - t0) * 1000
        if log:
            qid = db.log_query(conn, question, "semantic_search", elapsed, user_id)
            db.log_sources(conn, qid, rows)
    return {"results": rows, "ms_total": round(elapsed, 1), "ms_embed": round((t_embed - t0) * 1000, 1)}


def _tsquery(question: str) -> str:
    words = re.findall(r"[A-Za-z0-9]+", question.lower())
    return " | ".join(words) if words else "''"


def keyword_search(question: str, k: int = config.TOP_K, log: bool = True) -> dict:
    t0 = time.perf_counter()
    with db.transaction() as conn:
        rows = conn.execute(KEYWORD_SQL, {"tsq": _tsquery(question), "k": k}).fetchall()
        elapsed = (time.perf_counter() - t0) * 1000
        if log:
            qid = db.log_query(conn, question, "keyword_search", elapsed)
            db.log_sources(conn, qid, rows)
    return {"results": rows, "ms_total": round(elapsed, 1)}
