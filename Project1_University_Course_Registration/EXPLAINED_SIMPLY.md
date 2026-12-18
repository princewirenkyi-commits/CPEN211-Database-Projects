# Project 1 in Plain English
### (No computer-science background needed)

## The story
Imagine the University of Ghana keeps its records in lots of separate Excel sheets. Each department has its own copy. Kofi's name is spelled one way in one sheet and another way in the next. Nobody is sure which courses he signed up for. Printing his results means digging through five files.

Our job was to replace those messy sheets with **one tidy, central filing system** called a **database**. The database is named `university_db`, and it runs on free software called **PostgreSQL**.

## What is a database, really?
Picture a **set of very strict notebooks**:

- One notebook lists **students**.
- One lists **lecturers**.
- One lists **courses**.
- One lists **departments**.
- … and so on.

Each notebook is a **table**. Each line in it is a **record**, for example one student. Each column holds one piece of information, for example a phone number.

The notebooks are "strict" because they refuse bad information. For example:
- You **cannot** give an exam mark of 75 when the exam is out of 60.
- You **cannot** create two students with the same email.
- You **cannot** register a student for a course that does not exist.

## The 10 notebooks (tables) we made

| Notebook | What it holds | Everyday comparison |
|---|---|---|
| **departments** | Computer Engineering, Mathematics, … | The signboards on each department's building |
| **programmes** | BSc Computer Engineering, … | The degree you are studying for |
| **lecturers** | Each lecturer's name, rank and email | The staff directory |
| **students** | Each student's ID, name, email and programme | The admissions register |
| **courses** | CPEN 211 Database System Design, 3 credits, … | The course catalogue |
| **semesters** | 2025/2026 Semester 1, … | The academic calendar |
| **course_allocations** | Which lecturer teaches which course this semester | The teaching timetable |
| **registrations** | Which student signed up for which course in which semester | The course registration form |
| **results** | Class mark (out of 40) and exam mark (out of 60) | The mark sheet |
| **grade_scale** | 80+ = A, 75–79 = B+, … | The grading table in the student handbook |

## How the notebooks connect (the "ER diagram")
Instead of writing "Computer Engineering, Block A, Room 3.1" next to every student, each student's line only says **which programme** they are in. The programme's line says **which department** it belongs to. It works like a cross-reference: *"see page 3 of the departments notebook."*

That cross-reference is called a **foreign key**. The picture in `docs/ER_diagram.svg` is a map of all these cross-references.

Two kinds of links matter most:
- **One-to-many.** One department has *many* lecturers, but each lecturer is in *one* department.
- **Many-to-many.** One student takes *many* courses, and one course has *many* students. A notebook can't hold that link directly. So we made a **middle notebook**, `registrations`, where each line says "Student X takes Course Y in Semester Z". This is called *resolving* a many-to-many relationship.
- **One-to-one.** Each department has *one* head, and a lecturer can head *only one* department.

## The questions the database answers (Task 4)
We wrote 10 "questions" in the database's language, **SQL**. For example:

| Plain question | What the database gives back |
|---|---|
| Who are the students in Computer Engineering? | A list of 10 names |
| How many students are in each course? | Calculus II has 30, CPEN 211 has 6, … |
| Which students have not registered for anything? | 2 students (one of them has deferred) |
| What is the average mark in each course? | e.g. CPEN 211 averages 65.6 |
| Who got the top mark in each course? | One name per course |
| Print Naa Appiah's transcript | Every course, her marks, letter grades and GPA (2.86) |

The real answers the database produced are saved in `evidence/03_queries_output.txt`.

## Three "smart" features (Task 5)
1. **A function**, like a saved shortcut. Type `get_student_courses(22419129)` and you get that student's course list.
2. **A view**, like a saved report. One ready-made table that combines student details, courses and grades, so nobody has to rebuild it each time.
3. **A trigger**, like a security guard at the door. If someone tries to register a student for **the same course twice in the same semester**, the guard stops it and shows the message *"Registration refused: student … is already registered for course …"*. You can see this happening in `evidence/05_test_demo_output.txt`.

## "Normalization" in one sentence (Task 6)
**Store each fact once, in the right place.** For example, a lecturer's email is written in exactly one spot. When it changes, you fix it once and every report is correct straight away. The steps are:
- **1NF:** one value per box, so no "CPEN 201, CPEN 203, MATH 223" crammed into one cell.
- **2NF:** a student's name goes in the students notebook, not repeated on every registration line.
- **3NF:** a student's line does not repeat the department's office. It points to the programme, which points to the department. Grades are looked up from the grading table instead of being typed by hand.

## Is the data real?
**No.** All 32 students and 12 lecturers are made up. The brief asked for at least 30 students, 10 lecturers, 15 courses, 5 departments, 3 semesters, 60 registrations and 40 results. We have more than each minimum.

## How do I see it working?
If PostgreSQL is installed, open a terminal in this folder and run `./run_all.sh`. Then read the files in the `evidence/` folder. For a full step-by-step guide, see `README.md`.
