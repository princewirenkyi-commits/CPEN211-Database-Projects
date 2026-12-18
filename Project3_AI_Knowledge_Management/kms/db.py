"""Database connections (psycopg 3 + pgvector type adapter)."""
from contextlib import contextmanager

import psycopg
from pgvector.psycopg import register_vector
from psycopg.rows import dict_row

from . import config


def connect():
    conn = psycopg.connect(config.DB_DSN, row_factory=dict_row)
    register_vector(conn)   # lets us pass numpy arrays as VECTOR parameters
    return conn


@contextmanager
def transaction():
    """One connection, one transaction: commit on success, roll back on any error."""
    conn = connect()
    try:
        yield conn
        conn.commit()
    except Exception:
        conn.rollback()
        raise
    finally:
        conn.close()


def query(sql, params=()):
    with transaction() as conn:
        cur = conn.execute(sql, params)
        return cur.fetchall() if cur.description else []


def log_query(conn, question, query_type, elapsed_ms, user_id=None):
    return conn.execute(
        "INSERT INTO ai_queries (user_id, question_text, query_type, response_time_ms) "
        "VALUES (%s, %s, %s, %s) RETURNING query_id",
        (user_id, question, query_type, int(elapsed_ms))).fetchone()["query_id"]


def log_sources(conn, query_id, results):
    for rank, r in enumerate(results, start=1):
        conn.execute("INSERT INTO query_sources (query_id, chunk_id, rank, similarity) VALUES (%s, %s, %s, %s) "
                     "ON CONFLICT DO NOTHING", (query_id, r["chunk_id"], rank, round(float(r["similarity"]), 4)))
