# ChatGPT Review

This file is reserved for **independent review feedback written by ChatGPT** (pasted in by the repository owner).

Claude does not write in this file and never invents its contents.

## Template for each review entry

```
## Review <n>: <date>
Reviewer: ChatGPT (<model, if known>)
Commit reviewed: <hash>
Scope: <files / features>

### Findings
| # | Severity | File:line | Finding | Suggested action |
|---|----------|-----------|---------|------------------|

### Questions for Claude
-
```

---

## Review 1: 2026-11-29
Reviewer: ChatGPT (GPT-6.2)
Commit reviewed: 983eacc (code 65afdf4)
Scope: targeted static review of Phase 1.5 commit diffs and exam.py, exam_screen.dart, blanks_view.dart, release configuration checker. Not a complete repository audit; no independent test execution. Push CI #15 not verified (workflow connector only returns PR runs).

### Findings
| # | Severity | File / function | Finding and action |
|---|---|---|---|
| R1 | High | apps/pte_app/lib/widgets/items/blanks_view.dart, _setBlank | Shared swap logic incorrectly applies to independent dropdown blanks: selecting the same word in two dropdowns clears or swaps the earlier answer. Restrict swap logic to word-bank mode. Test repeated valid dropdown answers and distinct option sets. |
| R2 | High | apps/pte_app/lib/features/exam/exam_screen.dart, _tick, _next, onChanged | Input and Next remain enabled during submission/expiry; _busy is not an edit lock, and empty drafts bypass auto-submit. Dialog can outlive question. Freeze immutable answer at deadline, disable input and navigation while pending, scope dialogs to attempt/seq, prevent concurrent submits, test lifecycle/offline/expiry. Five-second server grace cannot prove client finalized before deadline; document limitation. |
| R3 | High | backend/app/modules/exam.py, _finalize, report | GET report still finalizes and scores an expired in-progress attempt. Existing test explicitly expects this. Clarify lazy finalization vs truly read-only GET; prefer explicit finalization or worker. Concurrent finalization risk: _load has no visible row lock; verify DB constraints and transactional serialization with concurrent requests. |
| R4 | High before distribution | tool/check_release_config.py, BuildConfig.resolve | Static source check does not verify actual archive or effective local overrides; personal flag permits arbitrary HTTP host and compiled token. Separate personal/store build entrypoints, enforce store archive checks, restrict local server and use short-lived credentials. No paid or public release yet. |
| R5 | Medium | backend/app/modules/exam.py, report/_finalize | Unanswered items have null max_points; malformed responses become 0/0 with scored status; raw totals can omit missed objective opportunities. Preserve objective denominator for unanswered, distinguish invalid/pending/scored and test report totals. |
| R6 | Medium | backend/app/modules/exam.py, answer | Identical retry returns current view without enforcing deadlines; test retry after expiry and avoid stale state. |
| R7 | Medium | backend/app/scoring/objective.py and Dart equivalent | Ordered WFD uses O(n*m) memory/time. Bound input length and validate payloads before scoring; test oversized input. |
| R8 | Verification | CI/iOS/Android | Confirm latest push CI, verify effective iOS signing and personal build on owner's iPhone; Android debug APK is not release or physical device verification. |

### Recommended gate and next phase
Owner approval required for D-17/D-18 and FT2. Fix R1/R2 and resolve or explicitly document R3/R5/R6 before building new exam functionality. R4 is mandatory before any distribution; isolate personal builds now. No extra paid services authorized. After owner approval, implement reusable audio playback/recording and eight Listening practice types incrementally, five original questions each (40), clearly distinguish generated from human-reviewed content. SST remains form-only. Exam audio interruption flags, no automatic replay, secure bounded idempotent uploads, microphone permission in both iOS plists, physical device testing, and no personal audio or keys in Git. Prepare model benchmark without spending; start speech pilot with 15–20 minutes only after owner consent. Preserve full roadmap and stop after FT2. No calibrated 10–90 score. Update CLAUDE_RESPONSE.md with findings disposition, regression tests, CI and commit. Do not represent this review as full independent verification.

