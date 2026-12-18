# The three database projects explained simply

A **database** is an extremely well-organised filing cabinet that a computer can search in milliseconds and that refuses to accept nonsense (like a student registering for the same course twice). All three projects use **PostgreSQL**, a free, professional database.

---

## Project 1: university course registration
**The question:** how should a university store students, lecturers, courses, registrations and results?

- We drew a **map of the information** (ER diagram): a student *belongs to* a programme, *registers for* courses, *receives* results.
- We built the **tables** (drawers) with **rules** built in: a score must be 0–100, a student ID must be 8 digits, a course code must be unique.
- We filled it with **sample data** (32 students, 16 courses, 3 semesters, 153 registrations).
- We wrote **10 questions** in the database language, SQL ("which students failed?", "who is the top student?", "what is each student's CGPA?").
- We added a **guard** (trigger) that blocks duplicate registrations, and explained **normalisation**: storing each fact once so it can never contradict itself.

➡ [Project 1 in plain language](Project1_University_Course_Registration/EXPLAINED_SIMPLY.md)

## Project 2: hospital management system
**The question:** can a database handle a busy hospital safely and fast?

- **Big data:** 20,000 patients and 200,000 appointments, so speed actually matters.
- **Indexes** (like a book's index) made searches up to **3,000× faster** (23 ms → 0.007 ms).
- **Transactions:** paying a GH₵500 bill is all-or-nothing. If anything fails halfway, nothing changes. We showed two cashiers updating the same bill at the same moment, how money can "disappear" without locking, and how locking fixes it.
- **Security:** an administrator, doctors and receptionists each see only what they should. A doctor sees only their own patients' consultations.
- **Backup and restore**, tested by restoring into a copy and comparing every count.
- A **web app that also works on phones**, used for booking, consultations and payments.

➡ [Project 2 in plain language](Project2_Hospital_Management/EXPLAINED_SIMPLY.md)

## Project 3: AI knowledge assistant
**The question:** can the database understand *meaning*, not just exact words, and power a trustworthy AI assistant?

- Documents are cut into small cards, and each card gets a **"meaning fingerprint"** (384 numbers).
- **pgvector** lets PostgreSQL find the cards *closest in meaning* to a question.
- An AI running on the laptop answers questions **only from those cards and shows its sources**. If nothing relevant exists, it says so instead of guessing.
- You can ask questions about the data in plain English. The AI writes the query, but it is **locked to read-only** and cannot change or delete anything.
- We tested it with 15 questions and wrote down honestly where it fails.

➡ [Project 3 in plain language](Project3_AI_Knowledge_Management/EXPLAINED_SIMPLY.md)
