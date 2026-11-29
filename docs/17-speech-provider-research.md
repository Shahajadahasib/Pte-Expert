# 17: Speech Assessment Provider Research (Phase 0, continued)

All facts were retrieved 2026-11-29 from the vendors' own pages unless marked **UNVERIFIED**. **No provider is selected.** Selection waits for the benchmark in §4.

## 1. Capability comparison

| | Azure AI Speech: Pronunciation Assessment | SpeechAce | Google Cloud Speech-to-Text | OpenAI speech (hosted) | Whisper (open source) | Forced alignment (MFA, WhisperX) | Acoustic analysis (Praat/Parselmouth) |
|---|---|---|---|---|---|---|---|
| What it gives | Accuracy, fluency, completeness, prosody scores; word, syllable and phoneme levels; miscues (omission/insertion/mispronunciation) | Word/sentence pronunciation, phoneme and syllable feedback, lexical stress (Basic); fluency, pausing, rate, intonation (Pro); vocabulary, grammar, coherence, relevance, "IELTS/CEFR/PTE/TOEIC speaking scores" (Premium) | Transcription, word timestamps, confidence | Transcription | Transcription (verbatim prompting possible), timestamps via faster-whisper/WhisperX | Phone/word timings vs reference text | Pitch, intensity, pauses (for prosody features we compute) |
| Pronunciation scoring | ✓ | ✓ | ✗ | ✗ | ✗ | ✗ (we'd compute GOP-like scores) | ✗ |
| Phoneme names (IPA) | **en-US only** | ✓ (supported languages) | ✗ | ✗ | ✗ | Phone labels | — |
| Spoken-phoneme NBest (what was said) | **en-US only** | UNVERIFIED | ✗ | ✗ | ✗ | — | — |
| Prosody | **en-US only** | Pro tier: intonation, pausing | ✗ | ✗ | ✗ | — | features only |
| Locales relevant to PTE | PA supports **en-US, en-GB, en-AU**, en-CA, en-IN (33 locales total) | **English US, UK** only. **No Australian English.** | Many | UNVERIFIED | Multilingual | English models available | language-agnostic |
| Audio length limits | >30 s needs continuous mode; **miscue not supported in continuous mode** | 30 s (Basic), 45 s (Pro), 2 min (Premium) | per API | UNVERIFIED | none (self-hosted) | none | none |
| SDK / integration | Python SDK `azure-cognitiveservices-speech` 1.53.1 (proprietary licence); not available for Dart, so server-side | REST API | Python `google-cloud-speech` 2.41.0 (Apache-2.0) | REST | `openai-whisper` (MIT), `faster-whisper` 1.2.1 (MIT) | MFA 3.4.5 (MIT), WhisperX 3.8.6 (BSD-2) | `praat-parselmouth` 0.4.7 (**GPL-3.0**: fine for server use; review before distributing) |
| Content assessment | **Retired** from Speech SDK ≥1.46 (Microsoft suggests an LLM) | Premium: relevance/task achievement | ✗ | — | ✗ | ✗ | ✗ |
| Vendor accuracy claims | — | "0.9 Pearson correlation", "within 0.68 IELTS points" (**vendor claims, unverified**) | — | — | — | — | — |

**Key implications:**
1. Only Azure covers **Australian English** pronunciation assessment, and only at word/syllable/phoneme-*score* level. Phoneme-name diagnostics ("you said /s/ for /θ/") are **en-US only** on Azure.
2. SpeechAce markets PTE-rubric scores. We must **not** relabel them as Pearson scores. They'd be one feature among others.
3. RTS (40 s) and SGD (2 min) exceed Azure's 30 s single-shot limit. They need continuous mode, which loses miscue detection. That's acceptable for free-speech tasks, which use an ASR-derived reference anyway.

## 2. Pricing and free allowances

| Provider | Free | Paid | Status |
|----------|------|------|--------|
| Azure Speech | **F0: 5 audio hours/month** speech-to-text (Standard + Custom shared). Pronunciation assessment is billed like speech-to-text per Microsoft docs. Prosody is listed as a separate line item. | Per-hour rates render client-side on the pricing page; **not captured: UNVERIFIED** | Check the Azure calculator before any paid use |
| SpeechAce | Free trial on every plan | Basic **$40/mo** (5,000 15-s requests, then $0.008/15 s); Pro **$80/mo** (10,000 requests); Premium **$125/mo** (10,000 requests; $0.0125/15 s; writing $0.048/100 words) | Verified from the plans page |
| Google STT | V1: **first 60 min/month free**, then **$0.016/min** (standard, first 500k min) | V2 standard $0.016/min (no free tier listed) | Verified |
| OpenAI transcription | — | **UNVERIFIED** (pricing page not reachable from this environment) | Verify before benchmark |
| Whisper / MFA / Parselmouth | Free, open source | Compute only | Licences verified (PyPI) |

**Personal-use volume estimate:** about 30 speaking answers/day × 30 s average is 15 min/day, or ~7.5 h/month. That's **above** Azure F0's 5 h. Options: practise under 5 h (~600 answers/month), or pay for ~2.5 h at the (unverified) standard rate.

## 3. Privacy and retention (what to verify before sending real audio)

| Provider | What we know | To verify |
|----------|--------------|-----------|
| Azure | Real-time recognition; logging is opt-in per Microsoft docs (UNVERIFIED for this session) | Data logging defaults; region choice |
| SpeechAce | API accepts audio; retention not stated on the plans page | Ask vendor; DPA |
| Google | Data logging is an opt-in program (UNVERIFIED) | Settings |
| OpenAI | UNVERIFIED | API data-use policy |
| Self-hosted Whisper/MFA | Audio never leaves our server | — |

For personal use, sending your own voice to a vendor is your own decision. Before storing other users' audio, a DPIA and vendor DPAs are required (commercial roadmap).

## 4. Benchmark plan (before any paid commitment)

**Goal:** decide which pipeline gives *trustworthy* pronunciation and fluency feedback for **your** voice and target variety. This is small enough to run on free tiers.

**Dataset** (≈ 1–2 hours of audio, ~€0):
- Your own recordings: 30 RA, 30 RS, 10 DI, 10 RL, 10 ASQ, recorded with the app's recorder (16 kHz mono WAV). Read two passages twice: once carefully, once with deliberate errors (known substitutions/omissions) as ground truth.
- **speechocean762** (CC BY 4.0, phone- and word-level human scores; Mandarin L1 speakers) for an objective accuracy check. Licence to re-verify at download.
- Optionally 2–3 friends with different first languages (with written consent).

**Pipelines:**
- **P1** Azure PA (en-US vs en-GB vs en-AU locale);
- **P2** faster-whisper ASR + MFA alignment + our fluency features;
- **P3** SpeechAce (trial);
- **P4** hybrid (Whisper content + Azure pronunciation + our fluency).

**Metrics:**
- Miscue precision/recall on the deliberate-error recordings.
- Phoneme-error *precision* (we must not invent errors; target ≥ 0.8).
- Correlation with speechocean762 human scores.
- Consistency (same passage twice → score difference).
- Latency (p50/p95 for 15 s and 40 s), and cost per answer.

**Effort:** 3–4 d of engineering plus ~2 h of your recording time. **Cost:** €0 within free tiers/trials (Azure F0, SpeechAce trial, Google 60 min, open source).

**Decision rule:** best phoneme precision with acceptable latency (< 10 s for 40 s audio) for your target variety; cost as tie-break.
