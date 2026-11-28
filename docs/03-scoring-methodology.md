# 03: Scoring Methodology

> Principle: **we measure traits we can justify, then calibrate them to the 10–90 scale
> using consented real outcomes.** We never claim to reproduce Pearson's engine, item
> weights or conversion tables, because none of them are published.

## 1. Two-stage architecture

```
 Stage 1  Trait assessment (per item)                      Stage 2  Calibration (per attempt)
 ┌──────────────────────────────────────────┐              ┌───────────────────────────────┐
 │ objective rules  → item points (exact)   │              │ features: per-skill trait      │
 │ speech pipeline  → content/pron/fluency  │──trait rows─▶│ aggregates, item counts,       │
 │ writing pipeline → content/form/gram/... │              │ confidences                    │
 └──────────────────────────────────────────┘              │ model → skill & overall        │
                                                           │ estimates + 80% intervals      │
                                                           └───────────────────────────────┘
```

**Stage 1 outputs** are on Pearson's *published trait scales* (e.g. Pronunciation 0–5,
Content 0–6, Form 0–2), plus a continuous internal value and a confidence. We publish
trait scores to students as "estimated trait band", not as official points.

**Stage 2** maps features to skill scores. Until we have calibration data, Stage 2 runs
a **provisional linear mapping** (percentage of max points per skill → 10–90). It is
labelled *"uncalibrated estimate"* in the UI and is never shown as a precise number;
it is shown as a wide band.

## 2. Objective scoring ([PUBLIC-RULE], implemented in `pte_core`)

| Type | Rule | Min |
|------|------|-----|
| MCSA (R/L), HCS, SMW | 1 if correct option chosen, else 0 | 0 |
| MCMA (R/L) | +1 per correct selected, −1 per incorrect selected | 0 |
| R&W FIB, Reading FIB | +1 per blank matching key | 0 |
| Re-order Paragraphs | +1 per adjacent pair (a,b) in response that is also adjacent in that order in key | 0 |
| HIW | +1 per correctly highlighted word, −1 per highlighted word that is not an error | 0 |
| Listening FIB | +1 per blank with correctly spelled word | 0 |
| WFD | +1 per key word present, correctly spelled. Pearson does not publish its matching algorithm. **[EXPERIMENTAL]:** our algorithm is multiset matching on normalised tokens: case-insensitive, punctuation ignored, and order **not** required. Order handling is labelled uncertain. | 0 |
| ASQ | Correct if any accepted answer appears in the transcript (after normalisation) | 0 |

Normalisation choices (case, punctuation, hyphen, apostrophe, British vs American
spelling acceptance for WFD/FIB) are versioned config: `normalisation_version`. Whether
Pearson accepts both spellings is **[UNCERTAIN]**. Default: accept per-item listed
alternatives only. Accepting a variant is an *item-level* decision recorded in the
answer key.

## 3. Speaking pipelines

### 3.1 Shared stages (each stage is separately versioned and stored)

1. **Audio QC:** duration, clipping, SNR estimate, silence ratio, sample rate. On failure
   the response is flagged `unscorable_audio`, with low confidence and a re-record
   prompt in Teacher mode.
2. **ASR:** verbatim transcript with word timestamps and confidences. Disfluencies are
   kept ("um", repetitions).
3. **Reference alignment** (when a reference exists: RA, RS): Levenshtein alignment at
   word level gives the substitutions, omissions and insertions. Fillers and hesitations
   are ignored **[PUBLIC-RULE for RS content]**.
4. **Pronunciation assessment:** a provider (e.g. Azure scripted assessment) returns
   phoneme, syllable and word accuracy. For free speech (DI, RL, SGD, RTS) we use the
   *ASR transcript as the reference text*. This is the pattern Microsoft documents for
   unscripted assessment. It is weaker evidence, so confidence goes down.
5. **Fluency features** (computed ourselves, provider-independent): articulation rate,
   speech rate, mean length of run, count and duration of silent pauses (≥250 ms,
   ≥1 s "long"), filled pauses, repetitions, false starts, longest smooth run (needed
   for the published "three-word run" descriptor).
6. **Content assessment:** task-specific (below).
7. **Trait mapping:** features map to the 0–5 / 0–6 bands with ordinal models trained on
   *our* human-rated data, using Pearson's published descriptors as the rubric.
   Before any human-rated data exists, mapping uses hand-set thresholds labelled
   **[EXPERIMENTAL v0]**.
8. **Gatekeeping:** if Content = 0, the item total is 0 **[PUBLIC-RULE]**.

### 3.2 Per task

| Task | Constructs | Content method | Specific error handling | Confidence drivers |
|------|-----------|----------------|------------------------|-------------------|
| **RA** | Content (reading accuracy), Pron, OF | Word alignment vs text; error count normalised by text length | Started late (mic opened, 3 s silence) gives an empty response. Off-script speech gives many insertions. | ASR WER on reference words; QC |
| **RS** | Content 0–3, Pron, OF | Alignment; apply published bands: 3 = all words in sequence; 2 = ≥50 %; 1 = <50 %; 0 = almost nothing. "In correct sequence" = longest common subsequence. | Fillers ignored | Short audio leaves little pronunciation evidence, which lowers pronunciation confidence |
| **DI** | Content 0–6, Pron, OF | LLM judge with *structured image facts* (admin-authored key features list, relationships, numbers) and the transcript, following the published 0–6 descriptors. Coverage of key features is measured deterministically as a signal. | Template/memorised detection: n-gram overlap with known templates plus a cross-student similarity index gives Content 0 per the published rule, **flagged for review, not auto-applied in v0** | LLM self-consistency (3 samples) and ASR confidence |
| **RL** | Content 0–6, Pron, OF | Key-point list (admin-authored) plus lecture transcript; LLM judge on paraphrase, coverage and coherence descriptors | Verbatim copying ratio vs lecture transcript (descriptor 2–3 mentions repetition without reformulation) | Same |
| **ASQ** | Vocabulary 0–1 | Accepted-answer list matched in transcript | Multiple different answers ("hedging") gives incorrect. **[EXPERIMENTAL policy]** | ASR confidence on matched token |
| **SGD** | Content 0–6, Pron, OF | Per-speaker key points + relationship points; coverage per speaker and synthesis (descriptors reward relationships between views) | Only one speaker covered caps the band (descriptor-based) | Same |
| **RTS** | Content 0–6, Pron, OF | LLM judge: communication goal accomplished? context addressed? situational appropriacy (register, politeness)? | Copying prompt language lowers content (descriptor 2–3) | Same |

### 3.3 Evidence gates for pronunciation teaching (non-negotiable)

We report a *specific phoneme error* only when **all** of these hold:
- The provider returned phoneme-level output for the locale. Today that means en-US
  with IPA or SAPI. Other locales give word or syllable level only.
- Phoneme accuracy is below the threshold θ (benchmarked per provider), **and** the word
  was recognised as the target word (no miscue).
- For substitution claims ("you said /s/ for /θ/"), the NBest spoken phoneme is used
  (en-US only), and its confidence margin is ≥ δ.
- Audio QC passed.

Otherwise we say *"this word was hard to recognise"*. We give word-level guidance and
never invent a phoneme diagnosis. θ and δ are **[EXPERIMENTAL]** until the benchmark in
doc 04 is done.

## 4. Writing pipelines

### 4.1 Deterministic layer (no AI)
- Word count (tokeniser rules versioned; hyphenated words and numbers defined in
  config). Pearson does not publish its tokeniser **[UNCERTAIN]**.
- SWT: sentence count (exactly one terminal punctuation, no internal sentence break),
  5–75 words, not all-caps → Form.
- WE/SST: word bands → Form; all-caps / no punctuation / bullets-only detection.
- Spelling: Hunspell dictionaries (en-US + en-GB accepted, per item config) give the
  error count, mapped to the 0–2 spelling trait **[PUBLIC-RULE thresholds]**.
- Grammar signals: LanguageTool (self-hosted, LGPL) gives a rule-level error list.

### 4.2 LLM rubric layer
- One prompt **per task and per trait group**, not a generic prompt. It includes the
  published descriptor text, the source text or key points, and the deterministic
  findings. Output is strict JSON: band, evidence quotes (character offsets), rationale.
- Feedback object per issue: `what`, `why`, `fix`, `avoid_next_time`,
  `improved_example`, `span`. The LLM is told *not* to rewrite whole answers. A full
  "model rewrite" is a separate, clearly labelled optional view that shows a diff.
- Stability: temperature 0, 3 samples, median band. Disagreement >1 band gives low
  confidence and a human-review queue (Teacher mode: shown as "uncertain").
- Gatekeeping: Content 0 or Form 0 means item total 0 **[PUBLIC-RULE]**.

### 4.3 Validation set
Expert-rated corpus: target ≥300 responses per task before claiming any agreement.
Two raters each, with adjudication. We report quadratic weighted kappa (QWK) per trait,
for rater vs rater and for model vs adjudicated score.

## 5. Calibration (Stage 2) [EXPERIMENTAL]

**Target:** official skill and overall scores from consented students whose official
test date is within *N* days of a full mock (N = 14 proposed **[UNDECIDED]**).

**Datasets:** `train` / `calibration` / `validation`, split **by student** (never by
attempt) and frozen by hash. The validation set is touched only for release decisions.

**Candidate models,** compared by nested CV on train:
1. Ridge on per-skill trait aggregates (baseline).
2. ElasticNet (feature selection when the feature count grows).
3. Monotonic gradient boosting (LightGBM with monotone constraints; more trait points
   never lowers the estimate).
4. Ordinal / IRT-informed: once there are enough responses, estimate person ability θ
   per skill (2PL/GRM via `mirt`/`py-irt`) and map θ → 10–90.

**Uncertainty:** conformal prediction intervals (split conformal on the calibration
set) give 80 % intervals. They are reported per estimate and checked for coverage on
validation.

**Metrics** (all reported per release): MAE, RMSE, Pearson r, Spearman ρ, calibration
plot (predicted vs observed in deciles), interval coverage, % within ±5 and ±10,
band-error rates around common cut scores (e.g. 50/58/65/79), subgroup MAE by L1 and
accent group (minimum n per subgroup before reporting), and test-retest (two mocks
within 7 days, same student).

**Release gate:** a calibration version ships only if validation MAE ≤ the current
version, interval coverage is within ±5 pp of nominal, and no subgroup MAE is
>1.5× overall. **No accuracy figure goes in marketing** unless it comes from an
independent validation set and the method is published alongside.

## 6. Score record & audit

Every estimate stores: value, interval (lo/hi), confidence label, `pipeline_version`,
`model_version`, `rubric_version`, `calibration_version`, `scored_at`, and links to
every `score_artifact` (raw ASR, raw provider JSON, raw LLM JSON, prompt hash). Rows
are **append-only**. Re-scoring with a new model creates new rows; the old ones are
kept. The UI shows the latest, and the history is auditable.

## 7. Wording rules in the product

- Always: "Estimated score (unofficial)". Never "your PTE score".
- Practice-item scores are shown as trait bands, **never** converted to 10–90.
- Only *full mocks* produce 10–90 estimates, shown with their interval.
