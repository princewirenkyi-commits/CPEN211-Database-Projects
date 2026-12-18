"""Task 3 step 3: split text into overlapping passages ("chunks").

Why chunk? An embedding summarises the meaning of a piece of text in 384
numbers. A whole 10-page document squeezed into one vector loses detail, so
we embed passages of ~150 words. Consecutive chunks overlap by ~30 words so a
sentence that falls on a boundary is still found complete in one chunk.
Chunks are built from whole paragraphs/sentences where possible.
"""
import re

from . import config


def _units(text: str) -> list[str]:
    """Paragraphs, further split into sentences when a paragraph is long."""
    units = []
    for para in re.split(r"\n\s*\n", text):
        para = " ".join(para.split())
        if not para:
            continue
        if len(para.split()) <= config.CHUNK_WORDS:
            units.append(para)
        else:
            units.extend(s for s in re.split(r"(?<=[.!?])\s+", para) if s)
    return units


def chunk_text(text: str, max_words: int = None, overlap: int = None) -> list[str]:
    max_words = max_words or config.CHUNK_WORDS
    overlap = config.CHUNK_OVERLAP if overlap is None else overlap
    chunks, current = [], []
    for unit in _units(text):
        words = unit.split()
        if current and len(current) + len(words) > max_words:
            chunks.append(" ".join(current))
            current = current[-overlap:] if overlap else []
        current.extend(words)
        while len(current) > max_words * 1.5:          # a single very long sentence
            chunks.append(" ".join(current[:max_words]))
            current = current[max_words - overlap:]
    if current and (not chunks or len(current) > overlap):
        chunks.append(" ".join(current))
    return chunks


def chunk_pages(pages: list[tuple[int, str]]) -> list[dict]:
    """[(page, text)] -> [{'page': n, 'text': ..., 'words': n}] in reading order."""
    out = []
    for page_no, text in pages:
        for c in chunk_text(text):
            out.append({"page": page_no, "text": c, "words": len(c.split())})
    return out
