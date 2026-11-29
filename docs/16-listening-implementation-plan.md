# 16: Listening Module Implementation Plan (8 types; awaiting approval)

Depends on Phase 1.5 (item timers) and the audio infrastructure (doc 15).

## Verified sources
Rules and timings come from the pearsonpte.com Listening format page (retrieved 2026-11-29) and the current Score Guide (SHA-identical to July 2025).
- **Common rules:** audio "begin[s] to play automatically"; "you are only able to listen to the audio recording once"; section time approx. 31–39 min; erasable noteboard allowed (our app offers a scratch pad).
- **Prompt-length mapping** is now verified by headings on the page for MCMA, FIB, HIW and WFD (it replaces the earlier "page-order inferred" note). The remaining ones (SST, HCS, MCSA, SMW) match the page order and are marked verified-by-order.

## Per-type plan

| # | Type | Official rules (verified) | UI | Audio | Prep / pre-audio | Response timing | Answer format | Scoring (existing engine) | Feedback (Teacher) | Assets per item |
|---|------|---------------------------|----|-------|------------------|-----------------|---------------|---------------------------|--------------------|-----------------|
| 1 | **Summarize Spoken Text** | Audio 60–90 s; "10 minutes to listen and write your summary"; 50–70 words; Content 0–4 (human-reviewed), Form 0–2, Grammar 0–2, Vocab 0–2, Spelling 0–2 | Player status bar (no controls in exam) + text editor + word count + scratch pad | Autoplay once | none stated | **Item timer 10 min, starting when the item starts (includes listening)** | text | **Form only** (deterministic). Content/Grammar/Vocab/Spelling **not assessed** until the writing AI pipeline exists. **Never shown as a total score.** | Form issues; transcript and model summary after submit | audio, transcript, key points, model answer |
| 2 | **Multiple Choice, Multiple Answers** | Audio 80–120 s; 7 s before the recording; +1 per correct, −1 per incorrect, min 0 | Question + checkbox options | Autoplay once after 7 s | 7 s | section | set of option ids | `scoreMultipleAnswers` ✓ | Per-option explanation + transcript with evidence highlighted | audio, transcript, options, key, explanations |
| 3 | **Fill in the Blanks** | Audio 30–60 s; 7 s before; +1 per word spelled correctly, min 0 | Transcript with text inputs in the gaps; spellcheck and autocorrect **off** | Autoplay once after 7 s | 7 s | section | list of strings | `scoreTypedBlanks` ✓ (exact spelling; variants only if listed) | Per-blank correct word, spelling diff | audio, transcript with gaps, key (+ accepted variants) |
| 4 | **Highlight Correct Summary** | Audio 30–90 s; correct/incorrect | Summaries as radio cards | Autoplay once | not stated (none implemented) | section | option id | `scoreSingleAnswer` ✓ | Why each summary is right or wrong | audio, transcript, 3–5 summaries, key |
| 5 | **Multiple Choice, Single Answer** | Audio 30–60 s; 5 s before; correct/incorrect | Radio options | Autoplay once after 5 s | 5 s | section | option id | `scoreSingleAnswer` ✓ | Explanation | audio, transcript, options, key |
| 6 | **Select Missing Word** | Audio 20–70 s; final word(s) replaced by a beep; correct/incorrect | Radio options | Autoplay once (audio contains the beep) | not stated | section | option id | `scoreSingleAnswer` ✓ | Explanation + full transcript | audio **with beep**, transcript, options, key |
| 7 | **Highlight Incorrect Words** | Audio 15–50 s; 10 s before; +1 per correct highlight, −1 per wrong, min 0 | Transcript as tappable word tokens (toggle highlight) | Autoplay once after 10 s | 10 s | section | set of word indices | `scoreHighlightIncorrectWords` ✓ | Each error word with the spoken word | audio, displayed transcript, spoken transcript, error indices |
| 8 | **Write from Dictation** | Audio 3–5 s; +1 per correct word spelled correctly; "type… in the correct order" (tip) | Single text field; autocorrect off | Autoplay once | not stated | section | text | `scoreWriteFromDictation` ✓ **[ASSUMPTION S1: order-insensitive]**, plus order-sensitive report (doc 14 §B) | Word-by-word diff (missing / misspelled / extra / order) | audio, reference sentence (+ variants) |

"Not stated" means Pearson's page gives no pre-audio pause. We won't invent one: audio starts when the item loads (after preload).

## Shared components
`ListeningItemScaffold` (status bar: "Beginning in Ns" → "Playing" → "Completed", no controls in exam) · `ScratchPad` · `TokenHighlighter` · `GapTextField` · existing `ChoiceView` reused · `TranscriptReveal` (Teacher only).

## Automated tests (per type)
- Widget: the exam shows no play/seek controls; audio auto-starts after the stated pause (fake player); a second play is impossible; the answer is captured; no feedback in exam.
- Scoring: existing shared vectors, plus new vectors for empty answers and for every type.
- Teacher: feedback renders the transcript only **after** submission.
- SST: item timer of 10 min includes playback; the "not assessed" traits are shown and **no total** is shown.
- Server: listening items are served without keys in exam; audio URL only for the current item.

## Manual tests
On iPhone: autoplay with the silent switch on (audio session category), headphones and Bluetooth, an interruption (call) during playback, low-volume warning, HIW tapping precision on a small screen, keyboard covering FIB gaps.

## Acceptance criteria
1. All 8 types playable in Teacher Mode and in a Listening mock section with verified timings.
2. Objective types score through the existing engine; vectors pass in Dart and Python.
3. SST shows Form only, clearly labelled as partial assessment.
4. No answer, transcript or explanation is reachable during an exam (API test + widget test).
5. ≥ 20 items per type available (doc 18), with audio generated and licence recorded.

## Effort
UI for 8 types 5–6 d · item authoring tools/pipeline 2 d · tests 2 d · **≈ 9–10 d** (after docs 14 and 15).
