# 14: Phase 1.5: Foundation Corrections (plan, awaiting approval)

No code has been changed for this plan. Each item lists the Pearson source (verified 2026-11-29 on pearsonpte.com format pages and the current Score Guide, SHA-identical to the July 2025 edition), the change, tests, and acceptance criteria.

## A. Examination timing

### Verified Pearson timing facts (only these will be implemented)

| Task | Pearson statement | Timer type |
|------|-------------------|-----------|
| Summarize Written Text | "10 minutes to write your summary" | **Item timer** |
| Write Essay | "20 minutes to write your essay" | **Item timer** |
| Summarize Spoken Text | "10 minutes to listen and write your summary" (**includes listening time**) | **Item timer** |
| Read Aloud | "30–40 seconds to read the text and prepare"; response "varies by item, depending on the length of text" | Item: prep + record. Exact values are per item; Pearson doesn't publish a formula. |
| Repeat Sentence | Audio 3–9 s; mic opens after audio; 15 s | Item |
| Describe Image | 25 s prep, 40 s | Item |
| Retell Lecture | 3 s look; audio ≤90 s; 10 s prep; 40 s | Item |
| Answer Short Question | Audio 3–9 s; mic opens after audio (no tone); 10 s | Item |
| Summarize Group Discussion | Audio ≤3 min; 10 s prep; 2 min | Item |
| Respond to a Situation | Text ≤60 words plus audio; 10 s prep; 40 s | Item |
| Personal Introduction | 25 s read/prepare; 30 s record; one attempt | Item (unscored) |
| Reading items | "Time to answer: Not applicable"; section-timed (23–30 min) | Section |
| Listening items except SST | "Not applicable"; section-timed (31–39 min). Pre-audio pause: 7 s (MCMA, FIB), 5 s (MCSA), 10 s (HIW) as stated on the format page | Section + pre-audio pause |
| Silence rule | 3 s no-start / 3 s pause **stated for ASQ**, and the page says "This also applies to … Read aloud, Repeat Sentence, Describe Image and Re-tell Lecture" | Applies **only** to those 5 types. Not assumed for SGD/RTS/PI. |

**Not published by Pearson** (we must not invent them; they stay labelled as configurable assumptions):
- the section time used in a full test form (Pearson gives ranges only);
- Read Aloud per-item response length;
- whether unused item time rolls over;
- the silence rule for SGD and RTS.

### Changes
1. **Model:** add `itemDeadline` alongside section deadlines in `ExamSession` (Dart) and `EngineState` (Python). Item timers apply to SWT, WE, SST and all speaking types. A response closes when the item **or** section deadline passes, whichever is first.
   - [ASSUMPTION A1] Part 1 section time remains the cap. Pearson's Part 1 duration is a range, so full mocks use the item timers plus a section cap from the blueprint.
2. **Silence rule scope:** `SpeakingTimeline` currently applies the 3 s rule to every speaking task. Restrict it to ASQ, RA, RS, DI and RL. SGD, RTS and PI use the full window.
   - *This corrects an over-generalisation in the current code.*
3. **Read Aloud:** make prep (30–40 s) and the response window per-item data on the item, not a constant. The default stays labelled EXPERIMENTAL.
4. **Mini-mock labelling:** test forms get a `timing_profile` (`official_item_timers` | `custom_practice`). The UI shows "Custom practice timing (not official)" for custom ones.
5. **Interruption safety:** item deadlines are persisted (client JSON and server row). On resume, the server recomputes. The client never extends a deadline.
6. **Shared timing vectors:** `packages/pte_core/test/vectors/exam_timing.json`, run by both engines.

### Tests
SWT expiry auto-submits the typed text (draft captured); WE 20 min; SST 10 min including audio; an item deadline before the section deadline; a section deadline before the item deadline; resume mid-item; the silence rule not applied to SGD/RTS; the RA per-item window; custom-timing label displayed.

### Acceptance
All timing vectors pass in Dart and Python. No timing constant remains without a source or EXPERIMENTAL label.

## B. Scoring verification

| Topic | Finding | Action |
|-------|---------|--------|
| WFD word order | Pearson: points = "each correct word spelled correctly"; tips say "type … in the correct order"; format page: "Does your response include all the words in the sentence and only these words?" **Pearson does not publish whether order affects points.** | Keep scoring order-insensitive, but **label it [ASSUMPTION S1]** in code, vectors and feedback. Add an *order-sensitive* LCS variant behind a config flag, and report both in Teacher Mode ("words correct" vs "words in order"), so practice never overstates. Regression vectors for both. |
| Skill mappings | 2025 guide prints ASQ → Listening; R&W FIB → Reading; L-FIB → Listening (older guides differed) | Follow the current guide (it's the primary source); keep the `uncertain` flag; add a test that pins the printed mapping, so a future guide change forces a review |
| 2025 changes | SGD and RTS added; human Content review list; extra questions; enhanced criteria. All already in `task_specs` | Add a "guide fingerprint" test: the SHA-256 of the verified guide is stored in docs, and a monthly manual re-check is noted in the roadmap |
| Correct / incorrect / empty | Implemented; empty → 0, no error | Add explicit "empty response" vectors for every objective type (currently some types only) |
| Negative marking | MCMA (R/L) and HIW only, floor 0 | Already vector-tested; add a test asserting **no** other type subtracts |
| Partial credit | FIB per blank; Re-order adjacent pairs; WFD per word | Covered; add multi-occurrence Re-order edge cases |
| Unsupported AI scoring | Server returns 501; no test (TD-04) | Add tests; the client shows "This task needs AI scoring, which isn't connected yet" and never shows 0 |

All corrected rules get regression vectors in `test/vectors/*.json`, run by both engines.

## C. Question interface corrections

| Item | Plan |
|------|------|
| Re-order Paragraphs | Two panels (Source / Target) like the test: tap or drag a box into Target, reorder within Target, move it back. A mobile layout stacks the panels vertically. **Scoring is unchanged** (Target order only; unplaced boxes earn nothing). Widget tests for moving, reordering, unplacing and partial placement. |
| Reading FIB (drag & drop) | A word-bank chip row with real `Draggable`/`DragTarget`, plus **tap-to-place** as an accessible alternative. A word dropped on a filled gap swaps; drag back to the bank to clear. Scoring unchanged. Widget tests. |
| R&W FIB (dropdown) | Unchanged (it matches the test). |
| Writing feedback | Banner: "Form check only, not a writing score." Each Pearson trait is listed with its status (Form ✓ assessed; Content, Grammar, Vocabulary, Spelling, DSC, GLR shown as *not assessed yet*). No total is shown for writing until the traits exist. |

## D. Build and repository consistency

| Item | Plan |
|------|------|
| Bundle ID | Keep `com.pteexpert.pteApp` as the committed default. Add `ios/Flutter/LocalOverrides.xcconfig` (git-ignored, `#include?` from Debug/Release xcconfig) where the owner sets `PRODUCT_BUNDLE_IDENTIFIER = com.hasib.pteexpert` and `DEVELOPMENT_TEAM`. **The team ID is never committed.** Provide a `.example` file. |
| Local network (iOS) | Move `NSAllowsLocalNetworking` and `NSLocalNetworkUsageDescription` into a **Debug-only** Info plist variant (`INFOPLIST_FILE` per configuration). Release builds get no ATS exception. Verified by a CI step that greps the built release plist. |
| Dev token | A release build asserts `PTE_DEV_TOKEN` is empty (fails to start otherwise). |
| Android | Add a CI job `flutter build apk --debug`. Manifest: `INTERNET` (release) and `RECORD_AUDIO` (when recording lands). Cleartext HTTP for the dev API only via a debug `network_security_config`. |
| GitHub Actions | Already green (7 runs). Add jobs: Android APK build; spec-parity test; `pip-audit`. |
| Tests | Run all suites; add every regression above. Test evidence is regenerated into `docs/test-evidence/` with a new capture date. **Earlier evidence files are kept, not overwritten**, by adding a dated subfolder. |

## Estimated effort (Phase 1.5)

| Part | Effort |
|------|--------|
| A Timing | 3–4 d |
| B Scoring | 1.5 d |
| C Interfaces | 2.5 d |
| D Build/repo | 1.5 d |
| Docs/evidence | 0.5 d |
| **Total** | **≈ 9–10 developer-days** |

## Acceptance criteria (Phase 1.5 complete)
1. All existing tests still pass, plus the new regression tests (target ≥ 60 new).
2. Release iOS plist contains no local-network exception; Android debug APK builds in CI.
3. Item timers verified in both engines by shared vectors; mini mock labelled custom.
4. No writing total shown until traits exist; Re-order and FIB interactions match the test layout.
5. Docs 01/09/10/11 updated; decision log entries added.
