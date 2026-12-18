"""Task 7: FastAPI web application for the University Knowledge Management System.

Run (from the project folder):
    .venv/bin/uvicorn app.main:app --port 8000
Then open http://localhost:8000
Interactive API docs (JSON endpoints): http://localhost:8000/docs
"""
import sys
from pathlib import Path

from fastapi import FastAPI, File, Form, HTTPException, Request, UploadFile
from fastapi.responses import FileResponse, HTMLResponse, RedirectResponse
from fastapi.staticfiles import StaticFiles
from fastapi.templating import Jinja2Templates

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from kms import config, db, ingest, llm, nl2sql, rag, search  # noqa: E402

HERE = Path(__file__).resolve().parent
app = FastAPI(title="University Knowledge Management System", version="1.0",
              description="CPEN 211 Project 3 - PostgreSQL + pgvector + local LLM")
app.mount("/static", StaticFiles(directory=HERE / "static"), name="static")
templates = Jinja2Templates(directory=HERE / "templates")


def page(request, name, **ctx):
    ctx.setdefault("llm_ok", llm.available())
    ctx.setdefault("llm_model", config.LLM_MODEL)
    return templates.TemplateResponse(request, name, ctx)


def lookups():
    return {"categories": db.query("SELECT category_id, category_name FROM document_categories ORDER BY category_name"),
            "departments": db.query("SELECT department_id, department_name FROM departments ORDER BY department_name"),
            "courses": db.query("SELECT course_code, course_title FROM courses ORDER BY course_code")}


# ------------------------------------------------------------------ dashboard
def dashboard_data():
    totals = db.query("""
        SELECT (SELECT COUNT(*) FROM documents)                                 AS documents,
               (SELECT COUNT(*) FROM document_chunks)                           AS chunks,
               (SELECT COUNT(*) FROM document_embeddings)                       AS embeddings,
               (SELECT COUNT(*) FROM ai_queries)                                AS ai_questions,
               (SELECT COUNT(*) FROM ai_queries WHERE query_type = 'rag')       AS rag_questions,
               (SELECT ROUND(AVG(response_time_ms)) FROM ai_queries WHERE query_type = 'rag') AS avg_rag_ms""")[0]
    by_dept = db.query("""
        SELECT dp.department_name, COUNT(d.document_id) AS documents, COALESCE(SUM(c.n), 0) AS chunks
        FROM departments dp
        LEFT JOIN documents d ON d.department_id = dp.department_id
        LEFT JOIN (SELECT document_id, COUNT(*) n FROM document_chunks GROUP BY document_id) c ON c.document_id = d.document_id
        GROUP BY dp.department_name ORDER BY documents DESC, dp.department_name""")
    by_cat = db.query("""
        SELECT cat.category_name, COUNT(d.document_id) AS documents
        FROM document_categories cat LEFT JOIN documents d USING (category_id)
        GROUP BY cat.category_name ORDER BY documents DESC, cat.category_name""")
    by_type = db.query("SELECT query_type, COUNT(*) AS n, ROUND(AVG(response_time_ms)) AS avg_ms "
                       "FROM ai_queries GROUP BY query_type ORDER BY n DESC")
    return {"totals": totals, "by_dept": by_dept, "by_cat": by_cat, "by_type": by_type}


@app.get("/", response_class=HTMLResponse)
def dashboard(request: Request):
    d = dashboard_data()
    d["max_dept"] = max([r["documents"] for r in d["by_dept"]] + [1])
    return page(request, "dashboard.html", **d)


@app.get("/api/stats")
def api_stats():
    return dashboard_data()


# ------------------------------------------------------------------ documents
@app.get("/documents", response_class=HTMLResponse)
def documents(request: Request, category: str = "", department: str = "", q: str = "", msg: str = ""):
    rows = db.query("""
        SELECT d.document_id, d.title, d.file_type, d.uploaded_at, d.page_count, cat.category_name,
               dp.department_name, co.course_code, u.full_name AS uploader,
               (SELECT COUNT(*) FROM document_chunks c WHERE c.document_id = d.document_id) AS chunks
        FROM documents d
        JOIN document_categories cat ON cat.category_id = d.category_id
        JOIN departments dp ON dp.department_id = d.department_id
        LEFT JOIN courses co ON co.course_id = d.course_id
        LEFT JOIN users u ON u.user_id = d.uploaded_by
        WHERE (%(cat)s = '' OR cat.category_name = %(cat)s)
          AND (%(dep)s = '' OR dp.department_name = %(dep)s)
          AND (%(q)s = '' OR d.title ILIKE '%%' || %(q)s || '%%')
        ORDER BY d.document_id""", {"cat": category, "dep": department, "q": q})
    return page(request, "documents.html", docs=rows, category=category, department=department, q=q,
                msg=msg, **lookups())


@app.post("/documents/upload")
async def upload(file: UploadFile = File(...), title: str = Form(...), category: str = Form(...),
                 department: str = Form(...), course: str = Form("")):
    suffix = Path(file.filename or "").suffix.lower()
    if suffix not in (".pdf", ".txt", ".md"):
        raise HTTPException(400, "Only PDF, TXT or MD files are accepted")
    incoming = config.UPLOAD_DIR / "incoming"
    incoming.mkdir(parents=True, exist_ok=True)
    tmp = incoming / Path(file.filename).name          # keep the original name; ingest copies it to uploads/
    data = await file.read()
    if len(data) > 20 * 1024 * 1024:
        raise HTTPException(413, "File larger than 20 MB")
    tmp.write_bytes(data)
    try:
        r = ingest.ingest_file(tmp, title.strip(), category, department, course or None)
    except ValueError as e:
        return RedirectResponse(f"/documents?msg=Upload failed: {e}", status_code=303)
    finally:
        tmp.unlink(missing_ok=True)
    if r["status"] == "duplicate":
        return RedirectResponse(f"/documents?msg=Already in the system as document {r['document_id']}", status_code=303)
    return RedirectResponse(f"/documents/{r['document_id']}?msg=Ingested: {r['chunks']} chunks embedded in {r['seconds']} s",
                            status_code=303)


@app.get("/documents/{doc_id}", response_class=HTMLResponse)
def document_detail(request: Request, doc_id: int, chunk: int = None, msg: str = ""):
    doc = db.query("""SELECT d.*, cat.category_name, dp.department_name, co.course_code
                      FROM documents d JOIN document_categories cat USING (category_id)
                      JOIN departments dp ON dp.department_id = d.department_id
                      LEFT JOIN courses co ON co.course_id = d.course_id WHERE d.document_id = %s""", (doc_id,))
    if not doc:
        raise HTTPException(404, "Document not found")
    chunks = db.query("SELECT chunk_id, chunk_index, page_number, chunk_text, word_count FROM document_chunks "
                      "WHERE document_id = %s ORDER BY chunk_index", (doc_id,))
    return page(request, "document_detail.html", doc=doc[0], chunks=chunks, highlight=chunk, msg=msg)


@app.get("/documents/{doc_id}/file")
def document_file(doc_id: int):
    r = db.query("SELECT file_path, file_name FROM documents WHERE document_id = %s", (doc_id,))
    if not r or not Path(r[0]["file_path"]).exists():
        raise HTTPException(404, "File not found")
    return FileResponse(r[0]["file_path"], filename=r[0]["file_name"])


# ------------------------------------------------------------------ semantic search
@app.get("/search", response_class=HTMLResponse)
def search_page(request: Request, q: str = "", mode: str = "both"):
    sem = kw = None
    if q.strip():
        if mode in ("semantic", "both"):
            sem = search.semantic_search(q)
        if mode in ("keyword", "both"):
            kw = search.keyword_search(q)
    return page(request, "search.html", q=q, mode=mode, sem=sem, kw=kw)


@app.get("/api/search")
def api_search(q: str, k: int = 5):
    r = search.semantic_search(q, k=min(k, 20))
    return {"question": q, "ms": r["ms_total"], "results": [
        {k2: (float(v) if k2 in ("similarity", "distance") else v) for k2, v in row.items()} for row in r["results"]]}


# ------------------------------------------------------------------ AI assistant (RAG)
def history(limit=15):
    return db.query("""SELECT q.query_id, q.question_text, q.asked_at, q.response_time_ms, r.model_name, r.is_insufficient
                       FROM ai_queries q JOIN ai_responses r USING (query_id)
                       WHERE q.query_type = 'rag' ORDER BY q.asked_at DESC LIMIT %s""", (limit,))


@app.get("/assistant", response_class=HTMLResponse)
def assistant(request: Request, id: int = None):
    shown = None
    if id:
        r = db.query("""SELECT q.query_id, q.question_text AS question, r.answer_text AS answer, r.model_name AS model,
                               r.is_insufficient AS insufficient, q.response_time_ms AS ms_total
                        FROM ai_queries q JOIN ai_responses r USING (query_id) WHERE q.query_id = %s""", (id,))
        if r:
            shown = r[0]
            shown["sources"] = db.query("""
                SELECT s.rank, s.similarity, c.chunk_id, c.chunk_text, c.page_number, d.document_id, d.title
                FROM query_sources s JOIN document_chunks c USING (chunk_id) JOIN documents d USING (document_id)
                WHERE s.query_id = %s ORDER BY s.rank""", (id,))
    return page(request, "assistant.html", result=shown, history=history())


@app.post("/assistant", response_class=HTMLResponse)
def assistant_ask(request: Request, question: str = Form(...)):
    result = rag.answer(question.strip())
    for i, s in enumerate(result["sources"], start=1):
        s["rank"] = i
    return page(request, "assistant.html", result=result, history=history())


@app.post("/api/ask")
def api_ask(question: str = Form(...)):
    r = rag.answer(question)
    return {"answer": r["answer"], "insufficient": r["insufficient"], "model": r["model"], "ms": r["ms_total"],
            "sources": [{"n": i, "title": s["title"], "document_id": s["document_id"], "chunk_id": s["chunk_id"],
                         "similarity": round(float(s["similarity"]), 3)} for i, s in enumerate(r["sources"], 1)]}


# ------------------------------------------------------------------ NL-to-SQL
EXAMPLES = ["How many documents have been uploaded by the Computer Engineering Department?",
            "How many documents are in each category?",
            "Which department has uploaded the most documents?",
            "List the course outlines with their course codes and number of chunks.",
            "What is the average response time of AI questions by query type?"]


@app.get("/nl2sql", response_class=HTMLResponse)
def nl2sql_page(request: Request):
    return page(request, "nl2sql.html", result=None, examples=EXAMPLES)


@app.post("/nl2sql", response_class=HTMLResponse)
def nl2sql_ask(request: Request, question: str = Form(...)):
    try:
        result = nl2sql.ask(question.strip())
    except llm.LLMUnavailable as e:
        result = {"question": question, "error": str(e), "rows": [], "generated_sql": None, "blocked": False}
    return page(request, "nl2sql.html", result=result, examples=EXAMPLES)


@app.get("/health")
def health():
    ext = db.query("SELECT extversion FROM pg_extension WHERE extname = 'vector'")
    return {"database": "ok", "pgvector": ext[0]["extversion"] if ext else None,
            "llm": config.LLM_MODEL if llm.available() else "unavailable", "embedding_model": config.EMBED_MODEL}
