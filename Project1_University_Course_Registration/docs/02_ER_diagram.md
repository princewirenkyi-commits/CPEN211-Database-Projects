# Project 1: Entity-Relationship Diagram (Task 2)

![ER Diagram](ER_diagram.svg)

> The picture above is `ER_diagram.svg` (open it in any browser to zoom or print). It is drawn by `tools/draw_erd.py`. The same model is given below in Mermaid notation, which GitHub also renders.

```mermaid
erDiagram
    DEPARTMENTS ||--o{ PROGRAMMES : "offers"
    DEPARTMENTS ||--o{ LECTURERS : "employs"
    DEPARTMENTS ||--o{ COURSES : "owns"
    DEPARTMENTS |o--o| LECTURERS : "is headed by (1:1)"
    PROGRAMMES ||--o{ STUDENTS : "enrols"
    STUDENTS ||--o{ REGISTRATIONS : "makes"
    COURSES ||--o{ REGISTRATIONS : "is taken in"
    SEMESTERS ||--o{ REGISTRATIONS : "during"
    REGISTRATIONS ||--o| RESULTS : "earns (1:1)"
    GRADE_SCALE ||..o{ RESULTS : "grades (by score range)"
    LECTURERS ||--o{ COURSE_ALLOCATIONS : "is assigned"
    COURSES ||--o{ COURSE_ALLOCATIONS : "is taught via"
    SEMESTERS ||--o{ COURSE_ALLOCATIONS : "in"

    DEPARTMENTS {
        int department_id PK
        varchar department_code UK
        varchar department_name UK
        varchar faculty
        varchar office_location
        varchar phone
        varchar email UK
        int head_lecturer_id FK "UNIQUE"
    }
    PROGRAMMES {
        int programme_id PK
        varchar programme_code UK
        varchar programme_name UK
        varchar degree_type
        smallint duration_years
        int department_id FK
    }
    LECTURERS {
        int lecturer_id PK
        varchar staff_number UK
        varchar title
        varchar first_name
        varchar last_name
        varchar email UK
        varchar phone
        varchar academic_rank
        date hire_date
        int department_id FK
    }
    STUDENTS {
        int student_id PK
        varchar first_name
        varchar last_name
        varchar other_names
        char gender
        date date_of_birth
        varchar email UK
        varchar phone
        int programme_id FK
        smallint current_level
        smallint admission_year
        varchar status
    }
    COURSES {
        int course_id PK
        varchar course_code UK
        varchar course_title
        smallint credit_hours
        smallint course_level
        varchar course_type
        int department_id FK
    }
    SEMESTERS {
        int semester_id PK
        varchar academic_year
        smallint semester_number
        date start_date
        date end_date
        date registration_deadline
    }
    COURSE_ALLOCATIONS {
        int allocation_id PK
        int course_id FK
        int lecturer_id FK
        int semester_id FK
        varchar role
    }
    REGISTRATIONS {
        int registration_id PK
        int student_id FK
        int course_id FK
        int semester_id FK
        date registration_date
        varchar status
    }
    RESULTS {
        int result_id PK
        int registration_id FK "UNIQUE"
        numeric class_score
        numeric exam_score
        numeric total_score "generated"
        date date_recorded
    }
    GRADE_SCALE {
        varchar grade PK
        numeric min_score UK
        numeric max_score UK
        numeric grade_point
        varchar remark
    }
```

## Relationship summary and cardinalities

| Relationship | Type | Cardinality | Implemented by |
|---|---|---|---|
| Department → Programme | One-to-many | 1 department : 0..* programmes | `programmes.department_id` FK |
| Department → Lecturer | One-to-many | 1 : 0..* | `lecturers.department_id` FK |
| Department → Course | One-to-many | 1 : 0..* | `courses.department_id` FK |
| Department ↔ Head lecturer | **One-to-one** | 0..1 : 0..1 | `departments.head_lecturer_id` FK + `UNIQUE` |
| Programme → Student | One-to-many | 1 : 0..* | `students.programme_id` FK |
| Registration → Result | **One-to-one** | 1 : 0..1 | `results.registration_id` FK + `UNIQUE` |
| Student ↔ Course | **Many-to-many** | * : * | resolved by `REGISTRATIONS` |
| Lecturer ↔ Course | **Many-to-many** | * : * | resolved by `COURSE_ALLOCATIONS` |

## How the many-to-many relationships were resolved

A relational table cannot store "a list of courses" inside one student row without breaking 1NF. Each many-to-many relationship was therefore replaced with an **associative (junction) entity** that has a foreign key to each side:

1. **Student M:N Course → `REGISTRATIONS`.**
   One student registers for many courses, and one course has many students. Each row of `REGISTRATIONS` is *one student taking one course in one semester*. That gives two one-to-many relationships: `STUDENTS 1 → * REGISTRATIONS` and `COURSES 1 → * REGISTRATIONS`. The semester is added as a third foreign key because a student may retake a course in a different semester. `UNIQUE (student_id, course_id, semester_id)` together with the trigger stops duplicate registrations. The junction table also has attributes of its own (`registration_date`, `status`), and `RESULTS` hangs off it.

2. **Lecturer M:N Course → `COURSE_ALLOCATIONS`.**
   One lecturer teaches many courses, and one course can be taught by several lecturers (different semesters, or co-teaching). Each row is *one lecturer assigned to one course in one semester*, with a `role` of Lead or Co-Lecturer.
