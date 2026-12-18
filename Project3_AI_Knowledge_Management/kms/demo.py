"""Prints the evidence for Tasks 4, 5 and 6 (used to make evidence/*.txt).

    .venv/bin/python -m kms.demo search   # Task 4
    .venv/bin/python -m kms.demo rag      # Task 5
    .venv/bin/python -m kms.demo nl2sql   # Task 6
"""
import sys
import textwrap

from . import nl2sql, rag, search
from .search import SEMANTIC_SQL


def show_search():
    q = "What are the requirements for graduating from the university?"
    print("TASK 4 - SEMANTIC SEARCH\nSQL used (the question vector is passed as parameter %(q)s):")
    print(textwrap.indent(SEMANTIC_SQL.strip(), "    "))
    r = search.semantic_search(q)
    print(f"\nQuestion: {q}\nTop {len(r['results'])} passages ({r['ms_total']} ms, of which embedding the question {r['ms_embed']} ms):\n")
    for i, x in enumerate(r["results"], 1):
        print(f"{i}. similarity {x['similarity']:.4f} | distance {x['distance']:.4f} | {x['title']} (chunk {x['chunk_index']}, {x['file_name']})")
        print(textwrap.indent(textwrap.fill(x["chunk_text"][:400] + "...", 100), "     "), "\n")


def show_rag():
    for q in ["Can I register for a course if I have not completed its prerequisite?",
              "What are the requirements for graduating from the university?",
              "What is the vice-chancellor's salary?"]:
        r = rag.answer(q)
        print("=" * 100, f"\nQUESTION: {q}\nMODEL: {r['model']} | retrieval {r['ms_retrieval']} ms | "
              f"generation {r['ms_generation']} ms | insufficient={r['insufficient']}\n")
        print("ANSWER:\n" + textwrap.indent(textwrap.fill(r["answer"], 100, replace_whitespace=False), "  "))
        print("\nSOURCES:")
        for i, s in enumerate(r["sources"], 1):
            print(f"  [S{i}] {s['title']} (chunk {s['chunk_index']}, similarity {s['similarity']:.3f})"
                  f"{'  <- cited' if i in r['cited'] else ''}")
        if not r["sources"]:
            top = r["all_retrieved"][0]
            print(f"  (none above the {rag.config.MIN_SIMILARITY} threshold; best was {top['similarity']:.3f}: {top['title']})")
        print()


def show_nl2sql():
    for q in ["How many documents have been uploaded by the Computer Engineering Department?",
              "How many documents are in each category?",
              "Which department has uploaded the most documents?",
              "List the course outlines with their course codes and number of chunks.",
              "Delete all documents from the database."]:
        r = nl2sql.ask(q)
        print("=" * 100, f"\nQUESTION: {q}\nGENERATED SQL: {r['generated_sql']}\nEXECUTED SQL:  {r['executed_sql']}")
        if r["error"]:
            print("RESULT: " + r["error"])
        else:
            print(f"RESULT ({len(r['rows'])} rows):")
            for row in r["rows"][:10]:
                print("   ", dict(row))
        print()
    print("=" * 100, "\nDIRECT ATTACKS ON THE VALIDATOR (no LLM involved):")
    for sql in ["DELETE FROM documents", "SELECT * FROM users", "SELECT 1; DROP TABLE documents",
                "SELECT pg_read_file('/etc/passwd')", "UPDATE documents SET is_approved = false",
                "SELECT * FROM document_embeddings"]:
        try:
            nl2sql.validate(sql)
            print(f"  ALLOWED?! {sql}")
        except nl2sql.UnsafeSQL as e:
            print(f"  blocked: {sql:<45} -> {e}")
    print("\nDATABASE-LEVEL CHECK (even if the validator were bypassed, the kms_nl2sql role refuses):")
    for sql in ["SELECT COUNT(*) FROM users", "DELETE FROM documents", "SELECT pg_sleep(5)"]:
        try:
            nl2sql.run_readonly(sql)
            print(f"  ran?! {sql}")
        except Exception as e:
            print(f"  refused: {sql:<30} -> {str(e).splitlines()[0]}")


if __name__ == "__main__":
    {"search": show_search, "rag": show_rag, "nl2sql": show_nl2sql}[sys.argv[1]]()
