# Requirements Traceability Matrix (v1, 2026-11-29)

Source of requirements: the original master brief (sections numbered as in the brief).
Status: **CT** complete and tested · **IT** implemented, not fully tested · **PI** partial · **PH** placeholder · **NS** not started · **PL** planned (doc reference).

| Req | Requirement (brief) | Design doc | Code | Tests / evidence | Status | Planned in |
|-----|---------------------|------------|------|------------------|--------|-----------|
| R2.1 | Realistic exam simulator | 01 §3.1, 02 §5 | exam_session.dart, exam.py, features/exam/* | exam_mode_test, test_exam_api, browser E2E | PI | 14, 16, 12 (9-lite) |
| R2.2 | All 22 scored types | 01 §2.2 | task_specs.dart (all 22); UIs for 7 | spec_test | PI (7/22 UI) | 16, 12 (2C) |
| R2.3 | AI scoring engine | 03 | deterministic only | vectors | PI | 12 (5, 6) |
| R2.4 | Personal AI teacher | 03, 07 | — | — | NS | 12 (7-lite) |
| R2.5 | Large original question bank | 05, 18 | content.py, item_validation.py; 7 items | test_content_api | PI | 18 |
| R2.6 | Pronunciation and writing diagnostics | 03 §3.3, §4 | Form rules only | form vectors | PI | 12 (5, 6) |
| R2.7 | Estimated 10–90 scores | 03 §5 | deliberately none | report `estimate: null` test | NS (by design) | Commercial (Phase 8) |
| R2.8 | Progress analytics | 19 §3 | — | — | NS | 12 (7-lite) |
| R2.9 | Admin question management | 06 | admin API only | test_content_api | PI | Commercial |
| R2.10 | Validated calibration | 03 §5 | — | — | NS | Commercial |
| R3 | Verify Pearson facts; label assumptions | 01, 09, 14 | provenance in task_specs | spec_test (uncertainty flags); guide SHA check | CT (current scope) | 14 §B (guide fingerprint) |
| R4A | Exam Mode requirements (timers, auto record, one-play, recovery, no hints) | 01 §3.1 | section timers, recovery, no hints | exam tests | PI (no item timers, no audio) | 14 §A, 15 |
| R4B | Teacher Mode (feedback, model answers, retries, notebooks) | 01 §3.2 | 7 types | teacher_mode_test | PI | 12 (7-lite) |
| R5 | Hybrid speech pipeline + provider comparison | 03 §3, 04, 17 | speech_content.dart (alignment) | speech_content_test | PI (research) | 17 §4, 12 (5) |
| R6 | Pronunciation teacher | 03 §3.3 | — | — | NS | 12 (5, 7-lite) |
| R7 | Writing assessment pipelines | 03 §4 | Form only | form vectors | PI | 12 (6) |
| R8 | Deterministic R/L scoring, negative marking only where specified, unit tests | 03 §2 | objective.dart/.py | 140 + 68 tests; exhaustive MCMA | CT | 14 §B (regressions) |
| R9 | Personal AI teacher, multilingual settings independent | 01 §3.3 | settings.dart, me.py | home_test, test_me | PI (settings only) | 12 (7-lite) |
| R10 | Question workflow (blueprint → review → publish → monitor) | 05, 18 | review/publish API | test_content_api | PI | 18 |
| R11 | Admin dashboard, no app release for content | 06 | API + ApiContentRepository | api_content_repository_test, E2E | PI (no UI) | Commercial |
| R12 | Two-stage scoring + calibration metrics | 03 §1, §5 | Stage 1 (deterministic part) | vectors | PI | Commercial |
| R13 | Score audit (append-only, versions) | 03 §6, 05 §4 | item_score + triggers, rules_version | trigger test | IT (no AI artifacts yet) | 12 (5, 6) |
| R14 | Student dashboard | 19 §3 | — | — | NS | 12 (7-lite) |
| R15 | Architecture evaluation | 02 | as built | CI | CT | — |
| R16 | Security and privacy | 02 §6, 10 | auth, RBAC, consent ledger | tests | PI | 14 §D, 10 (TD-19/20) |
| R17 | Phased roadmap with acceptance criteria | 07, 12 | — | — | CT (revised) | — |
| R18 | Development rules (no fabricated results, no hardcoded AI scores, etc.) | all | grep checks | docs/11 | CT (ongoing) | — |
