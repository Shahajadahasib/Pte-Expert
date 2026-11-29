# Technical Decision Log

Format: ID · date · decision · status · rationale · alternatives · consequences.

| ID | Date | Decision | Status | Rationale | Alternatives considered | Consequences |
|----|------|----------|--------|-----------|-------------------------|--------------|
| D-01 | 2026-11-28 | Flutter client (instead of the proposed Next.js) | Accepted (owner) | Owner's expertise; native iOS/Android; one codebase | Next.js, React Native | Weak SEO; marketing site separate |
| D-02 | 2026-11-28 | Python FastAPI modular monolith + PostgreSQL | Accepted (owner, 2026-11-29) | ML/speech ecosystem; no premature microservices | Dart backend, Node, Firebase | Two languages; scoring rules duplicated |
| D-03 | 2026-11-28 | Duplicate deterministic scoring (Dart + Python) guarded by shared JSON vectors | Accepted | Offline Teacher feedback + server authority | Server-only scoring | Must extend vectors with every rule (TD-12/13) |
| D-04 | 2026-11-28 | No 10–90 conversion until a validated calibration exists | Accepted | Pearson publishes no conversion; avoid misleading claims | Heuristic mapping | Reports show raw points only |
| D-05 | 2026-11-28 | Server-authoritative exam timing; deterministic idempotency keys | Accepted | Integrity + safe retries | Client timing | Needs the server for real mocks (local engine kept for offline) |
| D-06 | 2026-11-29 | Pin Flutter 3.41.6 (owner's toolchain); audio packages pinned to compatible versions (`record` 6.2.1) | Accepted; **upgrade decision pending** | Avoid a multi-GB upgrade over a hotspot | Upgrade to ≥3.44 for `record` 7.x | Revisit when on Wi-Fi |
| D-07 | 2026-11-29 | Exam audio interruption policy: interrupted playback is not replayed in exam mode [ASSUMPTION AU1] | **Proposed** | Pearson silent; strict interpretation is safer for realism | Allow one replay | Needs owner approval |
| D-08 | 2026-11-29 | WFD scoring order-insensitive [ASSUMPTION S1] + order-sensitive diagnostic | **Proposed** | Pearson publishes per-word points but not the matching rule | Order-sensitive (LCS) | Both shown in Teacher Mode |
| D-09 | 2026-11-29 | 3 s silence auto-stop only for ASQ, RA, RS, DI, RL (as Pearson states) | **Proposed** (correction) | Current code applies it to all speaking types | Universal rule | Phase 1.5 change |
| D-10 | 2026-11-29 | Audio stack: just_audio + record + audio_session + permission_handler + path_provider | **Proposed** | See doc 15 §1 | audioplayers, flutter_sound | Windows needs an extra package |
| D-11 | 2026-11-29 | Local file storage behind a `BlobStore` abstraction for personal use | **Proposed** | No paid services needed now | S3/R2 immediately | Backups are manual |
| D-12 | 2026-11-29 | 16 kHz mono PCM WAV for recordings | **Proposed** | Scoring fidelity; provider compatibility (to verify in the benchmark) | AAC/Opus | ~32 KB/s uploads |
| D-13 | 2026-11-29 | No speech provider selected until the benchmark (doc 17 §4) | Accepted | Evidence before commitment | Pick Azure now | ~1 week before speaking scoring |
| D-14 | 2026-11-29 | iOS dev network permissions Debug-only; team ID and bundle overrides in a git-ignored xcconfig | **Proposed** | Security (TD-02), repo consistency (TD-11) | Commit owner values | Owner keeps a local override file |
