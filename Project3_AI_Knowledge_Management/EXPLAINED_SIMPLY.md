# Project 3 explained simply

*No computer science background needed.*

## What did we build?

A **smart university library assistant**. You give it the university's documents (rules, handbooks, course outlines). Then anyone can:

1. **Search by meaning.** Type "can I take a year off?" and it finds the rule on *deferment*, even though you never typed that word.
2. **Ask a question and get a short answer**, with the exact pages it came from, like a friend who has read every rulebook and always shows you where it says so.
3. **Ask questions about the collection itself**, like "how many documents does Computer Engineering have?", and the computer writes the database query for you, safely.

## The big ideas, with everyday comparisons

### 1. The filing cabinet (PostgreSQL)
The database is a very organised filing cabinet. Each drawer (table) holds one kind of thing: documents, departments, users, the questions people asked, and the answers given.

### 2. Cutting documents into cards (chunking)
A 10-page rulebook is too big to compare at once. We cut each document into "index cards" of about 150 words. Each card slightly overlaps the next, so a rule isn't cut in half.

### 3. Turning meaning into numbers (embeddings)
This is the clever part. A small AI program reads each card and gives it a **"meaning fingerprint"**: a list of 384 numbers. Cards that *mean* similar things get similar fingerprints, even if they use different words.

> Think of a map. "Graduation requirements" and "conditions for the award of a degree" are pinned right next to each other on the map. "Library opening hours" is pinned far away.

### 4. The extension that measures closeness (pgvector)
Normal databases can only answer "is this exactly equal?" **pgvector** is an add-on that teaches PostgreSQL to answer "**which cards are closest in meaning to this question?**" It measures the distance between fingerprints (the `<=>` symbol in the code).

### 5. Read first, then answer (RAG)
When you ask the assistant a question:
1. Your question gets its own fingerprint.
2. The database finds the 5 closest cards.
3. **If none of them are really close**, the assistant says *"I couldn't find that in the university documents"* instead of making something up.
4. Otherwise it hands those cards to a language model (a small ChatGPT-like program running on this laptop) with strict instructions: *"Answer using only these cards, and say which card each fact came from."*
5. You see the answer **plus the cards**, so you can check it yourself.

This is called **Retrieval-Augmented Generation**: *retrieve* the evidence, then *generate* the answer.

### 6. Asking the database in plain English (NL→SQL), safely
You type "Which department uploaded the most documents?" The AI writes the database command for you. Because AI can make mistakes, there are **three locks**:
- the AI is only told about four "read-only windows" (views) into the data;
- a checker refuses anything that isn't a plain "look-up" (no delete, no change);
- the database account it uses **physically cannot** change anything, and is stopped after 3 seconds.

Ask it to "delete all documents" and it refuses.

## What does the app look like?

| Page | What you can do |
|---|---|
| **Dashboard** | totals (documents, chunks, fingerprints, questions asked) and a chart of documents per department |
| **Documents** | upload a PDF or text file, filter by category or department, open a document and read its cards |
| **Search** | see meaning-based results and keyword results **side by side**, with scores |
| **AI Assistant** | ask questions, get answers with sources, see previous questions |
| **Ask the Data** | plain-English questions about the collection, with the SQL shown |

## Did it work? (the test)

We asked 15 test questions: 13 the documents can answer, and 2 they can't (like "who won the World Cup?"). For each we checked whether the right document was found, whether the answer contained the right facts, and how long it took. Results are in `evaluation/results.md`, and the honest discussion of weaknesses is in `evaluation/EVALUATION_REPORT.md`.

What happened:
- **11 of the 13** answerable questions got a fully correct answer with its source shown. Of the other two, one was right but left out an exception (the Head of Department can waive a prerequisite), and the other was right but didn't say where it came from.
- **Both** trick questions were correctly answered with "I couldn't find that", in under a fiftieth of a second, without even asking the AI.
- A typical answer takes about **1.5 seconds**.
- In the first test run, the AI got its "which card did this come from" labels mixed up with the rule numbers inside the documents (like "rule 3.2"). Renaming the cards S1, S2, … fixed it. Testing is how you find problems like this.

The main lessons:
- **Meaning-search beats word-search** when people phrase things differently. Word-search is still good for exact codes like "CPEN 211".
- **If the search finds the wrong card, the answer will be wrong**, however good the AI is. Good retrieval matters most.
- A small, free AI on a laptop is private and costs nothing, but it is slower and less clever than big online ones.

## Important
The university rules in `sample_documents/` were **written as realistic examples for this project**. They are not the official regulations, so don't use the answers as official advice.
