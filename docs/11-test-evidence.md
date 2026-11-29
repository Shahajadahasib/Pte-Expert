# 11: Testing and Verification Evidence (Audit §9)

Raw, unedited outputs are in [`docs/test-evidence/`](test-evidence/):

| File | Contents |
|------|----------|
| `environment.txt` | OS, Flutter/Dart, Python, FastAPI/SQLAlchemy/Pydantic and PostgreSQL versions; commit; capture time |
| `pte_core.txt` | `dart analyze` + `dart test -r expanded` |
| `pte_app.txt` | `flutter analyze` + `flutter test -r expanded` |
| `backend.txt` | `ruff check`, `ruff format --check`, `pytest -v` |

Captured 2026-11-29T07:40Z at commit `d292791`. The commands below were run exactly as shown.

## Environment (from environment.txt)
- Linux x86_64 (cloud container), **Flutter 3.41.6 / Dart 3.11.4** (same as the owner's Mac).
- Python 3.13.18; fastapi 0.165.0, sqlalchemy 2.1.9, pydantic 2.14.4.
- PostgreSQL 16.15 (local service).

## Results

| Suite | Command (from the package directory) | Result |
|-------|--------------------------------------|--------|
| pte_core static analysis | `dart analyze --fatal-infos` | No issues found |
| pte_core tests | `dart test` | **140 passed**, 0 failed |
| pte_app static analysis | `flutter analyze --fatal-infos` | No issues found |
| pte_app tests | `flutter test` | **25 passed**, 0 failed |
| backend lint/format | `uv run ruff check . && uv run ruff format --check .` | All checks passed; 29 files already formatted |
| backend tests | `uv run pytest -v` | **96 passed**, 0 failed |

### What the 140 shared-logic tests cover (`packages/pte_core/test`)
| File | Tests | Covers |
|------|-------|--------|
| `objective_vectors_test.dart` | 40 | Shared JSON vectors (also run by Python) for MCSA/HCS/SMW, MCMA, choice FIB, typed FIB, Re-order, HIW, WFD, ASQ |
| `form_vectors_test.dart` | 28 | Shared Form vectors: SWT 4/5/75/76; WE 119/120/199/200/300/301/380/381; SST 39/40/49/50/70/71/100/101; capitals, punctuation, sentence count, word counting |
| `objective_rules_test.dart` | 11 | Exhaustive MCMA (all 32 selections), no negative marking on FIB, key validation, Re-order missed pairs, HIW penalty, WFD order and apostrophes |
| `form_rules_test.dart` | 28 | Word counting edge cases, SWT/WE/SST bands, spelling bands |
| `speech_content_test.dart` | 11 | Word alignment (substitution/omission/insertion, fillers, ties), RS content bands |
| `exam_engine_test.dart` | 14 | Speaking timeline (prep/record/3 s silence rules), exam session order, section clocks, expiry, auto-submit, JSON recovery |
| `spec_test.dart` | 8 | 22 scored types; 9/5/8 section split; item-count ranges; published trait maxima; 2025 task timings; human-review list; uncertainty flags |

(Per-file counts come from `dart test -r json` / `flutter test --machine`, counting successful non-hidden tests per file. The totals match the summary lines in the raw outputs.)

### The 25 app tests (`apps/pte_app/test`)
| File | Tests | Covers |
|------|-------|--------|
| `content_test.dart` | 6 | Sample bank parses; every key scores full marks; blank keys are among the options; Re-order permutation; SWT model answer passes Form; exam payload strips answers |
| `teacher_mode_test.dart` | 3 | MCSA check, explanation and retry; MCMA negative-marking note; SWT word counter and Form feedback |
| `exam_mode_test.dart` | 6 | Official order; no feedback or answers in exam; section expiry auto-advance; full expiry → report without 10–90; resume after restart with draft; phone-size layout regression |
| `api_content_repository_test.dart` | 2 | API item mapping, bearer token, unknown future types skipped, HTTP errors |
| `api_exam_gateway_test.dart` | 6 | Start, countdown between server calls, deterministic idempotency key, 409 → ExamRejected, active/finished, report mapping |
| `home_test.dart` | 2 | Both modes plus disclaimers; independent language settings |

### The 96 server tests (`backend/tests`)
| File | Tests | Covers |
|------|-------|--------|
| `test_scoring_vectors.py` | 68 | Same JSON vectors as Dart (objective + Form) and exhaustive MCMA |
| `test_content_api.py` | 13 | 401/403; key validation; licence required; duplicates; unpublished invisible; publish needs approval; no self-review; versioning; practice scoring; idempotent retry; retire |
| `test_exam_api.py` | 11 | Official order enforced; exam payload has no answers; strict order; idempotent retry; section clock; expiry with server authority; per-user isolation; report scoring (no 10–90); finish early; append-only trigger; forms/active endpoints |
| `test_me_and_engine.py` | 4 | Engine parity with Dart; profile and locales; DB roles can't be escalated by token; consent ledger |

**Mutation check (manual, 2026-11-28):** removing the zero floor in `objective.py` made 4 tests fail. This shows the tests do detect wrong scoring.

## PostgreSQL test configuration
- URL: `PTE_TEST_DATABASE_URL` (default `postgresql+psycopg://pte:pte@localhost:5432/pte_test`).
- `tests/conftest.py` runs the **real Alembic migrations**, `downgrade base` then `upgrade head`, once per session. Every table is truncated after each test.
- An injected clock (`utcnow` dependency override) makes timing tests deterministic.
- Auth: HS256 dev tokens with a ≥32-character test secret (`PTE_ENV=test`).

## Build and CI status

| Target | Status | Evidence |
|--------|--------|----------|
| **GitHub Actions** | **Passing.** 7 runs on this branch, all `success` (runs #1–#7, 2026-11-28 → 2026-11-29). Run #7 (`d292791`): jobs `pte_core`, `pte_app` (including `flutter build web`), and `backend` (Postgres 16 service) all green. | GitHub Actions run 46238925597. *Correction:* docs/09 previously said CI had never run. That was wrong. |
| Web | Built in CI and locally; E2E checked in Chromium | CI step "flutter build web"; Playwright sessions (2026-11-28) |
| **iOS** | **Release build installed and running on the owner's iPhone 16 Pro Max** (Flutter 3.41.6, Xcode 26.4). Debug launch fails on the Mac because of the macOS Local Network permission over a hotspot: an environment limitation, not a code defect. | Owner's screenshots 2026-11-29 |
| **Android** | **Not verified.** No Android build has been produced (no SDK in the container; not run on the owner's Mac). | — |
| macOS / Windows desktop | **Not configured.** The app has no desktop platform folders. | — |

## Manual testing still required
1. Android build and a run on a device or emulator.
2. On iPhone: Re-order drag usability; FIB dropdowns; keyboard behaviour in the writing tasks; exam resume after force-quit (release build).
3. VoiceOver/TalkBack labels; dynamic type at the largest size.
4. Offline behaviour on device: airplane mode during an API-backed exam.

## Untested or unverified functionality (do not treat as verified)
- The 501 path for AI-required tasks (TD-04).
- Speaking timeline UI (none exists); audio of any kind.
- OIDC mode against a real identity provider (only the dev HS256 path is tested).
- Android; desktop.
- Load or performance; security scanning.
- Accessibility.
