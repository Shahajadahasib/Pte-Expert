# PTE Expert: Design Documentation

This folder is the design baseline for the platform. It answers the "First Task" brief:
product understanding, verified requirements, architecture, scoring methodology,
benchmarking, data/API design, roadmap, testing strategy, open questions and risks.

| # | Document | Covers brief items |
|---|----------|--------------------|
| 01 | [Product & verified PTE requirements](01-product-and-pte-requirements.md) | 1, 2, 5 |
| 02 | [Architecture & technology comparison](02-architecture.md) | 3, 4 |
| 03 | [Scoring methodology, speech/writing pipelines, calibration, audit](03-scoring-methodology.md) | 6 |
| 04 | [AI provider benchmarking plan](04-provider-benchmarking-plan.md) | 7 |
| 05 | [Database design](05-database-design.md) | 8 |
| 06 | [API design](06-api-design.md) | 9 |
| 07 | [Roadmap, testing strategy, open questions, risks](07-roadmap-testing-risks.md) | 10–13 |
| 08 | [Phase 1 completion report](08-phase1-report.md) | Progress log |
| 09 | [Complete project audit (2026-11-29)](09-project-audit.md) | Audit §1–12 |
| 10 | [Technical debt register](10-technical-debt.md) | Audit §8 |
| 11 | [Test evidence](11-test-evidence.md) + [raw outputs](test-evidence/) | Audit §9 |
| 12 | [Revised roadmap (MVP + commercial)](12-revised-roadmap.md) | Audit §10, §12 |
| 13 | [Personal-use MVP](13-personal-use-mvp.md) | Audit §11 |
| 14 | [Phase 1.5 foundation corrections](14-foundation-corrections.md) | Plan |
| 15 | [Audio architecture](15-audio-architecture.md) | Plan |
| 16 | [Listening implementation plan](16-listening-implementation-plan.md) | Plan |
| 17 | [Speech provider research](17-speech-provider-research.md) | Phase 0 |
| 18 | [Question bank plan](18-question-bank-plan.md) | Plan |
| 19 | [UI/UX plan](19-ui-ux-plan.md) | Plan |
| 20 | [LLM provider benchmark plan](20-llm-provider-benchmark.md) | Plan |
| — | [Requirements traceability](requirements-traceability.md) · [Decision log](decision-log.md) · [AI collaboration](ai-collaboration/) | Governance |

## Decision status labels (used everywhere)

| Label | Meaning |
|-------|---------|
| **[VERIFIED]** | Read directly from an official Pearson or vendor source, cited with retrieval date. |
| **[PUBLIC-RULE]** | A scoring rule Pearson publishes (e.g. "-1 per incorrect option, minimum 0"). Safe to implement exactly. |
| **[RECOMMENDED]** | Our engineering recommendation, with reasoning. It can be changed. |
| **[EXPERIMENTAL]** | Our own model or assumption. Must be validated with data before we rely on it. |
| **[UNDECIDED]** | Needs a decision from the product owner, or a benchmark result. |
| **[UNCERTAIN]** | A source exists, but it is ambiguous or conflicts with other sources. |

## Primary sources (retrieved 2026-11-28)

- Pearson, *PTE Academic Score Guide – Test Taker*, July 2025 web edition (© 2026),
  `pearsonpte.com/ctf-assets/.../Score_Guide__Test_Taker__-_PTE_Academic_-_July_2025__web_.pdf`
- Pearson, *Updates to PTE Academic*: `pearsonpte.com/pte-updates-2025/`
- Pearson, test format pages: `pearsonpte.com/pte-academic/test-format/{speaking-writing,reading,listening}/`
- Pearson, *Test Tips: New Speaking Questions 2025* (PDF)
- Pearson article, *How to Respond to a Situation task*
- Microsoft Learn, *How to use pronunciation assessment* and *Language support* (Azure AI Speech)

The authoritative extracted facts live in code at
`packages/pte_core/lib/src/spec/task_specs.dart`. Each entry has a `source` field,
so any difference between the docs and the code can be checked.

**Rule:** if Pearson publishes a newer Score Guide, update `task_specs.dart` and the
scoring rule tests *first*, then these documents.
