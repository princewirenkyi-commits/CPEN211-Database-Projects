"""Task 5: Retrieval-Augmented Generation (RAG).

question -> embedding -> pgvector search -> top passages -> LLM (told to use ONLY
those passages and to say when they are insufficient) -> answer + sources.
"""
import re
import time

from . import config, db, llm
from .embeddings import embed_one
from .search import SEMANTIC_SQL

INSUFFICIENT = "I could not find enough information in the approved university documents to answer this question."

SYSTEM_PROMPT = f"""You are the University Knowledge Assistant. You answer students' questions
using ONLY the numbered source passages provided from approved university documents.

Rules:
1. Use only facts stated in the sources. Do not use outside knowledge and do not guess.
2. After each fact, cite its source label exactly as given, e.g. [S1] or [S2][S3].
   Source labels are S1, S2, ... Never cite section numbers from inside a document (like 3.2) as sources.
   Include every condition, exception or waiver the sources mention.
3. If the sources do not contain the answer, reply exactly: "{INSUFFICIENT}"
4. Be concise: at most 6 sentences, plain language, suitable for a student.
5. Never invent regulation numbers, figures, dates or office names."""


def build_prompt(question: str, passages: list[dict]) -> str:
    blocks = [f"[S{i}] (Document: {p['title']})\n{p['chunk_text']}" for i, p in enumerate(passages, start=1)]
    return "SOURCES:\n\n" + "\n\n".join(blocks) + f"\n\nQUESTION: {question}\n\nANSWER (cite [S1], [S2], ...):"


def answer(question: str, k: int = config.TOP_K, user_id=None) -> dict:
    t0 = time.perf_counter()
    qvec = embed_one(question)                                                   # 2
    with db.transaction() as conn:
        retrieved = conn.execute(SEMANTIC_SQL, {"q": qvec, "k": k}).fetchall()  # 3-4
    t_retrieve = time.perf_counter()

    relevant = [r for r in retrieved if r["similarity"] >= config.MIN_SIMILARITY]
    if not relevant:
        text, model, insufficient = INSUFFICIENT, "retrieval-threshold", True   # no LLM call: nothing to ground on
    else:
        try:
            text = llm.chat(SYSTEM_PROMPT, build_prompt(question, relevant))     # 5-6
            model = config.LLM_MODEL
        except llm.LLMUnavailable as e:
            text = ("(LLM offline - showing the most relevant passage instead.) "
                    + relevant[0]["chunk_text"][:600] + f" [S1]\n\n{e}")
            model = "extractive-fallback"
        insufficient = INSUFFICIENT.lower()[:40] in text.lower()
    t_end = time.perf_counter()

    cited = sorted({int(n) for n in re.findall(r"[\[(]S(\d+)[\])]", text) if 0 < int(n) <= len(relevant)})
    elapsed = (t_end - t0) * 1000
    with db.transaction() as conn:                                               # log for "previous questions"
        qid = db.log_query(conn, question, "rag", elapsed, user_id)
        conn.execute("INSERT INTO ai_responses (query_id, answer_text, model_name, is_insufficient) "
                     "VALUES (%s, %s, %s, %s)", (qid, text, model, insufficient))
        db.log_sources(conn, qid, relevant or retrieved)
    return {"query_id": qid, "question": question, "answer": text, "model": model,
            "insufficient": insufficient, "sources": relevant, "cited": cited,
            "all_retrieved": retrieved,
            "ms_retrieval": round((t_retrieve - t0) * 1000, 1),
            "ms_generation": round((t_end - t_retrieve) * 1000, 1), "ms_total": round(elapsed, 1)}
