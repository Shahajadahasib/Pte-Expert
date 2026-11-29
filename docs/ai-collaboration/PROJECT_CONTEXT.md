# Project Context (shared by Claude and ChatGPT)

**Product:** PTE Expert, a PTE Academic preparation app with two separate modes: an Examination Mode (realistic, no feedback) and a Personal Teacher Mode (practice with feedback).

**Owner:** the repository owner (Flutter developer). Immediate goal: personal preparation for an upcoming PTE Academic exam (Roadmap A). Long-term goal: a commercial product (Roadmap B).

**Repository:** https://github.com/Shahajadahasib/Pte-Expert (renamed from `Pte-Expert-`; the old URL redirects)
**Working branch:** `claude/pte-platform-architecture-r8h7k5` (the repository has no `main` branch yet)

## Stack (as built)
| Part | Technology | Path |
|------|-----------|------|
| Shared domain logic | Pure Dart package `pte_core` | `packages/pte_core` |
| Student app | Flutter **3.41.6** / Dart 3.11.4 (pinned to the owner's toolchain) | `apps/pte_app` |
| Server | Python FastAPI + SQLAlchemy 2 + Alembic, PostgreSQL 16 | `backend` |
| CI | GitHub Actions `.github/workflows/ci.yml` | — |

## Non-negotiable rules
1. No fabricated test evidence. No invented Pearson rules. No random or hardcoded scores.
2. Answer keys are never exposed during Examination Mode.
3. No API keys or credentials in the repository.
4. No 10–90 score estimate until a validated calibration exists. Never claim Pearson-equivalent accuracy.
5. Untested functionality is never marked as verified. Automated validation is distinguished from human review.
6. Established requirements are never changed silently; changes go to `DECISION_LOG.md`.

## Key documents
- Requirements and verified Pearson facts: `docs/01-product-and-pte-requirements.md`
- Scoring methodology: `docs/03-scoring-methodology.md`
- Audit and debt: `docs/09`, `docs/10`
- Test evidence: `docs/11`, `docs/test-evidence/`
- Roadmaps: `docs/12-revised-roadmap.md`
- Phase 1.5 plan: `docs/14-foundation-corrections.md`
- Audio, Listening, providers, question bank, UI: `docs/15`–`docs/19`
- LLM benchmark plan: `docs/20-llm-provider-benchmark.md`

## How to review (for ChatGPT)
Write findings in `CHATGPT_REVIEW.md` (newest first, with date, commit reviewed, and file:line references). Claude replies in `CLAUDE_RESPONSE.md`. Agreed work goes to `TASK_QUEUE.md`.
