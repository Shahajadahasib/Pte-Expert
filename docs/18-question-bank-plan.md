# 18: Question Bank Expansion Plan (personal-use MVP)

**Target:** 20–30 original items per scored type, about **500–600 items**, plus 5 Personal Introduction prompts. No Pearson or commercial PTE bank content is used, paraphrased or "adapted".

## 1. Item schema (extends the current `item_version`)
Already present: `id`, `public_code`, `task_type`, `topic`, `content`, `answer_key`, `explanation`, `model_answer`, `licence`, `source`, `difficulty_authored`, `content_hash`, `version`, `reviews`, `status`.

To add (migration 0002/0003):

| Field | Purpose |
|-------|---------|
| `difficulty_band` (1–5, author guess) + `difficulty_estimated` (from responses, later) | Never shown as calibrated |
| `rubric_ref` | Pearson trait set version for the type (e.g. `pte-2025-07:SST`) |
| `audio_asset_id`, `audio_transcript`, `audio_meta` (voice, accent, rate, TTS engine/version) | Listening and speaking prompts |
| `image_asset_id`, `image_facts` (structured key features for Describe Image scoring) | DI |
| `key_points` (RL, SGD, SST, SWT) and `speaker_points` (SGD) | Content scoring later |
| `accepted_variants` (WFD/FIB spelling) | Explicit, per item |
| `quality_status` (draft → auto_checked → key_verified → language_reviewed → approved → published) | Workflow |
| `generation_meta` (model, prompt hash, date) | Provenance |

## 2. Production workflow
1. **Blueprint per type:** topic list (academic: science, environment, health, education, technology, society, arts, business, history), target lengths from Pearson (e.g. RA ≤ 60 words; WFD audio 3–5 s; SST audio 60–90 s), a difficulty spread (30 % easier, 50 % medium, 20 % harder by author judgement).
2. **Draft generation:** an LLM writes original texts and items. A human (you or me) edits.
3. **Automated checks** (code):
   - structural validator (exists: `item_validation.py`), extended to all 22 types;
   - key re-derivation: a second independent LLM pass answers the item blind, and any disagreement goes to human review;
   - word and duration limits;
   - readability band;
   - exact and near-duplicate detection (embedding cosine ≥ 0.9 flagged);
   - a web-similarity spot check on texts (≥ 1 sentence copied verbatim is a reject).
4. **Answer-key verification:** mandatory human check of every key before `approved`. **Unverified keys can't be published** (already enforced: publish needs a final approval by a different user than the author).
5. **Media:**
   - **Audio:** neural TTS (e.g. Azure TTS F0 gives 0.5 M characters/month free; verified on the pricing page), with US/UK/AU voices across items. SGD needs 3 distinct voices. Every file gets a stored transcript, voice id and engine version. TTS licence terms must allow our use (personal use is low risk; re-check before commercial use).
   - **Images (DI):** generated charts (matplotlib from synthetic data, fully original), plus diagrams. Store the source data so `image_facts` are exact.
6. **Review and publish:** separate reviewer role (existing).
7. **Monitor:** after real use, look at the p-value and discrimination per item; flag defective items.

## 3. Counts and effort (MVP)

| Group | Types | Items | Assets | Effort |
|-------|-------|-------|--------|--------|
| Reading (5) | RWFIB, RMCM, RO, RFIB, RMCS | 25 × 5 = 125 | text only | ~2 d |
| Writing (2) | SWT, WE | 25 + 30 = 55 | model answers, key points | ~1.5 d |
| Listening (8) | SST, LMCM, LFIB, HCS, LMCS, SMW, HIW, WFD | 25 × 8 = 200 | **TTS audio + transcripts** | ~4 d |
| Speaking (7) | RA, RS, DI, RL, ASQ, SGD, RTS | 25 × 7 = 175 | RS/RL/ASQ/SGD/RTS audio; DI charts | ~4 d |
| **Total** | 22 | **~555** | | **~11–12 d** (with your review time ~1–2 h/day during that period) |

**Quality over count:** a type ships with fewer items rather than unverified ones.

## 4. Scaling to thousands (commercial)
The same pipeline with an admin review UI, a reviewer pool with inter-rater checks, per-item statistics (IRT once ≥ 200 responses per item), exposure control in exam forms, and licensed voice actors for listening if TTS quality is judged insufficient.
