"""Task 3 step 4: turn text into 384-dimensional vector embeddings.

Model: sentence-transformers/all-MiniLM-L6-v2 (runs locally, no internet
needed after the first download). Vectors are L2-normalised, so cosine
similarity = dot product and pgvector's <=> (cosine distance) = 1 - similarity.
"""
from functools import lru_cache

import numpy as np

from . import config


@lru_cache(maxsize=1)
def model():
    from sentence_transformers import SentenceTransformer
    m = SentenceTransformer(config.EMBED_MODEL)
    assert m.get_sentence_embedding_dimension() == config.EMBED_DIM, "model dimension must match VECTOR(384)"
    return m


def embed(texts: list[str]) -> np.ndarray:
    return model().encode(texts, batch_size=32, normalize_embeddings=True,
                          convert_to_numpy=True, show_progress_bar=False).astype(np.float32)


def embed_one(text: str) -> np.ndarray:
    return embed([text])[0]
