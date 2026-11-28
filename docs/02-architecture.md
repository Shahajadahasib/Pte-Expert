# 02: Architecture & Technology Comparison

## 1. Decision summary

| Layer | Decision | Status |
|-------|----------|--------|
| Client (student apps) | **Flutter**, one codebase for Android, iOS and Web (desktop later) | [RECOMMENDED]. The owner chose it, and it is justified below. |
| Admin dashboard | **Flutter Web**, a separate app in the same monorepo that shares `pte_core` | [RECOMMENDED] |
| Marketing / SEO site | Static site (any SSG). Flutter Web is weak for SEO. | [RECOMMENDED] |
| Shared domain logic | Pure-Dart package `pte_core`: task specs, objective scoring, form validation, exam state machine | [RECOMMENDED]. Built in Phase 1. |
| Backend API | **Python 3.12 + FastAPI** modular monolith | [RECOMMENDED] |
| DB | **PostgreSQL 16** | [RECOMMENDED] |
| Jobs | **Redis + Celery** (Dramatiq is an acceptable alternative) | [RECOMMENDED] |
| Object storage | **Cloudflare R2** or S3. Pre-signed URLs; blobs never stored in Postgres. | [UNDECIDED]: pick after a price check |
| Auth | Managed OIDC provider (e.g. Supabase Auth, Auth0, Cognito, or Firebase Auth), plus our own RBAC in Postgres | [UNDECIDED] |
| Speech | Hybrid: ASR, alignment, pronunciation and fluency as separate stages. Provider chosen by benchmark (doc 04). | [EXPERIMENTAL] |
| LLM | Rubric-constrained JSON scoring and feedback through a provider-agnostic adapter | [EXPERIMENTAL] |

## 2. Why Flutter instead of the proposed Next.js

The original brief proposed Next.js. The owner is a Flutter developer and asked for
Flutter. I checked whether that choice holds up rather than just accepting it.

| Concern | Next.js | Flutter | Verdict |
|---------|---------|---------|---------|
| Team skill | New stack for the owner | Owner's primary skill | **Flutter** |
| Mobile apps (most PTE students practise on phones) | PWA only; iOS mic/PWA limits | Native Android and iOS | **Flutter** |
| Audio recording | MediaRecorder (mature) | `record` package (native recorders; MediaRecorder on web) | Equal. Must be tested on Safari/iOS. |
| Exam lock-down | Browser: weak | Mobile: stronger (app pinning, background detection). Web: weak | **Flutter**, slightly |
| SEO / marketing pages | Excellent | Poor | Use a separate static site |
| Admin dashboard (tables, forms) | Excellent ecosystem | Adequate (`data_table_2`, forms) | Next.js is better, but a second stack is not worth it yet |
| Code sharing | TS only | Dart `pte_core` shared by student app and admin | **Flutter** |

**Risk accepted:** Flutter Web has a large first load (multi-MB). It is fine for the app
and admin, and wrong for landing pages.

**Key rule:** the client is never the scoring authority for Exam Mode. Answer keys are
not sent to the client in Exam Mode. Objective scoring runs server-side in exam mode
(Python port of `pte_core` rules, verified against the **same shared JSON test vectors**
`packages/pte_core/test/vectors/*.json`) and client-side in Teacher mode for instant
feedback.

## 3. Backend: Python vs alternatives

| Option | Pros | Cons | Verdict |
|--------|------|------|---------|
| **Python / FastAPI** | Best ecosystem for speech, alignment and stats (Montreal Forced Aligner, `phonemizer`, `librosa`, `parselmouth`/Praat, `scikit-learn`, `statsmodels`, LightGBM); async; OpenAPI out of the box | Dart code is not shared with the client | **Chosen** |
| Dart backend (Serverpod / Dart Frog) | Shares code with Flutter | Weak ML and speech ecosystem. We would still need Python for calibration and alignment. | Rejected: we would end up with two backends anyway |
| Node / NestJS | Good web ecosystem | Weak ML; adds a third language | Rejected |
| Firebase-only | Fast start | Hard to do relational item analytics, audit and versioned scoring; vendor lock-in | Rejected as the main store. Firebase Auth/FCM are acceptable. |

**Modular monolith, not microservices.** One FastAPI deployable with modules:
`auth`, `content` (question bank), `exam`, `practice`, `scoring_objective`,
`scoring_speech`, `scoring_writing`, `calibration`, `teacher`, `analytics`, `admin`,
`privacy`. One worker deployable runs Celery tasks. Split out a service only when there
is a real scaling or isolation need. The speech worker, which needs a GPU for self-hosted
Whisper or MFA, is the most likely first split.

## 4. System diagram

```
 Flutter app (Android/iOS/Web)        Flutter Web admin
   │  pte_core (shared Dart)              │
   │                                      │
   ├── HTTPS JSON (OpenAPI) ──────────────┤
   │                                      ▼
   │                         FastAPI modular monolith ──── PostgreSQL
   │                                │   │                    (items, attempts,
   │  presigned PUT/GET             │   └── Redis ─── Celery workers
   └──────────► R2/S3 ◄─────────────┘                  │  speech pipeline
                (audio, images)                        │  writing pipeline
                                                       │  calibration batch
                                                       ▼
                                   External: speech assessment API(s), LLM API(s)
```

## 5. Data flow for a speaking response (Exam Mode)

1. The client records 16 kHz mono audio, saves it locally (crash-safe), and asks for a
   pre-signed upload URL.
2. It uploads to object storage, then calls `POST /attempts/{id}/responses` with the
   storage key, client timestamps and a checksum.
3. The API stores an `item_response`, verifies the object exists and its checksum, and
   enqueues `score_speaking(response_id)`.
4. The worker runs the pipeline in doc 03 §3. Every stage output is stored as
   `score_artifact` rows (raw JSON + versions).
5. When every item in the attempt is scored, `calibrate_attempt` creates a versioned
   `score_estimate`.
6. The client polls `/attempts/{id}/report`, or receives a push notification.

## 6. Cross-cutting

- **Config/secrets:** only environment variables or a secret manager. Nothing is
  hardcoded. `.env.example` is committed; `.env` is git-ignored.
- **Observability:** structured logs with student IDs pseudonymised. No transcripts or
  audio URLs in logs. OpenTelemetry traces.
- **Idempotency:** every mutating endpoint accepts an `Idempotency-Key`. This is
  required for network-recovery resubmits.
- **Versioning:** every score row records `pipeline_version`, `rubric_version`,
  `model_version` and `calibration_version`. Rows are never updated, only appended.
- **Security** (details in doc 07 §5): OIDC JWT, RBAC (`student`, `teacher`,
  `content_editor`, `content_reviewer`, `admin`, `data_scientist`), per-user audio ACL
  via short-lived signed URLs, rate limits per user and route, encryption at rest
  (DB + bucket SSE) and in transit, consent ledger, retention jobs, and hard-delete
  workflow.

## 7. Monorepo layout

```
packages/pte_core/      Pure Dart: specs, scoring rules, form validation, exam engine (+ tests, shared vectors)
apps/pte_app/           Flutter student app (Exam Mode + Teacher Mode)
apps/pte_admin/         Flutter Web admin (Phase 3)
backend/                FastAPI + Celery (Phase 1b)
docs/                   This documentation
```
