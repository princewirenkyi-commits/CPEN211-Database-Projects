"""Task 3: read documents -> extract text -> chunk -> embed -> store in PostgreSQL.

    python -m kms.ingest                 # ingest everything in sample_documents/ (+ course PDFs)
    python -m kms.ingest path/to/file.pdf --title "..." --category "Lecture Notes" --department "Computer Engineering"

Each document is stored in ONE transaction (document row + chunks + embeddings),
so a failure part-way never leaves a half-ingested document.
"""
import argparse
import hashlib
import shutil
import time
from pathlib import Path

from . import config, db
from .chunking import chunk_pages
from .embeddings import embed
from .extract import extract_pages

# Metadata for the bundled sample documents
SAMPLE_MANIFEST = {
    "01_regulations_reassessment_and_progression.txt": ("Regulations Governing Reassessment and Progression", "Academic Regulations", "Academic Affairs Directorate", None),
    "02_registration_and_prerequisites.txt": ("Course Registration, Prerequisites and Credit Limits", "Academic Regulations", "Academic Affairs Directorate", None),
    "03_graduation_requirements_and_classification.txt": ("Conditions for the Award of a Degree and Classification", "Academic Regulations", "Academic Affairs Directorate", None),
    "04_examination_rules_and_misconduct.txt": ("Examination Rules and Academic Misconduct", "Academic Regulations", "Academic Affairs Directorate", None),
    "05_grading_system_and_gpa.txt": ("Grading System and Computation of GPA", "Student Handbook", "Academic Affairs Directorate", None),
    "06_student_handbook_welfare_and_services.txt": ("Student Handbook: Welfare, Accommodation and Support Services", "Student Handbook", "Office of the Dean of Students", None),
    "07_course_outline_CPEN211_database_system_design.txt": ("Course Outline: CPEN 211 Database System Design", "Course Outline", "Computer Engineering", "CPEN 211"),
    "08_course_outline_CPEN203_digital_circuits.txt": ("Course Outline: CPEN 203 Digital Circuits", "Course Outline", "Computer Engineering", "CPEN 203"),
    "09_department_of_computer_engineering_information.txt": ("Department of Computer Engineering: Departmental Information", "Departmental Information", "Computer Engineering", None),
    "10_faq_registration_fees_and_portal.txt": ("FAQ: Registration, Fees and the Student Portal", "FAQ", "Academic Affairs Directorate", None),
    "11_deferment_withdrawal_and_leave.txt": ("Deferment of Programme, Withdrawal and Leave of Absence", "Academic Regulations", "Academic Affairs Directorate", None),
    "12_research_publication_solar_powered_iot_irrigation.txt": ("Research: Low-Cost Solar-Powered IoT Smart Irrigation", "Research Publication", "Agricultural Engineering", None),
    "13_library_and_ict_services_guide.txt": ("Library and ICT Services Guide", "Student Handbook", "Balme Library", None),
}

# Real lecture-note PDFs from the student's own course folders (demonstrates PDF extraction).
# Paths are relative to PROJECT_OUTCOMES/..; missing files are skipped.
# (python/SENG207-Tips.pdf was not used: it is a scanned image PDF with no text layer.)
COURSE_PDFS = [
    ("C++ MATERIALS/Operators-Arithmetic-Cpp.pdf", "Lecture Notes: C++ Arithmetic Operators", "Lecture Notes", "Computer Engineering", "CPEN 215"),
    ("discrete/discrete lab manual.pdf", "Lecture Notes: Discrete Mathematics Lab Manual", "Lecture Notes", "Computer Engineering", "CPEN 213"),
]


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def _id(conn, table, col, value, idcol):
    if value is None:
        return None
    r = conn.execute(f"SELECT {idcol} AS id FROM {table} WHERE {col} = %s", (value,)).fetchone()
    if not r:
        raise ValueError(f"Unknown {table} value: {value!r}")
    return r["id"]


def ingest_file(path: Path, title: str, category: str, department: str, course: str = None,
                uploaded_by: str = "cpen_staff", copy_to_uploads: bool = True) -> dict:
    path = Path(path)
    t0 = time.perf_counter()
    checksum = sha256(path)
    with db.transaction() as conn:
        dup = conn.execute("SELECT document_id, title FROM documents WHERE checksum_sha256 = %s", (checksum,)).fetchone()
        if dup:
            return {"status": "duplicate", "document_id": dup["document_id"], "title": dup["title"]}

        pages = extract_pages(path)                                   # 2. extract
        if not pages:
            raise ValueError(f"No extractable text in {path.name} (scanned image PDF?)")
        chunks = chunk_pages(pages)                                   # 3. chunk
        vectors = embed([c["text"] for c in chunks])                  # 4. embed

        stored = path
        if copy_to_uploads:
            config.UPLOAD_DIR.mkdir(exist_ok=True)
            stored = config.UPLOAD_DIR / f"{checksum[:12]}_{path.name}"
            if not stored.exists():
                shutil.copy2(path, stored)

        doc_id = conn.execute(
            """INSERT INTO documents (title, file_name, file_path, file_type, checksum_sha256, category_id,
                                      department_id, course_id, uploaded_by, page_count, char_count)
               VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s) RETURNING document_id""",
            (title, path.name, str(stored), path.suffix.lower().lstrip("."), checksum,
             _id(conn, "document_categories", "category_name", category, "category_id"),
             _id(conn, "departments", "department_name", department, "department_id"),
             _id(conn, "courses", "course_code", course, "course_id"),
             _id(conn, "users", "username", uploaded_by, "user_id"),
             len(pages), sum(len(t) for _, t in pages))).fetchone()["document_id"]

        for i, (c, v) in enumerate(zip(chunks, vectors)):             # 5. store
            chunk_id = conn.execute(
                """INSERT INTO document_chunks (document_id, chunk_index, page_number, chunk_text, word_count)
                   VALUES (%s, %s, %s, %s, %s) RETURNING chunk_id""",
                (doc_id, i, c["page"], c["text"], c["words"])).fetchone()["chunk_id"]
            conn.execute(
                """INSERT INTO document_embeddings (chunk_id, document_id, model_name, embedding)
                   VALUES (%s, %s, %s, %s)""", (chunk_id, doc_id, config.EMBED_MODEL, v))
    return {"status": "ingested", "document_id": doc_id, "title": title, "pages": len(pages),
            "chunks": len(chunks), "seconds": round(time.perf_counter() - t0, 2)}


def ingest_defaults() -> list[dict]:
    results = []
    for fname, (title, cat, dept, course) in SAMPLE_MANIFEST.items():
        results.append(ingest_file(config.SAMPLE_DIR / fname, title, cat, dept, course))
    course_root = config.ROOT.parent.parent
    for rel, title, cat, dept, course in COURSE_PDFS:
        p = course_root / rel
        if p.exists():
            results.append(ingest_file(p, title, cat, dept, course))
        else:
            results.append({"status": "skipped (file not found)", "title": title})
    return results


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("file", nargs="?")
    ap.add_argument("--title")
    ap.add_argument("--category", default="Lecture Notes")
    ap.add_argument("--department", default="Computer Engineering")
    ap.add_argument("--course")
    a = ap.parse_args()
    results = ingest_defaults() if not a.file else [
        ingest_file(Path(a.file), a.title or Path(a.file).stem, a.category, a.department, a.course)]
    for r in results:
        print(r)
    s = db.query("SELECT (SELECT COUNT(*) FROM documents) docs, (SELECT COUNT(*) FROM document_chunks) chunks, "
                 "(SELECT COUNT(*) FROM document_embeddings) embeddings")[0]
    print(f"TOTAL: {s['docs']} documents, {s['chunks']} chunks, {s['embeddings']} embeddings")


if __name__ == "__main__":
    main()
