# 12: Revised Roadmap (based on the repository at `d292791`)

Effort is in **focused developer-days (d)**. Ranges are estimates and will be re-estimated at each phase gate. A phase passes only when its acceptance criteria have test evidence (docs/11 style).

## Part A: Personal-use MVP track (priority)

| Phase | Scope | Depends on | Deliverables | Acceptance | Testing | Risks | Effort |
|-------|-------|-----------|--------------|------------|---------|-------|--------|
| **1.5 Foundation corrections** | doc 14 | — | Item timers; silence-rule scope; mini-mock labels; scoring regressions; two-panel Re-order; drag-and-drop FIB; honest writing feedback; debug-only iOS network config; Android CI build; practice screen grouped with honest statuses | doc 14 §Acceptance | Shared timing vectors, widget tests, CI APK | Scope creep | **9–10 d** |
| **2A Audio infrastructure** | doc 15 | 1.5 | Playback/recording services, policies, mic check, quality checks, upload queue; backend storage abstraction (local), upload/serve endpoints, migration 0002 | Device tests on iPhone pass the manual matrix; API tests for idempotent upload and validation | Fakes for the player/recorder; API tests; manual iPhone | iOS audio session; Flutter 3.41 package pins | **9–11 d** |
| **0B Speech benchmark** (parallel with 2A) | doc 17 §4 | 2A recorder (for your recordings) | Benchmark report; provider decision | Decision rule met with evidence | Scripted metrics | Vendor access/trials; time to record | **3–4 d** + ~2 h of your time |
| **3A Question bank v1** (parallel) | doc 18 | Schema extension (part of 2A) | ~555 original items with keys verified, audio (TTS), charts | Every published item passes automated checks + human key review | Validators, key re-derivation | Review bandwidth; TTS quality | **11–12 d** (+ your review time) |
| **2B Listening (8 types)** | doc 16 | 1.5, 2A, items | 8 UIs, Listening mock section | doc 16 §Acceptance | Widget + vectors + manual | Autoplay policies on iOS | **9–10 d** |
| **2C Speaking UIs (7 + PI)** | — | 2A | Prep/record/auto-stop flows; recordings saved; replay in Teacher Mode; **no scores yet** (labelled) | Timing per verified spec; single take in exam | Timeline vectors + device tests | Mic permissions | **7–8 d** |
| **5 Speaking assessment** | doc 03 §3 | 0B decision, 2C | Provider adapter; RA/RS content (existing alignment) + pronunciation + fluency features; DI/RL/SGD/RTS content via LLM rubric; evidence-gated phoneme feedback; pronunciation notebook | Feedback never claims a phoneme error without provider phoneme evidence; scores labelled as estimates | Recorded fixtures, contract tests | Provider limits (en-US-only phonemes) | **10–12 d** |
| **6 Writing assessment** | doc 03 §4 | LLM provider key | SWT/WE/SST traits via LLM rubric + deterministic checks; feedback objects (what / why / fix / avoid / example); injection tests | Agreement checked on ≥ 30 self-graded or expert-graded samples (small, honest) | Golden set, JSON validity, stability | LLM cost/variance | **7–9 d** |
| **7-lite AI teacher** | doc 03, 07 | 5, 6 | Mistake notebook (pronunciation/grammar/vocabulary), spaced review, daily recommendations from your history | Recommendations reference actual mistakes | Eval set | — | **6–8 d** |
| **9-lite Full mocks** | — | all above | Full-length forms with official item timers; section caps; report with per-skill raw results; **no 10–90** | A full mock runs end to end on iPhone with recovery | E2E + manual | Total test length | **4–5 d** |

**Personal MVP total: ≈ 75–90 developer-days.** With parallel tracks, the critical path is about 1.5 → 2A → (2B ∥ 2C) → 5 → 9-lite.

**Calibration (Phase 8) is deliberately out of the personal MVP.** One person's data can't calibrate a 10–90 estimate. Your official result, if you choose to record it, becomes the first data point.

## Part B: Commercial product roadmap (Audit §12; after the MVP)

| Area | Required for production |
|------|------------------------|
| Identity | Managed OIDC provider, email/social login, account recovery, MFA for staff |
| Payments | Subscriptions (App Store / Play billing rules for in-app digital goods; Stripe for web), entitlements, receipts validation |
| Admin | Flutter Web admin: item CRUD, review queues, media upload, item statistics, test-form builder, user support tools |
| Content | Thousands of items, reviewer pool, inter-rater checks, licensed voices, exposure control, plagiarism checks |
| Scoring | Validated speaking/writing pipelines; **calibration** with consented official results, train/calibration/validation splits, intervals, subgroup fairness (doc 03 §5) |
| Infra | Cloud hosting, managed Postgres with backups/PITR, object storage (S3/R2), job queue (Celery/Redis), CDN for audio, observability, staging environment |
| Security | Rate limiting, WAF, dependency scanning, pen-test, secrets manager, audit logs, incident response |
| Privacy / legal | Privacy policy, terms, consent flows, DPIA, vendor DPAs, data export/deletion, retention jobs, age policy, **trademark review of "PTE"**, store-listing claims review |
| Apps | Android + iOS store releases, crash reporting, analytics (privacy-preserving), localisation (UI + explanations), accessibility certification |
| Support | Help centre, feedback/reporting of bad items, refund policy |
| Quality | Load testing, device matrix, regression suites per release |

Commercial effort is not estimated here. It depends on the business model and team, and an estimate without those would be invented.
