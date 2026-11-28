# 08: Phase 0/1 Progress Report (2026-11-28)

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
| CI workflow | **Added, not yet run on GitHub** | `.github/workflows/ci.yml` |

**Test totals:** `pte_core` 112 passing; `pte_app` 17 passing; analyzer clean in both.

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

- **Backend:** FastAPI, Postgres, auth and server-authoritative timers are not started.
  Phase 1 acceptance requires them, so **Phase 1 is not complete.**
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
