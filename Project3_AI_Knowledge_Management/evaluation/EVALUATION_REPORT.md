# Task 8: evaluation report

The measured numbers (hit rates, correctness, timings, and every answer) are produced by `evaluation/evaluate.py` and written to [`results.md`](results.md) and [`results.csv`](results.csv). This report explains the method and what the results mean.

## 1. Method

**Test set:** 15 questions (the brief asks for at least 10), listed in `evaluate.py`:
- 13 answerable questions, each with the document that *should* answer it and the facts a correct answer must contain. Examples: graduation (144 credits, FGPA 1.50), prerequisites (Head of Department waiver), failing a core course (repeat), first class (3.60), GPA calculation, credit limits (12/24), missed exam (medical report within 48 hours), deferment, library borrowing (4 books), the CPEN 211 prerequisite (CPEN 201), counselling, the irrigation research result (38 %), and a forgotten portal password.
- 2 **unanswerable** questions (World Cup winner, Accra–Kumasi bus fare). The correct behaviour is to say the information is not available.

**For each question we record:**

| Measure | How |
|---|---|
| Retrieval quality | rank of the expected document in the top 5 for **semantic** (pgvector) and **keyword** (PostgreSQL full-text `ts_rank_cd`, words OR-ed) search; hit@1, hit@5, mean reciprocal rank |
| Verification of AI answers | each answer lists its cited sources; `query_sources` stores exactly which chunks the model saw, so every claim can be checked against the passage |
| Correctness | all expected facts appear in the answer, at least one source is cited, and the answer is not a refusal; for unanswerable questions, correct = refused |
| Response time | embedding plus search time; RAG split into retrieval and LLM generation |

**Environment:** MacBook (Apple Silicon), PostgreSQL 18.4 + pgvector 1.0.0 with an HNSW index, `all-MiniLM-L6-v2` on CPU, `llama3.2:3b` (Q4, 2 GB) on Ollama.

## 2. Semantic vs keyword search: measured

| Metric (13 answerable questions) | Semantic (pgvector) | Keyword (full-text) |
|---|---|---|
| Right document ranked 1st (hit@1) | 12/13 | 12/13 |
| Right document in top 5 (hit@5) | 13/13 | 13/13 |
| Mean reciprocal rank | 0.96 | 0.96 |
| Median search time | ~50 ms | ~10 ms |

**The two methods tied on this test set.** That is an honest and useful result:

- **Why keyword search did so well here:** the 13 documents are on clearly different topics, and our keyword baseline is generous (any question word may match, ranked by how many match). Almost every question contains at least one distinctive word that appears only in the right document ("prerequisite", "counselling", "library", "irrigation").
- **Where they differed:**
  - *"Can I take a break from my studies for a year?"* Semantic ranked the **Deferment** regulation 1st; keyword ranked it 2nd. The question never uses "defer", so semantic search matched on meaning.
  - *"What is the prerequisite for CPEN 211?"* Keyword ranked the CPEN 211 outline 1st (the exact code `211` appears only there); semantic ranked it 2nd, because the *registration and prerequisites* regulation is about prerequisites in general. Exact codes and numbers are where full-text search is stronger.
- **What the numbers do not show:** with a larger collection of overlapping documents, or questions with no shared words, keyword search degrades much faster. The "take a break" case is a small example. Semantic search also always returns *something*, while keyword search returns nothing when no word matches. That is why the assistant needs a relevance threshold (§4).
- **Speed:** keyword search is about 5× faster, but both take milliseconds. Most of the semantic time is embedding the question on the CPU; the pgvector HNSW lookup itself is under a few ms.

A production system should use **hybrid search**, combining both rankings (e.g. reciprocal-rank fusion), so exact codes and paraphrases are both handled.

## 3. Answer quality and response time: measured

### Three runs: finding and fixing a citation problem

| Run | Change | Correct (13 answerable) | Correct refusals (2) |
|---|---|---|---|
| 1 | sources labelled `[1]`…`[5]` | 10/13 | 2/2 |
| 2 | sources relabelled `[S1]`…`[S5]` | 10/13 | 2/2 |
| 3 | citation parser accepts `[S1]` and `(S1)` | **11/13** | **2/2** |

- **Run 1:** the facts were right, but in two answers (credit limits, missed exam) the model cited the regulation's own **section numbers** (`[3.2]`) instead of the source numbers, so the citations pointed nowhere. Numbered sources clash with numbered regulations. Run 1's full output is kept in `results_run1_numeric_citations.md`.
- **Run 2:** the `S` labels fixed that confusion, but the model sometimes wrote `(S1)` instead of `[S1]`.
- **Run 3:** the parser accepts both bracket styles. Answers with **no** citation are still marked wrong.

### Remaining failures (run 3)
1. *"Can I register for a course if I have not completed its prerequisite?"* The answer is correct (you may not; the system blocks it) but **incomplete**: it omits that the Head of Department can grant a waiver, although that passage was retrieved. The small model stopped at the first rule.
2. *"What is the prerequisite for CPEN 211?"* The answer is correct (CPEN 201) but **gives no citation**, so a reader cannot verify it from the answer alone.

Both the off-topic questions (World Cup, bus fare) were refused by the relevance gate in about 17 ms, without calling the LLM.

### Response time
- **Median total answer time: about 1.5 s** (run 3). Retrieval (embedding + pgvector) has a median of about 17 ms; nearly all the time is **LLM generation** (median about 1.9 s, longest about 8.7 s for the long graduation answer).
- **Cold start:** the first question after the web app starts takes about 8 s extra while the embedding model loads into memory.
- **NL→SQL:** about 0.6–2 s per question (short output).
- **Ingestion:** about 0.03–0.8 s per document once the model is loaded (19-page PDF: 0.83 s).

## 4. How poor retrieval affects answer quality

RAG can only be as good as what it retrieves:

1. **Wrong passage retrieved → wrong or partial answer.** If the passage about *resit* examinations is retrieved instead of the one about *repeating* core courses, the model will faithfully summarise the wrong rule, and the citation makes it look authoritative.
2. **Right document, wrong chunk → incomplete answer.** The graduation conditions span two chunks. If only one is retrieved, the answer silently omits conditions (e.g. industrial attachment). Chunk overlap and retrieving 5 chunks reduce this.
3. **Nothing relevant → hallucination risk.** Without the similarity threshold, an off-topic question still gets 5 "nearest" passages (similarity ≈ 0.1–0.2), and a small model may try to build an answer from them. Our gate (0.30) stops this. Measured: the off-topic questions' best passages scored 0.147, 0.192 (and 0.189 for "vice-chancellor's salary" in the demo), while the on-topic questions' best passages scored 0.398–0.731. The gap is real but narrow: the lowest on-topic score ("miss an exam because I am sick", 0.398) is only 0.1 above the threshold (see limitation 4).
4. **Conflicting passages → hedged or mixed answers.** Two documents might state different numbers (e.g. an old and a new handbook). Approval flags (`is_approved`) and versioning are needed.

**Lesson:** evaluate retrieval separately (hit@k) before blaming the LLM. Most wrong answers trace back to retrieval.

## 5. Limitations

1. **Small local LLM.** `llama3.2:3b` is free and private but sometimes over-summarises, or writes SQL that is valid but answers a slightly different question. Example: "average response time by query type" produced an overall average without GROUP BY. A larger model (8B+) or a hosted model would be more accurate, at the cost of speed, hardware or privacy.
2. **Fixed-size chunking ignores document structure.** A rule split across two chunks may be retrieved only partly; tables (like the grade table) are flattened into text.
3. **English-only embeddings, no OCR.** `all-MiniLM-L6-v2` is trained mainly on English. Scanned PDFs without a text layer cannot be ingested (`SENG207-Tips.pdf` was rejected for this reason).
4. **Similarity threshold is a single global number.** 0.30 works for this collection but would need re-tuning for other models or documents. Borderline questions may be wrongly refused or wrongly answered.
5. **Automatic correctness check is keyword-based.** "All expected facts present" can miss a correct paraphrase or accept an answer that also contains an error. A human still has to read the answers (they are all printed in `results.md`).
6. **NL→SQL limited to four views by design.** This is safe, but questions about anything outside those views cannot be answered.
7. **Sample documents.** The regulations are realistic samples written for this project, not the official university documents, so answers must not be taken as official advice.

## 6. Conclusion

pgvector lets PostgreSQL act as both the system of record and the semantic search engine, with ordinary SQL, transactions and permissions. Semantic retrieval finds the right regulation even when the student's words differ. The relevance gate, strict prompt and visible citations keep the assistant honest. The weakest links are the small LLM and naive chunking; both can be upgraded without changing the database design.
