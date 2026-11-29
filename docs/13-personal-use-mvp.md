# 13: Personal-Use MVP (Audit §11)

**Goal:** a reliable app you can use to prepare for **your** PTE Academic exam, covering all 22 scored types with honest feedback.

## In scope (priority order)
1. **Exam-faithful timing** for all types (Phase 1.5): item timers, verified prep and response windows.
2. **Listening practice**, all 8 types (objective scoring already exists).
3. **Speaking practice**, all 7 types + Personal Introduction: record, replay, compare with a model answer.
4. **Pronunciation correction:** provider-based word/phoneme feedback, evidence-gated; pronunciation notebook.
5. **Writing assessment:** SWT, WE and SST traits with explained feedback.
6. **Meaningful AI feedback:** every issue states what, why, how to fix, how to avoid, and an example, referring to *your* answer.
7. **Original questions:** ~25 per type (doc 18).
8. **Realistic mocks:** full-length, official item timers, recovery.

## Out of scope for now
Subscriptions and payments; admin UI (content via scripts/API); multi-user analytics; 10–90 calibration; store release; desktop targets; translations (UI stays English; explanations in English first).

## Running setup for personal use (no paid infrastructure)
- **App:** release build on your iPhone (free Apple ID: re-install every 7 days; the Apple Developer Program at US$99/year removes this. Your choice.)
- **Backend:** runs on your Mac (PostgreSQL + FastAPI + local file storage). The iPhone reaches it over the same network (debug-only network permissions, doc 14 §D).
  - Alternative: the app keeps working offline for objective practice. Speaking and writing feedback need the backend plus provider keys.
- **Speech provider:** chosen by the benchmark (doc 17). Azure F0 gives 5 h/month free.
- **LLM for writing and content feedback:** one provider key stored on the backend only (never in the app).

## Expected external costs (personal use, monthly)

| Item | Estimate | Basis |
|------|----------|-------|
| Speech assessment | **$0** up to 5 h audio (Azure F0); above that, the paid rate is **unverified** (check the Azure calculator) | Verified free tier (doc 17) |
| Writing/content feedback (LLM) | ~**$0.04 per essay** (1 pass) to **~$0.13** (3 passes for stability) on Claude Opus 5.5 ($4/M in, $20/M out); ~half that on Claude Sonnet 5.5 ($2/$10). For 100 writing tasks/month: **$4–13**. | Assumes ~3k input + ~1.5k output tokens per pass; pricing from the Claude API reference (cached 2026-11-03). Re-measure with real prompts. |
| Question generation (one-off) | ~**$40–80** for ~555 items, including a second verification pass, on Opus 5.5 | Assumes ~2k in / ~3k out per item + verification. Estimate only. |
| TTS for item audio | **$0** within Azure F0's 0.5 M characters/month (≈ 555 items fit within 1–2 months) | Verified free tier |
| Hosting | **$0** (your Mac) | — |
| Apple Developer Program | $0 (7-day re-install) or US$99/year | Optional |

**Total for personal use: roughly $5–20/month plus a one-off ~$40–80**, assuming free tiers hold and usage is as estimated.

## Definition of done (personal MVP)
- All 22 types practicable on your iPhone with verified timings.
- Objective types scored by Pearson's published rules. Speaking and writing feedback come from integrated providers, clearly labelled as estimates.
- At least 2 full mocks completable end to end with recovery.
- No unverified answer key published; no score labelled as a PTE score.
