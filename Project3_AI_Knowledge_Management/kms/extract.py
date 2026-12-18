"""Task 3 step 2: extract text from PDF or TXT/MD files, page by page."""
import re
from pathlib import Path

from pypdf import PdfReader


def clean(text: str) -> str:
    text = text.replace("\x00", " ")
    text = re.sub(r"-\n(\w)", r"\1", text)          # join words hyphenated across lines
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text.strip()


def extract_pages(path: Path) -> list[tuple[int, str]]:
    """Returns [(page_number, text), ...]. TXT/MD files count as one page."""
    suffix = path.suffix.lower()
    if suffix == ".pdf":
        reader = PdfReader(str(path))
        pages = []
        for i, page in enumerate(reader.pages, start=1):
            t = clean(page.extract_text() or "")
            if t:
                pages.append((i, t))
        return pages
    if suffix in (".txt", ".md"):
        return [(1, clean(path.read_text(encoding="utf-8", errors="replace")))]
    raise ValueError(f"Unsupported file type: {suffix} (use PDF, TXT or MD)")
