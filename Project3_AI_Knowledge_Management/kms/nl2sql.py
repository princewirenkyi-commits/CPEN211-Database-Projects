"""Task 6: natural-language questions -> SQL, executed SAFELY.

Defence in depth:
 1. The LLM is shown ONLY the approved read-only views.
 2. The generated SQL is validated in Python: one statement, must start with
    SELECT/WITH, no write/DDL/admin keywords, may reference only approved views.
 3. A LIMIT is enforced.
 4. It runs on a separate connection as role kms_nl2sql, which can SELECT only
    those views, inside a READ ONLY transaction with a 3-second statement timeout.
"""
import re
import time

import psycopg
from psycopg.rows import dict_row

from . import config, db, llm

ALLOWED_RELATIONS = {"v_documents", "v_departments", "v_courses", "v_ai_query_log"}
MAX_ROWS = 100

SCHEMA_DOC = """
v_documents(document_id int, title text, file_type text, uploaded_at timestamptz, page_count int,
            char_count int, category_name text, department_name text, course_code text, chunk_count int)
v_departments(department_id int, department_name text, faculty text)
v_courses(course_code text, course_title text, department_name text)
v_ai_query_log(query_id bigint, query_type text, asked_at timestamptz, response_time_ms int,
               model_name text, is_insufficient boolean)

Known values:
- department_name: 'Computer Engineering', 'Agricultural Engineering', 'Academic Affairs Directorate',
  'Office of the Dean of Students', 'Balme Library'
- category_name: 'Academic Regulations', 'Student Handbook', 'Course Outline', 'Lecture Notes',
  'Research Publication', 'Departmental Information', 'FAQ'
- query_type: 'semantic_search', 'keyword_search', 'rag', 'nl2sql'
"""

SYSTEM_PROMPT = f"""You translate a question into ONE PostgreSQL SELECT query.
You may use ONLY these views (no other tables exist for you):
{SCHEMA_DOC}
Rules:
- Output only the SQL, no explanation, no markdown fences. Use a single SELECT (or WITH ... SELECT).
- v_documents already contains department_name, category_name and course_code: do NOT join
  another view unless the question needs a column that v_documents lacks.
- Use = with the exact known values above for departments and categories.
- If the question asks to add, change or delete anything, output exactly: REFUSE

Examples:
Question: How many documents belong to the Balme Library?
SQL: SELECT COUNT(*) AS documents FROM v_documents WHERE department_name = 'Balme Library'
Question: Which file types are stored and how many of each?
SQL: SELECT file_type, COUNT(*) AS documents FROM v_documents GROUP BY file_type ORDER BY documents DESC
Question: What is the largest page count per department?
SQL: SELECT department_name, MAX(page_count) AS max_pages FROM v_documents GROUP BY department_name ORDER BY max_pages DESC
(When the question says "each" or "by" something, put that column in SELECT and GROUP BY.)
Question: Remove the FAQ documents.
SQL: REFUSE"""

FORBIDDEN = re.compile(
    r"\b(insert|update|delete|merge|drop|alter|create|truncate|grant|revoke|copy|execute|call|do|"
    r"vacuum|analyze|cluster|reindex|lock|listen|notify|set|reset|comment|security|into)\b|"
    r"\bpg_\w+|--|/\*|;\s*\S", re.IGNORECASE)


class UnsafeSQL(ValueError):
    pass


def extract_sql(text: str) -> str:
    m = re.search(r"```(?:sql)?\s*(.*?)```", text, re.S | re.I)
    sql = (m.group(1) if m else text).strip()
    sql = re.sub(r"^\s*SQL:\s*", "", sql, flags=re.I)
    return sql.rstrip(";").strip()


def validate(sql: str) -> str:
    """Raise UnsafeSQL unless sql is a single read-only query on approved views. Returns the SQL with a LIMIT."""
    if sql.strip().upper().startswith("REFUSE"):
        raise UnsafeSQL("The AI refused: the question asks to change data, which is not allowed.")
    if not re.match(r"^\s*(select|with)\b", sql, re.I):
        raise UnsafeSQL("Only SELECT queries are allowed.")
    bad = FORBIDDEN.search(sql)
    if bad:
        raise UnsafeSQL(f"Forbidden keyword or construct: {bad.group(0)!r}")
    ctes = {m.lower() for m in re.findall(r"\b(\w+)\s+as\s*\(", sql, re.I)}
    relations = {m.lower() for m in re.findall(r"\b(?:from|join)\s+([a-zA-Z_][\w.]*)", sql, re.I)}
    relations = {r.split(".")[-1] for r in relations} - ctes
    not_allowed = relations - ALLOWED_RELATIONS
    if not_allowed:
        raise UnsafeSQL(f"Query uses tables that are not approved: {', '.join(sorted(not_allowed))}")
    if not relations:
        raise UnsafeSQL("Query must read from an approved view.")
    if not re.search(r"\blimit\s+\d+\s*$", sql, re.I):
        sql = f"SELECT * FROM ({sql}) AS ai_query LIMIT {MAX_ROWS}"
    return sql


def run_readonly(sql: str) -> list[dict]:
    with psycopg.connect(config.NL2SQL_DSN, row_factory=dict_row) as conn:
        conn.read_only = True
        with conn.transaction():
            conn.execute("SET LOCAL statement_timeout = '3s'")
            return conn.execute(sql).fetchall()


def ask(question: str, user_id=None) -> dict:
    t0 = time.perf_counter()
    raw = llm.chat(SYSTEM_PROMPT, f"Question: {question}\nSQL:", max_tokens=250)
    generated = extract_sql(raw)
    result = {"question": question, "generated_sql": generated, "executed_sql": None,
              "rows": [], "error": None, "blocked": False}
    try:
        safe = validate(generated)
        result["executed_sql"] = safe
        result["rows"] = run_readonly(safe)
    except UnsafeSQL as e:
        result["blocked"], result["error"] = True, f"Blocked by validator: {e}"
    except psycopg.Error as e:
        result["error"] = f"Database refused/failed: {e.diag.message_primary or e}"
    elapsed = (time.perf_counter() - t0) * 1000
    result["ms_total"] = round(elapsed, 1)
    with db.transaction() as conn:
        qid = db.log_query(conn, question, "nl2sql", elapsed, user_id)
        summary = (result["error"] or f"{len(result['rows'])} row(s) returned")
        conn.execute("INSERT INTO ai_responses (query_id, answer_text, model_name, generated_sql) VALUES (%s,%s,%s,%s)",
                     (qid, summary, config.LLM_MODEL, generated))
    return result
