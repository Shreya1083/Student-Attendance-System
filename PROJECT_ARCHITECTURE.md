# CampusTrack – Project Architecture & Technical Design
**Project:** CampusTrack – Student Attendance and Notification Portal  
**Document:** System Architecture, Data Models, Sequence Workflows & Security Design  
**Phase:** 9 of SPM / ABL Engineering Lifecycle

---

## 1. High-Level System Architecture

CampusTrack is engineered around a modern, decoupled **3-Tier Architecture** adhering to Twelve-Factor application principles:

```
+───────────────────────────────────────────────────────────────────────────────────+
|                                Presentation Tier                                  |
|   React.js 18 + Vite + Tailwind CSS + Lucide React (Responsive Web Application)   |
|   Single Page Application (SPA) with Client-Side Routing (React Router DOM v6)    |
+─────────────────────────────────────────┬─────────────────────────────────────────+
                                          │ HTTP / REST / JSON (Axios + JWT Bearer)
                                          ▼
+───────────────────────────────────────────────────────────────────────────────────+
|                                Application Tier                                   |
|   Node.js 20 + Express.js RESTful API Framework (ES Modules)                      |
|   • Modular Architecture: Routes -> Controllers -> Services -> Models             |
|   • Middlewares: JWT Authentication, RBAC Guards, Zod Validation, Rate Limiter    |
|   • Security: Helmet HTTP Headers, Express Mongo Sanitize, Bcrypt Password Hasher  |
+─────────────────────────────────────────┬─────────────────────────────────────────+
                                          │ Mongoose ODM (Object Data Modeling)
                                          ▼
+───────────────────────────────────────────────────────────────────────────────────+
|                                  Data Tier                                        |
|   MongoDB 7.0 / 9.0 Community Server (NoSQL Document Store)                       |
|   • Compound Unique Indexes for Guaranteed Data Integrity & Duplicate Prevention   |
|   • Persistent Volume Storage & Automated Master Data Seeding Engine              |
+───────────────────────────────────────────────────────────────────────────────────+
```

---

## 2. Component Interaction & Sequence Workflows

### Workflow 1: Student Attendance Marking with Duplicate Prevention

```
Faculty Client                Express API (attendance)            MongoDB Engine
      │                                   │                              │
      │ 1. POST /api/v1/attendance/       │                              │
      │    sessions {date, slot, records} │                              │
      ├──────────────────────────────────►│                              │
      │                                   │ 2. Verify Assignment Guard   │
      │                                   │    (facultyId === loggedIn)  │
      │                                   │                              │
      │                                   │ 3. Check Slot Uniqueness     │
      │                                   │    findOne({subject, date,   │
      │                                   │            slot, section})   │
      │                                   ├─────────────────────────────►│
      │                                   │◄─────────────────────────────┤
      │                                   │    (No existing session)     │
      │                                   │                              │
      │                                   │ 4. Insert AttendanceSession  │
      │                                   │    & Bulk Insert Records     │
      │                                   ├─────────────────────────────►│
      │                                   │◄─────────────────────────────┤
      │                                   │                              │
      │                                   │ 5. Trigger Low-Attendance    │
      │                                   │    Check for Absent Students │
      │                                   │    (Calculates (P+L)/Total)  │
      │                                   │                              │
      │ 6. HTTP 201 Created               │                              │
      │    (Returns session + counts)     │                              │
      │◄──────────────────────────────────┤                              │
```

### Workflow 2: Low-Attendance Notification & Deduplication Engine

```
Attendance Marked (Absent) ──► Calculate Student Percentage: (P + L) / Total * 100
                                                    │
                                                    ▼
                                    Is Percentage < Threshold (75%)?
                                        │                       │
                                      [YES]                    [NO]
                                        │                       │
                                        ▼                       ▼
                        Does an unread notification exist?  No action needed
                                │               │
                              [YES]            [NO]
                                │               │
                                ▼               ▼
                      Deduplicate (Skip)   Create & Deliver in-app alert
                      (Prevents spamming)  (Notification status: unread)
```

---

## 3. Database Schema Design & Relationships

The database utilizes 11 collections engineered with strict compound indexes:

```
                      +-------------------+
                      |       User        |
                      | _id, email, role  |
                      +---------+---------+
                                │ 1:1
                ┌───────────────┴───────────────┐
                ▼                               ▼
      +-------------------+           +-------------------+
      |      Student      |           |      Faculty      |
      | userId, rollNumber|           | userId, facultyCode|
      | dept, sem, section|           | department        |
      +---------+---------+           +---------+---------+
                │                               │
                │ M:N                           │ 1:M
                │ Cohort                        ▼
                │ Enrolled            +-------------------+
                │                     | FacultyAssignment |
                │                     | facultyId, subject|
                │                     | dept, sem, section|
                │                     +---------+---------+
                │                               │
                ▼                               ▼
      +-------------------+           +-------------------+
      | AttendanceRecord  |           | AttendanceSession |
      | sessionId         |◄──────────┤ subjectId, date   |
      | studentId, status |    1:M    | sessionSlot, topic|
      | auditHistory[]    |           | counts (P, A, L)  |
      +-------------------+           +-------------------+
```

### Key Schema Constraints

1. **Session Slot Uniqueness:**
   `{ subjectId: 1, date: 1, sessionSlot: 1, academicYear: 1, semester: 1, section: 1 }` (Unique)
   *Prevents accidental duplicate session entries for the same lecture hour.*
2. **Student Session Record Uniqueness:**
   `{ sessionId: 1, studentId: 1 }` (Unique)
   *Guarantees a student can only have exactly one attendance status per session.*
3. **Faculty Assignment Uniqueness:**
   `{ facultyId: 1, subjectId: 1, academicYear: 1, semester: 1, section: 1 }` (Unique)
   *Prevents redundant course allocations.*
4. **Student Identification Uniqueness:**
   `{ rollNumber: 1 }` (Unique) and `{ email: 1 }` (Unique in `User`).

---

## 4. Security Architecture

1. **Stateless Authentication (JWT):**
   * High-entropy HMAC-SHA256 tokens (`JWT_SECRET`) with configurable expiration (default: 8 hours).
   * Invalidation supported on logout and token expiration.
2. **Password Cryptography (bcryptjs):**
   * Passwords hashed using bcrypt with 10 salt rounds before storage. Plain-text passwords never stored or logged.
3. **Role-Based Access Control (RBAC):**
   * Endpoint protection middleware (`verifyToken`, `authorize('ADMIN', 'FACULTY')`).
   * Route-level authorization guards on all protected administrative and faculty paths.
4. **Horizontal Privilege Escalation (IDOR) Mitigation:**
   * Students querying dashboard or notification endpoints are bound strictly to `req.user.id`. Foreign student ID parameters in request bodies or query strings are ignored.
   * Faculty marking or updating attendance are validated against `faculty_assignments`. Unassigned faculty attempting to mark sessions are blocked with `HTTP 403 Forbidden`.
5. **NoSQL Query Injection Neutralization:**
   * `express-mongo-sanitize` strips reserved operators (`$gt`, `$ne`, etc.) from incoming query and body payloads.
6. **Input Validation:**
   * Request bodies strictly validated against Zod schemas (`createSessionSchema`, `registerSchema`, `loginSchema`).
7. **HTTP Security Headers & Rate Limiting:**
   * `helmet` injects standard protective HTTP headers (XSS Filter, HSTS, Sniff protection).
   * `express-rate-limit` prevents brute-force login attacks.

---

## 5. Container & Cloud-Native Architecture

* **Multi-Stage Builds:** Client Dockerfile builds static bundles in a Node build stage, copying only production HTML/JS/CSS assets to Nginx Alpine for a minimal attack surface.
* **Non-Root Execution:** Backend Dockerfile configures an unprivileged system user (`node`), enforcing least-privilege security compliance.
* **Kubernetes Orchestration:**
  * Self-healing pod replicas with rolling update capabilities (`kubectl rollout restart`).
  * Automated health probing via HTTP GET `/api/v1/health` and MongoDB `db.adminCommand('ping')`.
  * Persistent volume claims ensuring stateful database durability.
