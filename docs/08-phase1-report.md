# 08: Phase 0/1 Progress Report (2026-11-28, updated overnight)

## What was built

| Unit | Status | Evidence |
|------|--------|----------|
| Verified requirements: July 2025 Score Guide plus Pearson format and update pages, read from the primary sources | **Done** | docs/01; `task_specs.dart` with provenance on every fact |
| Design docs 01–07 | **Done (draft for your review)** | docs/ |
| `packages/pte_core`: task catalogue (22 scored types + Personal Introduction) | **Done** | `spec_test.dart` |
| `pte_core`: published objective scoring rules (MCSA, MCMA ±1 with min 0, FIB, typed FIB, Re-order adjacent pairs, HIW ±1 with min 0, WFD, ASQ) | **Done** | `objective_vectors_test.dart` (shared JSON vectors) and `objective_rules_test.dart` (exhaustive MCMA check) |
| `pte_core`: Form rules SWT / WE / SST and spelling bands | **Done** | `form_rules_test.dart`, including every published boundary (119/120/199/200/300/301/380/381; 39/40/49/50/70/71/100/101; 4/5/75/76) |
| `pte_core`: RA/RS content alignment (replacement / omission / insertion; RS 0–3 bands) | **Done, partly experimental** | `speech_content_test.dart` |
| `pte_core`: speaking timeline (prep, record, 3 s silence rules) | **Done** (logic only; no recorder yet) | `exam_engine_test.dart` |
| `pte_core`: resumable exam session (strict order, per-section clocks that start when reached, auto-skip, auto-submit, JSON persistence) | **Done** | `exam_engine_test.dart` |
| Flutter app: home with two separate modes, independent language settings | **Done** | `home_test.dart` |
| Teacher Mode: practice, check, explanations, distractor reasons, Form feedback (what / why / fix / next time), model answer, unlimited retry | **Done** for 5 reading types + SWT/WE Form | `teacher_mode_test.dart` |
| Exam Mode: mini mock (SWT + Reading), timers, no feedback, confirm-to-advance, no back, auto-advance on expiry, crash resume with draft, report with **no 10–90 conversion** | **Done** | `exam_mode_test.dart` |
| Answer keys stripped from exam payload | **Done** (client side; the server will enforce it) | `content_test.dart` |
| Web build + real-browser smoke check (Chromium, phone viewport) | **Done** | `flutter build web` OK; screenshots checked, no console errors |
| CI workflow (Dart, Flutter, backend with a Postgres service) | **Added, not yet run on GitHub** | `.github/workflows/ci.yml` |
| **Backend** (FastAPI + PostgreSQL 16): schema migration 0001, JWT auth (OIDC or dev-only HS256), DB-held roles and RBAC | **Done** | `backend/tests` (95 passing, against real PostgreSQL) |
| Python port of the scoring rules, verified against the **same JSON vectors** as Dart (objective + new `form_rules.json`) | **Done** | `test_scoring_vectors.py`; mutation check: removing the zero floor makes 4 tests fail |
| Content workflow: validated authoring (answer key must match options, re-order permutation, licence required), exact-duplicate detection, immutable versions, review with separation of duties (authors can't approve their own items), publish/retire, no app release needed | **Done** | `test_content_api.py` |
| Exam API: official-order test forms, server-authoritative section timing, strict order, idempotent retries, per-user isolation (404), report with no 10–90 conversion, append-only scores (DB trigger) | **Done** | `test_exam_api.py` |
| Consent ledger (append-only, latest wins) and profile locales | **Done** | `test_me_and_engine.py` |
| App ↔ API: `ApiContentRepository` (practice items from the server; unknown future task types skipped safely), CORS with explicit origins | **Done** | `api_content_repository_test.dart`; **real browser E2E**: Flutter web → API → Postgres loaded the 7 seeded items |

| **Exam Mode ↔ server:** `ExamGateway` interface. `LocalExamGateway` runs offline; `ApiExamGateway` makes the server the authority (local countdown between calls, refresh at zero, deterministic idempotency keys, offline banner, draft kept on device). New endpoints `GET /v1/exam-attempts/forms` and `/active` | **Done** | `api_exam_gateway_test.dart` (6), backend `test_forms_listing_and_active_attempt`; **real browser E2E**: start on server → answer SWT → reload page (crash) → Resume returned to Q2 with the Reading clock from the server → answer stored in Postgres with key `attempt-seq` → report: SWT Form 1/1 flagged incomplete, `estimate: null` |

**Test totals:** `pte_core` 140, `pte_app` 25, backend 96, all passing. Analyzers and ruff are clean.

## Bugs found and fixed during testing

1. **The exam body was invisible.** The exam bottom bar used an unconstrained `Align`,
   which expanded to the full screen height. A widget test caught it: the question was
   in the tree but reported as offstage. I fixed it and added a phone-sized regression
   test.
2. **Section clocks started too early.** The first `ExamSession` design fixed all
   deadlines at exam start. That is wrong for PTE, where each part's clock starts when
   you reach it. It now starts per section, and offline gaps still consume time.
3. **Name clash:** `Alignment` was renamed `WordAlignment`.

## Not done yet (honest list)

- Backend gaps: rate limiting, account deletion workflow, audio upload (pre-signed URLs),
  admin list/search endpoints, real identity provider configuration.
- **Phase 1 status:** the acceptance criteria in docs/07 are met *except* "app builds
  for Android" (no Android SDK here) and the CI run on GitHub (it has not executed yet).
- No audio: recording, VAD, playback-once and all speaking/listening task UIs (Phase 2).
- Android/iOS builds are not verified. This container has no Android SDK or Xcode.
  Web only.
- The UI is English only. Language settings are stored but not yet applied (needs ARB
  files and translations).
- The question bank is a 7-item sample, loaded from a bundled asset. Production loads
  from the API, so content updates need no release.
- Writing content, grammar and vocabulary scoring, speech scoring, calibration,
  admin, notebooks: later phases, as planned.
- Re-order uses a single reorderable list, not Pearson's two-panel interaction.
  Word-bank FIB uses dropdowns instead of drag and drop. Both are marked [UNDECIDED].

## Decisions I need from you

1. Approve Flutter + FastAPI/Postgres as the stack (docs/02).
2. Auth provider (Supabase / Firebase Auth / Auth0 / Cognito) and storage (R2 vs S3).
3. Exam timer policy during network loss (default: keeps running).
4. Launch markets and L1 groups, which drive the benchmark speaker recruitment.
5. Budget for the Phase 0 speech benchmark and the human raters.
