# TalentAI — AI Technical Screening & Live Interview Platform

TalentAI is a full-stack technical interviewing, resume screening, and proctoring web application designed with a calm **"Midnight Mist & Aurora Sage"** UI (`Fraunces` + `Plus Jakarta Sans` + `JetBrains Mono`). It supports direct launch in Google Chrome via `index.html` (`file://`), HTTP serving via `server/webServer.js` (`:8080`), and a React + TypeScript codebase under `src/`.

---

## 1. Key Features & User Flow

### Authentication & Google Connection
- **Email / Password Sign-In & Candidate Registration** (`POST /api/auth/login`, `POST /api/auth/register`). Public registration is locked to the `Candidate` role.
- **Continue with Google** (`POST /api/auth/google`, `GET /api/auth/google/config`):
  - Supports **Google Identity Services (GIS)** ID token verification against Google's `tokeninfo` endpoint when `GOOGLE_CLIENT_ID` is configured.
  - Provides a local **Google Account Connect** flow for `Candidate` accounts when no OAuth Client ID is configured, while blocking unverified local Google logins onto privileged accounts (`403`).

### Candidate Screening Workflow
1. **`1. Share Resume` (Resume Intake & Readiness)**:
   - Drag-and-drop or browse `PDF`, `DOCX`, or `TXT` resumes.
   - Displays a 3-step expectation overview and live **Camera & Presence Check** status.
   - Uploading a resume is **required** to unlock `2. Guided Interview` and `3. Summary`.
2. **`2. Guided Interview` (10-Question Technical Assessment)**:
   - Tailors **10 diverse engineering questions** from the trained corpus to the candidate's resume.
   - Requires **`>= 8 / 10` right answers** (`verdict === 'PASSED'` or `score >= 7`) to pass.
   - **Live Presence Mirror & 60% Anti-Cheating Rule**: Monitors camera presence in real time. Entering requires `faceConfidence >= 60%`, and dropping below **60%** (or disabling/blocking the camera) during an active round automatically closes the interview (`TERMINATED (CHEATING DETECTED - CAMERA < 60%)`) and logs the violation.
3. **`3. Summary` (Assessment Report)**:
   - Shows overall score, right-answer count (`X/10`, pass threshold `8/10`), pass/reject/cheating status, question-by-question evaluation feedback, and print/PDF export.
4. **`Mock Interview` (Independent Practice Space — after Summary)**:
   - Completely isolated from graded interview rounds and the applicant database.
   - Includes **Engineering Study Notes** (`MOCK_ENGINEERING_NOTES`) across System Design, Algorithms, Databases, Frontend, Backend & APIs, and Security & Cloud, plus **6 separate practice questions** (`MOCK_PRACTICE_QUESTIONS`) with self-check hints and revealable reference answers.

---

## 2. Machine Learning Models

### A. Engineering Question Selection & Answer Evaluator (`server/ml/`)
- **Corpus**: `50,016` engineering questions (`16` curated questions in `server/data/engineering_questions.json` + `50,000` generated scenario questions in `server/data/engineering_questions_50k.jsonl`) with `150,048` labeled answer samples (`strong`, `partial`, `weak`).
- **Model (`server/data/trained_model.json`, v`2.0.0-50k`)**:
  - Unigram + bigram TF-IDF vocabulary (`3,736` tokens) with cosine similarity matching and concept-alias coverage (`conceptAliases`).
  - Scoring weights trained via gradient descent (`conceptWeight: 6.423`, `similarityWeight: 5.118`, `bias: -0.0404`).
  - **Validation Metrics**: MAE `0.724 / 10`, Verdict Accuracy `86.7%`.
  - Ships a 200-question representative index in `trained_model.json` for fast browser inference, while `server/ml/evaluator.js` handles server-side selection and scoring.

### B. Smooth Face Recognition & Presence Model (`server/ml/trainFaceModel.js`)
- **Model (`server/data/trained_face_model.json`, v`1.0.0-face`)**:
  - Logistic regression classifier trained on `4,800` training / `1,200` validation samples (`100%` validation accuracy, precision, and recall).
  - **8 Facial Features** extracted per `64x64` webcam frame: `centerSkinRatio`, `borderSkinContrast`, `bilateralSymmetry`, `eyeHaarContrast`, `noseMouthStructure`, `edgeDensity`, `lightingQuality`, and `livenessMotion`.
  - **Smoothing & Identity Continuity**: Exponential Moving Average (`emaAlpha: 0.35`) with hysteresis (`verifyThreshold: 0.62`, `dropThreshold: 0.35`) plus a `64`-dimensional L2-normalized central face embedding to track **Identity Continuity %**.
  - Throttles `/api/camera/capture` proctoring snapshots to once every `5` seconds.

---

## 3. Security, RBAC & Backend Architecture (`server/server.js`)

Backend internals, applicant databases, logs, and model metrics are **hidden from regular candidates and public screens** and enforced via Role-Based Access Control (RBAC):

- **Privileged Roles**: `Developer`, `Interviewer`, `Recruiter`, `HR Manager`, `Admin`.
- **Cryptographic Auth**:
  - Passwords hashed with salted `crypto.scryptSync` and verified with `crypto.timingSafeEqual`.
  - Session tokens signed with **HMAC-SHA256** (`24h` expiration) and verified on mount via `GET /api/auth/me`.
- **Hardening**: Per-IP sliding-window rate limiting (`180 req/min` global, `25 req/min` auth), security headers (`X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`), `2 MB` payload limit, and atomic temp-file writes to `server/database.json`.
- **Restricted UI Tabs (`canViewBackend`)**:
  - **`Applicant DB`**: Search, filter (`All`, `HIRE`, `REJECT`), view transcripts, export JSON/CSV, or delete records.
  - **`Backend Console`**: Live server uptime, registered user directory, auth audit logs, proctoring capture counts, and NLP/Face model metrics.

---

## 4. API Endpoints (`http://localhost:5000`)

| Endpoint | Access | Purpose |
| :--- | :--- | :--- |
| `GET /api/health` | Public | Minimal server liveness check (`{ status: 'ok' }`) |
| `POST /api/auth/register` | Public | Register a new `Candidate` account |
| `POST /api/auth/login` | Public | Authenticate with email and password |
| `GET /api/auth/google/config` | Public | Check if `GOOGLE_CLIENT_ID` OAuth is enabled |
| `POST /api/auth/google` | Public | Google ID token verification or local Candidate Google connect |
| `GET /api/auth/me` | Authenticated | Verify current Bearer token and return user profile |
| `POST /api/auth/logout` | Public | Log sign-out event |
| `POST /api/questions/select` | Public | Select adaptive engineering questions from trained NLP model |
| `POST /api/evaluate` | Public | Evaluate an engineering answer with trained NLP model |
| `POST /api/camera/capture` | Public | Store proctoring camera snapshot |
| `GET /api/model/nlp-bundle` | Public | Serve NLP inference model for `file://` (`index.html`) |
| `GET /api/model/face-bundle` | Public | Serve Face model weights for `file://` (`index.html`) |
| `POST /api/applicants` | Authenticated | Save candidate profile & interview transcript |
| `GET /api/applicants` | Developer / Interviewer | Retrieve all applicant records |
| `DELETE /api/applicants/:id` | Developer / Interviewer | Delete an applicant record |
| `GET /api/backend/overview` | Developer / Interviewer | Server uptime, DB counts, logs, users, and ML metrics |
| `GET /api/model/info` | Developer / Interviewer | Detailed NLP and Face model metadata |
| `GET /api/auth/users` | Developer / Interviewer | List registered users (passwords stripped) |
| `GET /api/auth/logs` | Developer / Interviewer | Retrieve authentication audit logs |
| `GET /api/camera/captures` | Developer / Interviewer | Retrieve stored webcam proctoring captures |

---

## 5. Project Structure

```text
c:\AI interview checker\
├── index.html                          # Primary standalone app (supports file:// & HTTP)
├── app.html                            # Synced standalone app source
├── package.json                        # Vite + TypeScript React configuration
├── server/
│   ├── server.js                       # Secure HTTP API server (:5000) with RBAC & HMAC auth
│   ├── webServer.js                    # Static web server (:8080) + /api/* proxy to :5000
│   ├── database.json                   # Persistent JSON database (users, logs, applicants, captures)
│   ├── data/
│   │   ├── engineering_questions.json  # 16 curated engineering questions + samples
│   │   ├── engineering_questions_50k.jsonl # 50,000 generated engineering questions
│   │   ├── trained_model.json          # Trained TF-IDF & rubric regression model (2.0.0-50k)
│   │   └── trained_face_model.json     # Trained 8-feature logistic face model (1.0.0-face)
│   └── ml/
│       ├── evaluator.js                # Shared tokenizer, TF-IDF cosine & rubric scorer
│       ├── generate50k.js              # 50,000-question corpus generator
│       ├── trainModel.js               # Base corpus trainer
│       ├── trainModel50k.js            # 50,016-question / 150,048-sample trainer
│       └── trainFaceModel.js           # 6,000-sample face recognition classifier trainer
└── src/                                # Modular Vite + React + TypeScript frontend
    ├── App.tsx
    ├── index.css
    ├── types/
    ├── services/
    │   ├── aiEngine.ts                 # Uses trained_model.json (10 Qs, 8/10 pass rule)
    │   ├── authService.ts              # Login, register, and loginWithGoogle
    │   └── facePresence.ts             # Uses trained_face_model.json + cosine identity match
    └── components/
```

---

## 6. Running the Project

### Option A: Direct `index.html` + Backend API
1. Start the secure backend server:
   ```bash
   node server/server.js
   ```
2. Open `index.html` directly in Google Chrome (`file:///c:/AI%20interview%20checker/index.html`). All `/api/*` and model bundle requests automatically target `http://localhost:5000`.

### Option B: Web Server + API Proxy (`http://localhost:8080`)
1. Start both servers:
   ```bash
   node server/server.js
   node server/webServer.js
   ```
2. Open `http://localhost:8080/index.html` (or `http://localhost:8080/`) in Google Chrome.

### Retraining Models (Optional)
```bash
node server/ml/generate50k.js
node server/ml/trainModel50k.js
node server/ml/trainFaceModel.js
```

### Seed Accounts (from `server/server.js`)
| Role | Email | Password |
| :--- | :--- | :--- |
| **Developer** | `dev@talentai.com` | `dev12345` |
| **Interviewer** | `interviewer@talentai.com` | `password123` |
| **Recruiter** | `recruiter@talentai.com` | `password123` |
| **Candidate** | `sarah.j@techcorp.io` | `password123` |
| **Admin** | `www.srinjoy2005@gmail.com` | `SRINJOY42@` |
