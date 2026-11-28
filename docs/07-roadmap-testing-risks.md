# 07: Roadmap, Testing Strategy, Open Questions, Risks

## 1. Roadmap

Each phase has requirements, design, tasks, tests, acceptance criteria, docs and a
completion report. **We don't move to the next phase until the current one passes its
acceptance criteria.**

| Phase | Scope | Acceptance criteria (summary) |
|-------|-------|-------------------------------|
| **0: Research & validation** | Verify Pearson facts (done for the July 2025 guide); provider benchmark (doc 04); pricing; legal review of "PTE" trademark usage; benchmark dataset consent flow | Benchmark report with chosen speech pipeline; cost per full mock computed from verified prices; legal sign-off on naming and disclaimers |
| **1: Foundation** | Monorepo; `pte_core` (task specs, objective scoring, form validation, exam timing state machine); Flutter app shell with two modes and settings; FastAPI skeleton, auth, Postgres schema, CI | All `pte_core` rules unit-tested against published rules; app builds for web and Android; CI green |
| **2: Exam engine** | Test-form blueprint, server-authoritative timers, recording with VAD auto-stop, upload and retry, resume after kill/offline, final auto-submit | Chaos tests: kill the app mid-recording and mid-section, then resume with no data loss; timers within ±1 s of the server |
| **3: Question bank & admin** | Admin CRUD, versions, review workflow, assets, licences, duplicate detection, publish/retire, generation jobs | One item per type authored end-to-end through review → publish with no app release |
| **4: Objective scoring** | Server Python port verified against shared vectors; item stats job | 100 % of vectors pass in both Dart and Python |
| **5: Speaking** | Pipelines from doc 03 §3, evidence gates, pronunciation teacher | QWK targets met vs human set; phoneme-claim precision ≥ 0.8 |
| **6: Writing** | Deterministic and LLM layers, feedback objects | QWK targets; injection tests pass; feedback contains no whole-answer rewrite |
| **7: AI teacher** | Mistake mining, notebooks, spaced repetition, daily plan, tutor chat | Feedback references the student's actual mistakes (checked by an eval suite) |
| **8: Calibration** | Consented official-result collection, datasets, model selection, intervals | Release gate in doc 03 §5 |
| **9: Mocks & launch** | Full mocks, dashboard, privacy hardening, load test, store release | Security review; DPIA; load test at the target concurrency |

## 2. Testing strategy

| Level | What | Tools |
|-------|------|-------|
| Unit (Dart) | Every scoring rule, form rule, timing transition, word counter | `dart test` |
| Shared vectors | JSON cases run by both the Dart and Python engines | `test/vectors/*.json` |
| Widget | Exam screens: no hints visible, countdown behaviour, auto-advance | `flutter_test` |
| Integration | Record → upload → score → report on emulator and web | `integration_test`, Playwright for web |
| API | Contract tests generated from OpenAPI; authz matrix (role × route) | pytest, schemathesis |
| Scoring quality | Human-rated gold sets per task; QWK regression gates in CI (nightly) | Notebook + CI job |
| LLM | Determinism, JSON validity, prompt-injection, bias by L1 | Eval harness |
| Chaos | Network drop, app kill, clock skew, duplicate submit | Scripted |
| Security | SAST, dependency audit, signed-URL expiry, IDOR tests | CI |

## 3. Unresolved technical questions

1. Read Aloud response window per item. Pearson says "varies by item". What rule do we use?
2. WFD scoring: is word order considered? Are British/American spelling variants accepted?
3. Word-count tokeniser rules (hyphens, numbers, contractions) used by Pearson.
4. Skill attribution changes in the July 2025 guide (R&W FIB → Reading only; ASQ →
   Listening only; Listening FIB → Listening only). Is this intentional or a layout
   artefact? We follow the guide as printed and flag it.
5. Which speech pipeline wins the benchmark (P1–P4)?
6. How do we provide phoneme-level feedback for en-GB/en-AU, given Azure's en-US-only
   phoneme output?
7. Auth provider choice; storage provider choice (R2 vs S3) after the price check.
8. Exam timer policy during network loss.
9. Licensing source for lecture/discussion audio: TTS (licence terms of the TTS vendor
   for commercial redistribution) or voice actors.
10. Minimum calibration sample size per subgroup to publish metrics.

## 4. Risks & assumptions

| Risk | Impact | Mitigation |
|------|--------|-----------|
| Students read estimates as official scores | Legal and trust damage | Mandatory wording rules; intervals; disclaimers; no practice-item 10–90 conversion |
| Trademark: "PTE" is Pearson's mark | Takedown, store rejection | Legal review in Phase 0; descriptive use only; no Pearson logos or UI copying |
| Speech scoring bias against some L1 groups | Unfair feedback | Subgroup metrics as a release gate; evidence gates |
| Invented phoneme errors | Students "fix" correct speech | Precision-first gates; "uncertain" wording |
| Calibration data scarcity | No validated estimates | Incentivised consented uploads; keep provisional labelling until validated |
| LLM cost per essay or mock | Margin | Cache; small models for deterministic-ish tasks; batch; measure in Phase 0 |
| Provider lock-in / deprecation (e.g. Azure retired content assessment) | Pipeline breakage | Adapter interface; stored raw outputs; re-score capability |
| Copyright in generated items (memorised third-party text) | Legal | Similarity check against web and known banks; human review; provenance stored |
| Audio privacy breach | Severe | Short-lived signed URLs; encryption; retention; least-privilege; audit logs |
| Flutter web audio quirks (Safari) | Exam reliability | Phase 2 device matrix; recommend mobile app for exam mode |

**Assumptions:** primary users are on Android; English item content only; launch
markets include India, Nepal, Australia and Pakistan (to be confirmed); a single region
deployment is initially acceptable for data-residency rules (to be confirmed with legal).
