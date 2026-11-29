# Task Queue

Status: `todo` · `doing` · `done (<commit>)` · `blocked (<reason>)`

## Phase 1.5: authorised 2026-11-29 (owner's priority order)

| # | Task | Debt / doc ref | Depends on | Status |
|---|------|----------------|------------|--------|
| 1 | Release-build security: iOS local-network exception Debug-only; Android cleartext debug-only; INTERNET permission for release | TD-02, doc 14 §D | — | done (b7e7c45) |
| 2 | Refuse dev tokens in release builds | TD-02 | — | done (b7e7c45) |
| 3 | Individual question timers (SWT 10 min, WE 20 min, SST 10 min incl. audio) in Dart + Python engines; silence rule limited to ASQ/RA/RS/DI/RL; shared timing vectors; custom-timing label | TD-01, TD-03, doc 14 §A | — | done (0c6af09) |
| 4 | Duplicate-answer handling (practice + exam idempotency scoping) | TD-05, TD-06 | — | done (84c4e31) |
| 5 | Report retrieval no longer triggers scoring (finalize on submission) | TD-07 | — | done (84c4e31) |
| 6 | Scoring assumptions + regression tests: WFD order-sensitive + insensitive; empty-answer vectors for all objective types; negative-marking scope test; skill-mapping pin; task-catalogue parity (Dart ↔ Python); 501 test | TD-04, TD-13, doc 14 §B | — | done (f3bc6d4) |
| 7 | Correct interfaces: two-panel Re-order; drag-and-drop Reading FIB with tap alternative | TD-08, doc 14 §C | — | done (65afdf4) |
| 8 | Clear incomplete-scoring labels (writing traits "not assessed"; no writing total); practice list grouped by skill with all 22 types and honest statuses | TD-09, doc 19 §2 | — | done (65afdf4) |
| 9 | Android build verification (CI `flutter build apk --debug`) | TD-10 | 1 | done (9095c4e, CI run #12 green) |
| 10 | GitHub Actions verification of all of the above | — | 1–9 | see CURRENT_STATUS (CI runs #12-#13 green) |
| 11 | Repo consistency: bundle ID / team via git-ignored xcconfig override; `.gitignore` housekeeping | TD-11, TD-25 | — | done (b7e7c45); owner must create LocalOverrides.xcconfig |

## After Phase 1.5 (requires review before starting)
Roadmap A items FT2–FT8 in `docs/12-revised-roadmap.md`.

## Review 1 corrections (ChatGPT, 2026-11-29)

| # | Finding | Status |
|---|---------|--------|
| R1 | Dropdown blanks independent | done |
| R2 | Exam input/navigation locking, frozen answers, dialog scoping | done |
| R3 | Row lock + unique score constraint; lazy finalisation documented (D-19) | done (in part by design) |
| R4 | Separate personal entry point, local-only HTTP, expiring dev tokens, built-app checker | done; archive check pending on owner's Mac |
| R5 | Max points for unanswered, `invalid` status, objective totals | done |
| R6 | Retry enforces deadlines | done |
| R7 | Payload bounds before scoring | done |
| R8 | CI verified; device verification | CI done; device pending (owner) |
