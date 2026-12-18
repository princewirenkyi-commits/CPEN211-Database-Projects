"""Draws docs/ER_diagram.svg for Project 3.   python3 tools/draw_erd.py"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent.parent / "_shared_tools"))
from erd_svg import render  # noqa: E402

C1, C2, C3 = 40, 540, 1040
E = [
    dict(name="DEPARTMENTS", x=C1, y=260, attrs=[
        ("PK", "department_id", "serial"), ("UK", "department_name", "varchar(100)"), ("", "faculty", "varchar(100)")]),
    dict(name="USERS", x=C1, y=440, attrs=[
        ("PK", "user_id", "serial"), ("UK", "username", "varchar(50)"), ("", "full_name", "varchar(100)"),
        ("UK", "email", "varchar(100)"), ("", "role", "student|staff|admin"), ("FK", "department_id", "int"),
        ("", "created_at", "timestamptz")]),
    dict(name="COURSES", x=C1, y=80, attrs=[
        ("PK", "course_id", "serial"), ("UK", "course_code", "varchar(10)"), ("", "course_title", "varchar(120)"),
        ("FK", "department_id", "int")]),
    dict(name="DOCUMENT_CATEGORIES", x=C2, y=80, attrs=[
        ("PK", "category_id", "serial"), ("UK", "category_name", "varchar(60)"), ("", "description", "varchar(200)")]),
    dict(name="DOCUMENTS", x=C2, y=290, attrs=[
        ("PK", "document_id", "serial"), ("", "title", "varchar(200)"), ("", "file_name", "varchar(255)"),
        ("", "file_path", "text"), ("", "file_type", "pdf|txt|md"), ("UK", "checksum_sha256", "char(64)"),
        ("FK", "category_id", "int"), ("FK", "department_id", "int"), ("FK", "course_id (optional)", "int"),
        ("FK", "uploaded_by", "int"), ("", "uploaded_at", "timestamptz"), ("", "page_count", "int"),
        ("", "char_count", "int"), ("", "is_approved", "boolean")]),
    dict(name="DOCUMENT_CHUNKS", x=C3, y=480, attrs=[
        ("PK", "chunk_id", "bigint identity"), ("FK", "document_id", "int"), ("", "chunk_index", "int"),
        ("", "page_number", "int"), ("", "chunk_text", "text"), ("", "word_count", "int"),
        ("", "search_tsv (generated)", "tsvector")]),
    dict(name="DOCUMENT_EMBEDDINGS", x=C3, y=760, colour="#1f7a5a", attrs=[
        ("PK", "embedding_id", "bigint identity"), ("FK", "chunk_id", "bigint"), ("FK", "document_id", "int"),
        ("", "model_name", "varchar(100)"), ("", "embedding", "VECTOR(384)"), ("", "created_at", "timestamptz")]),
    dict(name="AI_QUERIES", x=C1, y=690, attrs=[
        ("PK", "query_id", "bigint identity"), ("FK", "user_id", "int"), ("", "question_text", "text"),
        ("", "query_type", "varchar(15)"), ("", "asked_at", "timestamptz"), ("", "response_time_ms", "int")]),
    dict(name="AI_RESPONSES", x=C1, y=920, attrs=[
        ("PK", "response_id", "bigint identity"), ("FK", "query_id (unique)", "bigint"), ("", "answer_text", "text"),
        ("", "model_name", "varchar(100)"), ("", "generated_sql", "text"), ("", "is_insufficient", "boolean")]),
    dict(name="QUERY_SOURCES", x=C2, y=690, colour="#7a4f9a", attrs=[
        ("PK,FK", "query_id", "bigint"), ("PK,FK", "chunk_id", "bigint"), ("", "rank", "smallint"),
        ("", "similarity", "numeric(6,4)")]),
]
R = [
    dict(**{"from": "DEPARTMENTS", "to": "USERS"}, label="has members", from_card="0..1", to_card="0..*"),
    dict(**{"from": "DEPARTMENTS", "to": "COURSES"}, label="offers", from_card="1", to_card="0..*"),
    dict(**{"from": "DEPARTMENTS", "to": "DOCUMENTS"}, label="owns", from_card="1", to_card="0..*"),
    dict(**{"from": "DOCUMENT_CATEGORIES", "to": "DOCUMENTS"}, label="classifies", from_card="1", to_card="0..*"),
    dict(**{"from": "USERS", "to": "DOCUMENTS"}, label="uploads", from_card="0..1", to_card="0..*"),
    dict(**{"from": "COURSES", "to": "DOCUMENTS"}, label="relates to", from_card="0..1", to_card="0..*", dashed=True),
    dict(**{"from": "DOCUMENTS", "to": "DOCUMENT_CHUNKS"}, label="split into", from_card="1", to_card="1..*"),
    dict(**{"from": "DOCUMENT_CHUNKS", "to": "DOCUMENT_EMBEDDINGS"}, label="embedded as", from_card="1", to_card="1..*"),
    dict(**{"from": "USERS", "to": "AI_QUERIES"}, label="asks", from_card="0..1", to_card="0..*"),
    dict(**{"from": "AI_QUERIES", "to": "AI_RESPONSES"}, label="answered by (1:1)", from_card="1", to_card="0..1"),
    dict(**{"from": "AI_QUERIES", "to": "QUERY_SOURCES"}, label="retrieved", from_card="1", to_card="0..*"),
    dict(**{"from": "DOCUMENT_CHUNKS", "to": "QUERY_SOURCES"}, label="cited in", from_card="1", to_card="0..*"),
]
svg = render("CPEN 211 Project 3: university_ai_db ER Diagram", E, R, width=1380, height=1140,
             subtitle="Green: pgvector table (VECTOR(384)). Purple: QUERY_SOURCES resolves the M:N between AI_QUERIES and DOCUMENT_CHUNKS")
out = HERE.parent / "docs" / "ER_diagram.svg"
out.write_text(svg)
print("wrote", out)
