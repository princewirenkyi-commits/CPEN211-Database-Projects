"""Task 5/6: talk to the Large Language Model served locally by Ollama."""
import requests

from . import config


class LLMUnavailable(RuntimeError):
    pass


def chat(system: str, user: str, temperature: float = 0.0, max_tokens: int = 400) -> str:
    try:
        r = requests.post(f"{config.OLLAMA_URL}/api/chat", timeout=180, json={
            "model": config.LLM_MODEL,
            "stream": False,
            "options": {"temperature": temperature, "num_predict": max_tokens, "seed": 211},
            "messages": [{"role": "system", "content": system},
                         {"role": "user", "content": user}],
        })
    except requests.ConnectionError as e:
        raise LLMUnavailable(f"Ollama is not running at {config.OLLAMA_URL}. Start it with `ollama serve`.") from e
    if r.status_code == 404:
        raise LLMUnavailable(f"Model {config.LLM_MODEL} not found. Run `ollama pull {config.LLM_MODEL}`.")
    r.raise_for_status()
    return r.json()["message"]["content"].strip()


def available() -> bool:
    try:
        tags = requests.get(f"{config.OLLAMA_URL}/api/tags", timeout=3).json()
        return any(m["name"].startswith(config.LLM_MODEL) for m in tags.get("models", []))
    except Exception:
        return False
