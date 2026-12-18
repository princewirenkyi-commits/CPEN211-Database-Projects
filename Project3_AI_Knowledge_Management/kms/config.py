"""Settings. Every value can be overridden with an environment variable."""
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Main application connection (owner / app user)
DB_DSN = os.environ.get("KMS_DB_DSN", "dbname=university_ai_db host=localhost port=5433")
# Read-only connection used ONLY for AI-generated SQL (Task 6)
NL2SQL_DSN = os.environ.get("KMS_NL2SQL_DSN",
                            "dbname=university_ai_db host=localhost port=5433 user=kms_nl2sql password=ReadOnly#2026")

# Embedding model: all-MiniLM-L6-v2 -> 384-dimensional vectors (matches VECTOR(384))
EMBED_MODEL = os.environ.get("KMS_EMBED_MODEL", "sentence-transformers/all-MiniLM-L6-v2")
EMBED_DIM = 384

# Large language model served locally by Ollama
OLLAMA_URL = os.environ.get("KMS_OLLAMA_URL", "http://localhost:11434")
LLM_MODEL = os.environ.get("KMS_LLM_MODEL", "llama3.2:3b")

# Chunking: ~150 words per passage with 30 words of overlap
CHUNK_WORDS = int(os.environ.get("KMS_CHUNK_WORDS", "150"))
CHUNK_OVERLAP = int(os.environ.get("KMS_CHUNK_OVERLAP", "30"))

# Retrieval
TOP_K = 5
# Cosine similarity below this is treated as "not relevant" for RAG
MIN_SIMILARITY = float(os.environ.get("KMS_MIN_SIMILARITY", "0.30"))

UPLOAD_DIR = ROOT / "uploads"
SAMPLE_DIR = ROOT / "sample_documents"
