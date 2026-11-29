# 09: Complete Project Audit (2026-11-29)

Scope: the actual repository at commit `c8d7002` (branch
`claude/pte-platform-architecture-r8h7k5`, GitHub `Shahajadahasib/Pte-Expert`).
No features were added or changed for this audit.

## 0. Evidence base (re-run for this audit)

| Check | Environment | Result |
|-------|-------------|--------|
| `pte_core` analyze + tests | Linux, Flutter 3.41.6 / Dart 3.11.4 (same as the owner's Mac) | analyzer clean, **140 passed** |
| `pte_app` analyze + tests | same | analyzer clean, **25 passed** |
| backend ruff + pytest | Linux, Python 3.13, PostgreSQL 16.x (real DB, real migrations) | ruff clean, **96 passed** |
| Pearson rules source | `pearsonpte.com/pte-academic/scoring` → current Test Taker Score Guide PDF | **SHA-256 identical** to the July 2025 guide used for implementation (no rule changes since) |
| iOS device | owner's iPhone 16 Pro Max, release build | App installs and opens; home + practice list screenshots received. Debug mode blocked by macOS Local Network permission (environment issue). |
| Web | Chromium (Playwright), phone viewport | E2E: practice list from API; exam start → answer → reload → resume → report |
| Android | none | **Not verified** (no Android device or emulator used) |
| CI on GitHub | GitHub Actions, workflow `CI` | **Corrected 2026-11-29:** 7 runs, all `success`; run #7 (`d292791`) green on jobs pte_core, pte_app (with web build) and backend (Postgres 16). The original version of this audit wrongly said CI had never run. |

Size: 7,841 lines of Dart/Python source + tests (excluding generated platform folders).

---

## 1. Current project status

### What exists
1. **Design documentation** (docs/01–08): verified requirements, architecture, scoring methodology, benchmark plan, DB/API design, roadmap, risks.
2. **`packages/pte_core`** (pure Dart): catalogue of all 22 scored types + Personal Introduction with provenance; published objective scoring rules; Form rules; RA/RS word alignment; speaking-item timeline logic; resumable exam session.
3. **`apps/pte_app`** (Flutter): two separate modes; 5 reading item UIs + 2 writing UIs; Teacher feedback; Exam Mode against either a local engine or the server.
4. **`backend`** (FastAPI + PostgreSQL): schema, auth, RBAC, question-bank workflow, practice scoring, server-authoritative exam API, consent ledger.

### Phase status (against docs/07)

| Phase | Status |
|-------|--------|
| 0 Research & validation | **Partially complete.** Pearson rules verified. Provider benchmark, pricing and legal review **not started**. |
| 1 Foundation | **Substantially complete.** Open: Android build not verified; identity provider not chosen. (CI verified green, see docs/11.) |
| 2 Exam engine | **Partially complete.** Timing, order, recovery, auto-advance done. **No audio playback or recording.** |
| 3 Question bank & admin | **Backend workflow only.** No admin UI. 7 sample items. |
| 4 Objective scoring | **Rules complete for all 11 objective types** (Dart + Python, shared vectors). Only 5 have a UI. Item statistics not started. |
| 5–9 | **Not started**, except deterministic Form checks (Phase 6) and RA/RS content alignment logic (Phase 5). |

**We are currently at the end of Phase 1, in early Phase 2.** Phase 2 has not passed its acceptance criteria (no audio).

### Technical decisions so far
| Decision | Why |
|----------|-----|
| Flutter instead of Next.js | Owner's expertise; native iOS/Android for a mobile-first audience; one codebase. Trade-off: weak SEO, so use a separate marketing site. |
| Pure-Dart `pte_core` shared package | Same rules in app and admin; testable without Flutter. |
| Python FastAPI modular monolith | Speech/ML/statistics ecosystem; no premature microservices. |
| PostgreSQL with append-only score tables (DB triggers) | Audit requirement: scores are never overwritten. |
| Duplicate scoring engines (Dart client, Python server) verified by **shared JSON vectors** | Instant Teacher feedback offline plus server authority in Exam Mode, without letting them drift apart. |
| Server-authoritative exam timing with deterministic idempotency keys | Cheating resistance and safe network retry. |
| No 10–90 conversion anywhere | Pearson publishes no conversion. Calibration needs consented real results (Phase 8). |
| Flutter pinned to 3.41.6 | Owner's toolchain; avoids a forced multi-GB upgrade over a hotspot. |

---

## 2. Feature matrix

Status key: **CT** Complete and tested · **IT** Implemented, not fully tested · **PI** Partially implemented · **PH** Prototype/placeholder · **NS** Not started · **BL** Blocked.

**How the % is calculated:** the share of that feature's scope in docs/01–07 that exists *and* has test evidence. It is a judgement, so each row states its basis.

| Feature | Status | % | Basis for % | Source files | Test evidence | Missing | Dependencies | Next action |
|---|---|---|---|---|---|---|---|---|
| Application foundation | PI | 75 | Monorepo, 3 components, CI green on GitHub (7 runs); Android unverified | README.md, .github/workflows/ci.yml | 261 tests pass locally and in CI | Android build, release pipeline | — | Add Android CI build (doc 14 §D) |
| Authentication | PI | 45 | Server JWT verification (OIDC + dev) done and tested; no login UI; app uses a compile-time dev token | backend/app/auth.py, config.py; app/app.dart | test_content_api (401/403), test_me_and_engine | Identity provider, login/logout UI, token refresh | **Decision: provider** | Choose provider (doc 08 decision 2) |
| User profiles | PI | 40 | API for locales, variety and consents; no profile UI beyond local settings | backend/app/modules/me.py; app/settings.dart | test_me_and_engine; home_test | Profile UI synced with server, target score, exam date | Auth | After auth |
| Examination Mode | PI | 45 | Order, section timers, recovery, report work; only SWT + Reading; no audio tasks; demo section times | features/exam/*, pte_core exam_session.dart, backend exam.py | exam_mode_test (5), api_exam_gateway_test (6), test_exam_api (11), browser E2E | Speaking/Listening, per-item writing timers, full-length forms, real section times | Audio, recording | Phase 2 audio |
| Personal Teacher Mode | PI | 35 | Check/explain/retry for 7 types; no notebooks, history or personalisation | features/teacher/* | teacher_mode_test (3) | 15 types, notebooks, history, AI teacher | Speech/LLM | Expand types |
| 22 question types | PI | — | See §3 | — | — | — | — | — |
| Personal Introduction | PH | 10 | Timings in spec only (25 s / 30 s) | task_specs.dart | spec_test | UI, recording | Recording | Phase 2 |
| Examination timers | PI | 60 | Section timers server + client tested; speaking-item timeline logic tested but **no UI**; per-item SWT/WE/SST timers inside a section **not modelled** | exam_session.dart, exam_engine.py, speaking_timeline.dart | exam_engine_test, test_exam_api | Per-item timers, timeline UI | — | Model per-item writing timers |
| Audio playback | NS | 0 | — | — | — | Player, play-once rule, assets | Audio assets / TTS decision | Phase 2 |
| Microphone recording | NS | 0 | — | — | — | Recorder, VAD, upload | Permissions, storage | Phase 2 |
| Automatic submission | CT (sections) | 70 | Section expiry auto-advance and final auto-submit tested; speaking auto-stop only in logic | exam_session.dart, exam.py | exam tests (client, server, E2E) | Speaking auto-stop wiring | Recording | With recording |
| Examination recovery | CT (text items) | 75 | Kill/restart/reload resume + drafts tested on device engine and server; audio upload recovery N/A yet | exam_store.dart, exam_gateway.dart, api_exam_gateway.dart | exam_mode_test resume; browser reload E2E | Audio resume, offline answer queue (currently retry by tapping Next) | Recording | Add offline answer queue |
| Objective scoring | CT (rules) | 85 | All 11 objective types implemented in Dart **and** Python, vectors shared; UI wired for 5 | objective.dart, objective.py, vectors/*.json | 140 + 68 vector/rule tests; mutation check | UI for 6 listening objective types; item statistics | Audio | Listening UIs |
| Speaking scoring | PI | 10 | Only RA/RS content alignment (deterministic) exists; no pronunciation/fluency | speech_content.dart | speech_content_test | ASR, pronunciation, fluency, content LLM, aggregation | **External speech API + keys** | Phase 0 benchmark |
| Writing scoring | PI | 20 | Form + word count + spelling-band mapping only; Content/Grammar/Vocab/DSC/GLR not scored | form_rules.dart/.py | form tests + shared vectors | LLM rubric, grammar/spell tools | **LLM API + keys** | Phase 6 |
| Listening scoring | IT | 60 | Rules for MCMA/FIB/HCS/MCSA/SMW/HIW/WFD done and tested; SST Form only; no UI | objective.*, dispatch.py | vectors | UIs, SST content | Audio | Listening UIs |
| Pronunciation assessment | NS | 0 | — | — | — | Everything | Speech API | Benchmark |
| Phoneme-level feedback | NS | 0 | Evidence-gate design only (doc 03 §3.3) | — | — | Everything | Speech API (en-US only phonemes on Azure) | Benchmark |
| AI Personal Teacher | NS | 0 | — | — | — | Everything | LLM, history | Phase 7 |
| Grammar correction | NS | 0 | — | — | — | Everything | LanguageTool/LLM | Phase 6 |
| Vocabulary teaching | NS | 0 | — | — | — | Everything | LLM | Phase 7 |
| Multilingual explanations | PH | 5 | Settings stored (UI + explanation locale independent, tested); UI is English only; no translations | settings.dart, me.py | home_test | i18n (ARB), translated explanations | Translation workflow | Add Flutter i18n skeleton |
| Question bank | PI | 30 | Schema, versioning, validation, duplicate check, publish/retire via API (tested); **7 items** | content.py, item_validation.py, sample_bank.json | test_content_api (12), content_test | Content volume, media, difficulty data | Authoring effort | Content production |
| Question generation | NS | 0 | — | — | — | Generation pipeline | LLM | Phase 3 |
| Admin dashboard | NS | 5 | Admin **API** exists; no UI | content.py, exam.py | API tests | Flutter Web admin | — | Phase 3 UI |
| Score calibration | NS | 0 | Method designed (doc 03 §5) | — | — | Data, models | Consented official results | Phase 8 |
| Confidence ranges | NS | 0 | — | — | — | — | Calibration | Phase 8 |
| Student analytics | NS | 0 | — | — | — | Dashboard | Data | Later |
| Practice history | PH | 10 | Server stores practice responses + scores; app does not show history | item_response/item_score tables | test_content_api | History API + UI | — | Phase 7 |
| Mock exam history | PH | 15 | Attempts stored server-side; app shows only the last report | exam.py | test_exam_api | List API + UI | — | Later |
| Database | CT (Phase 1 scope) | 60 | 11 tables, migration up/down tested, append-only triggers tested; many designed tables absent | models.py, migrations/0001 | conftest migrates down→up; trigger test | Audio assets, notebooks, calibration tables | — | Add per phase |
| Backend APIs | CT (Phase 1 scope) | 50 | 17 endpoints implemented and tested; doc 06 lists more | app/modules/* | 96 tests | Uploads, notebooks, dashboard, deletion | — | Per phase |
| Security | PI | 40 | JWT, RBAC, separation of duties, CORS allowlist, no answer keys in exam payload, per-user 404 isolation (tested) | auth.py, exam.py | tests | Rate limiting, audit log, secret mgmt in deploy, pen-test | — | Rate limiting |
| Privacy | PI | 20 | Append-only consent ledger tested; no deletion/export; no retention jobs | me.py | test_consent_ledger | Deletion, export, retention, DPIA | Legal | Before any real user data |
| Automated testing | CT (current scope) | — | 261 tests, real Postgres, shared vectors, mutation check; CI green | */test(s) | docs/11 | Device integration tests, 501 path, security scans | — | doc 14 |
| UI/UX | PH | 25 | Functional Material UI, no design system, English only; see §7 | apps/pte_app/lib | widget tests | Design, grouping, accessibility, onboarding | — | §7 list |
| Mobile/desktop compatibility | PI | — | **iOS: verified (release)**; **Web: verified**; Android: unverified; macOS/Windows desktop: **not configured** (no platform folders) | apps/pte_app/{ios,android,web} | device screenshots, Playwright | Android test, desktop targets if wanted | — | Test Android |

---

## 3. The 22 question types

Legend: UI = question screen exists; Bank = items in the sample bank; Score = scoring implemented; Pearson = rule checked against the July 2025 Score Guide (current, SHA-verified 2026-11-29).

| # | Type | UI | Bank | Timer | Audio | Recording | Submit | Score | Feedback | Pearson rule | Tests | Remaining |
|---|------|----|------|-------|-------|-----------|--------|-------|----------|--------------|-------|-----------|
| 1 | Read Aloud | ✗ | 0 | Logic only | ✗ | Required ✗ | ✗ | Content alignment only | ✗ | Verified; **response time "varies by item", our 40 s is EXPERIMENTAL** | alignment tests | UI, recorder, pron/fluency |
| 2 | Repeat Sentence | ✗ | 0 | Logic only | Required ✗ | Required ✗ | ✗ | Content band 0–3 (deterministic) | ✗ | Verified (bands); "almost nothing" threshold ours | RS band tests | Same |
| 3 | Describe Image | ✗ | 0 | Logic (25 s / 40 s) | — (image) | Required ✗ | ✗ | ✗ | ✗ | Verified | timeline tests | Everything |
| 4 | Retell Lecture | ✗ | 0 | Logic (3 s + audio + 10 s / 40 s) | Required ✗ | Required ✗ | ✗ | ✗ | ✗ | Verified | timeline tests | Everything |
| 5 | Answer Short Question | ✗ | 0 | Logic (10 s) | Required ✗ | Required ✗ | ✗ | Transcript match (experimental hedging rule) | ✗ | Verified; **skill shown as Listening only in guide: UNCERTAIN** | vectors | Everything + ASR |
| 6 | Summarize Group Discussion | ✗ | 0 | Logic (10 s / 120 s) | Required ✗ | Required ✗ | ✗ | ✗ | ✗ | Verified (new 2025 task) | spec test | Everything |
| 7 | Respond to a Situation | ✗ | 0 | Logic (10 s / 40 s) | Required ✗ | Required ✗ | ✗ | ✗ | ✗ | Verified (new 2025 task) | spec test | Everything |
| 8 | Summarize Written Text | ✓ | 1 | Section-level only | — | — | ✓ | **Form only** (Content/Grammar/Vocab ✗) | Form what/why/fix/avoid + model answer | Verified (5–75 words, one sentence, capitals) | form vectors, widget test | LLM traits; per-item 10 min timer |
| 9 | Write Essay | ✓ | 1 | Section-level only | — | — | ✓ | **Form only** | Form feedback | Verified (bands 200–300 / 120–380) | form vectors | LLM traits; per-item 20 min timer |
| 10 | R&W Fill in the Blanks | ✓ | 1 | Section | — | — | ✓ | ✓ +1/blank | Explanation | Verified; skill attribution UNCERTAIN | vectors, content_test | More items |
| 11 | Reading MCMA | ✓ | 1 | Section | — | — | ✓ | ✓ ±1, min 0 | Explanation + negative-marking note | Verified | vectors + exhaustive | More items |
| 12 | Re-order Paragraphs | ✓ (single list) | 1 | Section | — | — | ✓ | ✓ adjacent pairs | Pair colouring | Verified | vectors | Two-panel UI (UNDECIDED) |
| 13 | Reading FIB (drag & drop) | ✓ (dropdown, not drag) | 1 | Section | — | — | ✓ | ✓ +1/blank | Explanation | Verified | vectors | Drag-drop UI (UNDECIDED) |
| 14 | Reading MCSA | ✓ | 1 | Section | — | — | ✓ | ✓ | Explanation + distractor reasons | Verified | vectors, widget test | More items |
| 15 | Summarize Spoken Text | ✗ | 0 | — | Required ✗ | — | ✗ | Form only | ✗ | Verified (50–70 / 40–100) | form vectors | UI, audio, LLM |
| 16 | Listening MCMA | ✗ | 0 | — | Required ✗ | — | ✗ | ✓ | ✗ | Verified | vectors | UI + audio |
| 17 | Listening FIB | ✗ | 0 | — | Required ✗ | — | ✗ | ✓ exact spelling | ✗ | Verified; variant spellings only if listed (our policy) | vectors | UI + audio |
| 18 | Highlight Correct Summary | ✗ | 0 | — | Required ✗ | — | ✗ | ✓ | ✗ | Verified | vectors | UI + audio |
| 19 | Listening MCSA | ✗ | 0 | — | Required ✗ | — | ✗ | ✓ | ✗ | Verified | vectors | UI + audio |
| 20 | Select Missing Word | ✗ | 0 | — | Required ✗ | — | ✗ | ✓ | ✗ | Verified | vectors | UI + audio |
| 21 | Highlight Incorrect Words | ✗ | 0 | — | Required ✗ | — | ✗ | ✓ ±1, min 0 | ✗ | Verified | vectors | UI + audio |
| 22 | Write from Dictation | ✗ | 0 | — | Required ✗ | — | ✗ | ✓ (order-insensitive: **EXPERIMENTAL**) | ✗ | Points rule verified; matching algorithm not published | vectors | UI + audio |
| — | Personal Introduction | ✗ | 0 | Spec (25 s / 30 s) | — | Required ✗ | ✗ | Unscored | — | Verified | spec test | UI + recorder |

**Totals:** UI exists for **7/22**. Scoring exists in some form for **17/22**: 11 objective, 3 Form-only, RA/RS content partial, ASQ match. Fully end-to-end in the app (UI + complete scoring): **5/22**, the Reading types.

### Outdated or incorrect assumptions found
1. **Per-item writing timers are not modelled.** In the real Part 1, SWT (10 min each) and WE (20 min) are timed per item, and so is SST in Listening. Our engine only has section clocks. The mini mock hides this because it has a single SWT. **Must fix before full mocks.**
2. **The mini mock's section times (10 min / 12 min) are demo values**, not Pearson's. They are labelled in code, but the UI doesn't say so.
3. Read Aloud response time (40 s) and prep (35 s, Pearson says 30–40 s) are our assumptions. They are flagged in code.
4. ASQ, R&W FIB and Listening FIB skill attributions follow the 2025 guide as printed. They differ from older guides and are marked UNCERTAIN.
5. WFD order-insensitive matching is our policy, not a Pearson rule.
6. The UI variants (single-list Re-order, dropdown instead of drag-and-drop FIB) deviate from the real test interface.
7. The **iOS bundle identifier** and Local Network capability the owner set in Xcode exist only on the owner's Mac. The repo still says `com.pteexpert.pteApp`. Decide whether to commit the change.

No incorrect *scoring* rules were found against the current guide.

---

## 4. Implemented architecture

| Layer | Actual |
|-------|--------|
| Frontend | Flutter 3.41.6 (Dart 3.11), Material widgets; targets iOS, Android, Web |
| Languages | Dart (client + shared core), Python 3.12+ (server) |
| Backend | FastAPI modular monolith; SQLAlchemy 2; Alembic |
| State management | `StatefulWidget` + explicit `AppServices` dependency passing; no state package yet (deliberate; reassess when screens grow) |
| Database | PostgreSQL 16 |
| Local storage | `shared_preferences`: settings, exam session snapshot, drafts |
| Cloud storage | **None yet** (S3/R2 undecided; needed for audio) |
| API | REST/JSON under `/v1`, OpenAPI auto-generated; idempotency keys on answers |
| Auth | Bearer JWT: OIDC/JWKS (prod) or HS256 (dev only, refused in production); roles in DB |
| Audio processing | **None** |
| AI integrations | **None.** No external AI service is called anywhere. |
| Scoring | Deterministic rules in `pte_core` (Dart) and `app/scoring` (Python), checked against shared vectors |
| Dependencies | pub (pinned by pubspec.lock), uv (uv.lock) |

```
Pte-Expert/
├── .github/workflows/ci.yml
├── docs/                     01–09 design + reports
├── packages/pte_core/        shared Dart: spec/, scoring/, exam/ + test/vectors/*.json
├── apps/pte_app/             Flutter app: app/, content/, features/{home,teacher,exam,settings}/, scoring/, widgets/items/
│   └── assets/content/sample_bank.json
└── backend/                  FastAPI: app/{auth,config,db,models,spec}.py, app/modules/, app/scoring/,
                              migrations/, scripts/seed_sample_bank.py, tests/
```

**Can it support the full product?** Yes. Nothing found needs replacing. Known extension points:
- object storage plus pre-signed uploads (audio);
- a Celery/Redis worker (async speech and LLM scoring, already in the design);
- a state-management library once the app has about 20 screens;
- Flutter i18n.

**Difference from the original proposal:** Next.js → Flutter (owner's choice, justified in doc 02).

**Housekeeping finding:** a few IDE and generated files are untracked locally (`.idea/`, `*.iml`, `.flutter-plugins-dependencies`, `.pytest_cache`, `.ruff_cache`). None are committed (verified with `git ls-files`), but they should be added to `.gitignore`.

---

## 5. Scoring audit

| Method | Type | External AI? | Hardcoded / random? |
|--------|------|--------------|---------------------|
| MCSA, HCS, SMW, MCMA, FIBs, Re-order, HIW, WFD | **Deterministic, Pearson's published rules** | No | No: computed from the answer key |
| ASQ transcript match | Rule-based; hedging policy experimental | No (no ASR connected) | No |
| SWT / WE / SST Form | Deterministic, Pearson's published bands | No | No |
| Spelling band mapping | Deterministic (needs an error count from a future spell checker) | No | No |
| RA/RS content | Deterministic word alignment; RS "almost nothing" threshold experimental | No | No |
| Pronunciation, fluency, content (speaking), writing traits | **Not implemented** | — | — |
| 10–90 estimates | **Not implemented, deliberately** (`estimate: null`) | — | — |

**Answers to the specific questions:**
- **Meaningful?** Objective scores are exactly the points Pearson's published rules award for that item. Form scores apply Pearson's published thresholds.
- **Raw or estimated?** Raw item points only. No PTE-scale estimate exists.
- **Random or hardcoded?** No. A search of all Dart and Python source for random-number APIs found none, and no external AI or HTTP scoring calls exist (the only match for a vendor name is a comment). All points come from answer keys and rules.
- **Incorrect answer:** 0 for that unit. MCMA and HIW subtract 1 per wrong selection, floored at 0.
- **Empty answer:**
  - Objective items: 0, no error.
  - Exam: the item is reported "Not answered".
  - Writing: Form 0 (too few words), which gates the item to 0, per Pearson.
- **External AI failure:** not applicable yet. No AI is called. The server returns **501** for task types that need AI rather than inventing a score (`dispatch.NotScorableHere` → HTTP 501). **This path has no automated test yet. That's a gap.**
- **Writing totals:** writing items are flagged **`incomplete`** and excluded from the objective total, so a Form-only score is never shown as an item score.

---

## 6. Question bank audit

| Question | Answer |
|----------|--------|
| Total items | **7** (bundled asset; the same 7 seeded into the dev DB) |
| By type | RMCS 1, RMCM 1, RO 1, RFIB 1, RWFIB 1, SWT 1, WE 1; the other 15 types: 0 |
| How created | Written by the assistant as original sample content; explanations written by hand |
| Storage | `apps/pte_app/assets/content/sample_bank.json` (offline) and PostgreSQL `item` / `item_version` (server) |
| Answer keys validated? | **Automatically:** structural validation (key ∈ options, permutation, blank counts) plus a test that every key scores full marks. **Not** reviewed by a human PTE expert. |
| Original? | Yes, written fresh. Not copied from Pearson or third-party banks. Not yet run through an external plagiarism or similarity check. |
| Audio / images | None |
| Difficulty | `difficulty_authored` author guesses only, labelled uncalibrated; no response-based difficulty yet |
| Duplicate detection | Exact duplicates only (SHA-256 of content). Near-duplicate (semantic) detection not implemented. |
| Add without app update? | **Yes, via the server API** (tested; app loads from `/v1/practice/items` when built with `PTE_API_URL`). The offline build still uses the bundled file. No admin UI yet. |

**Scaling path to thousands of items:**
1. A blueprint per task type (topic list, length and difficulty targets).
2. LLM draft generation into `draft` status only.
3. Automated checks: structural validator, key verification, readability and level, near-duplicate search with embeddings, and a web-similarity or plagiarism check.
4. Human review stages (quality → answer key → language → final), with **separation of duties already enforced**.
5. Media production: TTS or voice actors, and licensed or generated images with recorded licences.
6. Publish.
7. After roughly 200 responses per item, estimate difficulty and discrimination (IRT) and auto-flag defective items.

The current schema already holds versions, licence, source, reviews and content hash. Still missing: item statistics, embeddings, and the admin UI.

---

## 7. UI/UX audit (from the owner's iPhone screenshots and the code)

| Area | Finding | Severity | Recommendation |
|------|---------|----------|----------------|
| Practice list | Flat list of 7 items; no Speaking/Writing/Reading/Listening grouping; missing types are invisible, so the app looks incomplete without explaining why | High | Group by section, show all 22 types, mark unbuilt ones "coming soon", show item counts |
| Exam intro | "Mini mock" doesn't say that section times are demo values or that it isn't a full test | Medium | State scope and timings explicitly |
| Home | Plain; no progress, streak or recommendation; no login or profile | Medium | Add after auth and history |
| Re-order | Drag handle only; single list, unlike the real test | Medium | Validate on iPhone; consider two-panel version |
| Reading FIB | Dropdown instead of drag-and-drop | Low–Medium | Decide parity vs usability |
| Writing feedback | Says content scoring is unavailable (honest), but students may read Form 1/1 as "good" | Medium | Show "Form only, not a quality score" more prominently |
| Exam report | Raw points only (correct); no per-skill view | Low (by design) | Add per-skill raw breakdown, never 10–90 until calibrated |
| Language | English only, though language settings exist | Medium | Hide unfinished languages or add i18n |
| Accessibility | No audit (screen reader labels, contrast, dynamic type) | Medium | Audit before beta |
| Visual design | Default Material 3; no brand or design system | Low now | Design pass before beta |
| Dark mode | Not supported | Low | Later |
| Errors / offline | Exam has an offline banner; practice list shows the raw exception text | Low | Friendly error states |

---


---

## 8. Code quality and technical debt
See **[docs/10-technical-debt.md](10-technical-debt.md)**: 33 issues (2 Critical, 9 High, 13 Medium, 9 Low) with files, evidence, fixes and effort.

**Critical:**
- **TD-01:** no per-item timers for SWT, WE and SST.
- **TD-02:** dev-only iOS network exceptions and the dev token can ship in release builds.

## 9. Testing and verification
See **[docs/11-test-evidence.md](11-test-evidence.md)** and the raw outputs in [docs/test-evidence/](test-evidence/).
- **Tests:** 140 + 25 + 96 = 261 passing; analyzers and ruff clean.
- **Builds:** CI green on GitHub; iOS release build running on the owner's iPhone; **Android not verified**.

## 10. Updated roadmap
See **[docs/12-revised-roadmap.md](12-revised-roadmap.md)**. Part A covers the personal MVP (≈75–90 developer-days); Part B the commercial requirements.

## 11. Personal-use MVP
See **[docs/13-personal-use-mvp.md](13-personal-use-mvp.md)**: scope, setup without paid infrastructure, expected costs and definition of done.

## 12. Commercial product roadmap
See **[docs/12-revised-roadmap.md](12-revised-roadmap.md) Part B**.

## Related plans (awaiting approval)
14 foundation corrections · 15 audio architecture · 16 listening plan · 17 speech provider research · 18 question bank plan · 19 UI/UX plan · [requirements traceability](requirements-traceability.md) · [decision log](decision-log.md)
