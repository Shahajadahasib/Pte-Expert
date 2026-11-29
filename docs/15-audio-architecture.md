# 15: Reusable Audio Architecture (proposal, awaiting approval)

Serves Listening (playback) and Speaking (recording) through one set of services, so no question screen talks to a plugin directly.

## 1. Package evaluation (pub.dev data retrieved 2026-11-29)

Constraint: the owner's toolchain is **Flutter 3.41.6 / Dart 3.11.4**. Versions listed are the newest compatible with it.

| Purpose | Package | Newest compatible | Latest overall | Publisher | Licence | Platforms (pub.dev tags) | Notes |
|---------|---------|-------------------|----------------|-----------|---------|-------------------------|-------|
| Playback | **just_audio** | 0.10.6 | 0.10.6 (2026-06-29) | ryanheise.com (verified) | MIT/Apache | android, ios, macos, web | Mature; preloading via `setUrl/setFilePath`; caching via `LockCachingAudioSource` (marked experimental by the author, so we'll use our own file cache instead); position/processing-state streams. **No Windows** without the extra `just_audio_windows` package (0.2.4). |
| Playback (alt.) | audioplayers | **6.7.1** (6.8.1 needs Flutter ≥3.44) | 6.8.1 | blue-fire.xyz | MIT | android, ios, windows, linux, macos, web | Simpler API, broader desktop. Weaker preloading and progress control. |
| Recording | **record** | **6.2.1** (7.x needs Dart ≥3.12 / Flutter ≥3.44) | 7.2.0 (2026-11-11) | cow-level.ovh (verified) | BSD-3 | android, ios, windows, linux, macos, web | Encoders incl. WAV/PCM16 and AAC; amplitude stream for level meters; configurable sample rate and channels (per package docs, to be confirmed in the spike) |
| Recording (alt.) | flutter_sound | 9.30.0 (2025-11-27) | same | tau | **MPL-2.0** | all | Heavier, copyleft-weak licence; less active |
| Audio session | **audio_session** | 0.2.4 | 0.2.4 | ryanheise.com | MIT | android, ios, macos, web | Configures the iOS AVAudioSession category (play-and-record), interruptions (calls), ducking |
| Permissions | **permission_handler** | 13.0.2 | 13.0.2 | baseflow.com (verified) | MIT | android, ios, windows, web | Mic permission status/request; on web the browser prompts itself |
| Files | **path_provider** | 2.1.6 | 2.1.6 | flutter.dev | BSD-3 | android, ios, macos, windows, linux | App support/cache dirs (not web: use IndexedDB/in-memory on web) |
| Lifecycle | Flutter `AppLifecycleListener` (SDK) | — | — | — | — | all | Pause/stop recording on background; no package needed |

### Recommendation
**just_audio + record (6.2.1) + audio_session + permission_handler + path_provider.**
- Reasons: the best playback control (preload, progress, completion events), widely used and maintained, permissive licences, and all compatible with 3.41.6.
- `record` is pinned to `^6.2.1` until the Flutter upgrade (decision D-06). Its 7.x requires Flutter 3.44.
- Windows playback would need `just_audio_windows`. Windows is not in scope for the personal MVP.

**Desktop/Windows/Spyder note:** this is a Flutter app; Spyder (a Python IDE) is irrelevant to it. Desktop targets aren't configured. Adding macOS is low effort if wanted.

## 2. Client architecture (Flutter)

```
lib/audio/
  audio_asset.dart          AudioAssetRef {id, url|path, durationMs, sha256, mime}
  audio_cache.dart          downloads + verifies sha256 into app cache; LRU size cap
  playback_service.dart     single global player: preload(), play(policy), stop(); streams: state, position, completed
  playback_policy.dart      ExamOncePolicy (no replay, no seek, autoplay after countdown) | PracticePolicy (replay, seek, speed)
  recording_service.dart    permission, mic test, level stream, start/stop, max duration, file persistence
  recording_policy.dart     ExamRecordingPolicy (single take, auto-start after beep, auto-stop at window end, silence rule only where Pearson states it) | PracticeRecordingPolicy (retakes, playback, compare)
  audio_quality.dart        post-take checks: duration, peak (clipping), RMS (too quiet), leading/trailing silence
  upload_queue.dart         persistent outbox: pre-signed PUT, idempotency key, checksum, retry/backoff
```

### Playback requirements → design
| Requirement | Design |
|-------------|--------|
| Local + remote | `AudioAssetRef` resolves to a cached file (mobile) or URL (web) |
| Preloading | `PlaybackService.preload(next)` while the current item is shown. Exam Mode won't start an item's countdown until its audio is cached. |
| One-play restriction | `ExamOncePolicy`: no play/seek controls rendered; plays exactly once; a restart after an interruption is governed by **[ASSUMPTION AU1]** (below) |
| Auto-play + countdown | Policy carries `preAudioPause` from the task spec (e.g. 7 s MCMA, 3 s RL look); the timeline drives it |
| Progress / completion | Position and processing-state streams; `completed` event advances the `SpeakingTimeline` / listening item |
| Errors | Typed: `AssetUnavailable`, `DecodeFailed`, `NetworkLost`. In exam: pause the item clock *only* if the server agrees (policy decision D-07); otherwise show "Audio failed" and log the incident. |
| Practice retry | `PracticePolicy` allows replay, scrubbing, 0.75×/1× speed |
| Caching | sha256-verified file cache, size-capped (default 200 MB), pre-fetched for a whole mock before it starts |
| Network interruption | Exam: the full form's audio is pre-downloaded before Start, so no mid-exam streaming. Practice: stream with fallback to download. |
| No overlap | Single player instance; `play()` stops anything playing; the recorder refuses to start while playback is active (iOS session category switch handled by audio_session) |

**[ASSUMPTION AU1]** Pearson doesn't document what happens if audio is interrupted in the test centre (it's a controlled environment). In our exam simulator, an OS interruption (e.g. a phone call) **voids the remaining playback for that item**, which is the strict interpretation. Practice Mode allows replay.

### Recording requirements → design
| Requirement | Design |
|-------------|--------|
| Permissions | Request on the first speaking item or in a pre-exam mic check; a denied state shows a settings deep link |
| Mic test | Pre-exam "say a sentence" check: level meter + playback, plus quality checks (below) |
| Level monitoring | `record` amplitude stream at ~10 Hz → meter widget |
| Auto start/stop | Driven by `SpeakingTimeline` (prep → beep → record → stop at window end) |
| Silence stop | **Only for RA/RS/DI/RL/ASQ** (Pearson-stated, 3 s). Voice-activity detection: RMS threshold calibrated in the mic test; thresholds are [EXPERIMENTAL]. No universal rule. |
| Prep / response durations | From task spec or item data (RA per item) |
| Format | **16 kHz mono 16-bit PCM WAV** for scoring fidelity. Upload size ~32 KB/s: 40 s ≈ 1.3 MB; 2 min ≈ 3.8 MB. **Assumption to verify:** the providers we benchmark accept 16 kHz mono PCM (Azure docs list WAV/PCM; verify each in the spike). Optional AAC copy for playback only. |
| Persistence | Written to app support dir with an atomic rename on completion; a journal entry (`attempt, seq, path, sha256, state`) |
| Upload | Pre-signed URL or direct multipart to our API (personal mode); idempotency key `attempt-seq-take`; server verifies sha256, size, duration and the WAV header |
| Recovery | If the app is killed mid-recording, the partial file (WAV header possibly incomplete) is repaired if > 1 s, else discarded. Exam: the item is marked "recording interrupted" and the server decides (attempt rules). |
| Teacher Mode playback | `PracticeRecordingPolicy` keeps takes; playback and A/B compare with the model audio |
| Single take in exam | `ExamRecordingPolicy.maxTakes = 1`; the server rejects a second upload for the same (attempt, seq) |

### Audio quality checks (post-take, on device; reported, not scored)
| Check | Method | Threshold |
|-------|--------|-----------|
| Too quiet | RMS dBFS over voiced frames | < −35 dBFS [EXPERIMENTAL] |
| Clipping | % of samples at ≥ 0.99 full scale | > 0.1 % [EXPERIMENTAL] |
| Background noise | Noise floor from the first 300 ms before the beep | > −45 dBFS [EXPERIMENTAL] |
| Duration | vs window | < 1 s voiced → "no speech detected" |
| Sample rate / channels | Header check | must equal 16 kHz mono |
| Device compatibility | Manual test matrix (iPhone 16 Pro Max; one Android; Chrome desktop; Safari) | — |

Thresholds are calibrated in Phase 0 benchmarking.

## 3. Backend audio architecture

```
app/storage/
  base.py        class BlobStore(Protocol): put(key, stream, sha256) / get_url(key, ttl) / delete(key) / exists(key)
  local.py       LocalFileStore(root=PTE_STORAGE_DIR)  # personal use, no paid service
  s3.py          S3CompatibleStore(endpoint, bucket)   # later: AWS S3 or Cloudflare R2 (same API)
```

- **Tables** (migration 0002):
  - `audio_asset(id, kind[prompt|response|model], storage_key, mime, sample_rate, channels, duration_ms, size_bytes, sha256, owner_user_id NULL, item_version_id NULL, licence_id NULL, created_at)`;
  - `response_audio(response_id, audio_asset_id, take_no, quality JSONB)`.
- **Endpoints:**
  - `POST /v1/audio/uploads` → `{upload_id, put_url|direct}`; `PUT /v1/audio/uploads/{id}` (direct mode for local storage);
  - `POST /v1/audio/uploads/{id}/complete {sha256}`;
  - `GET /v1/audio/{asset_id}` → short-lived signed URL (or streamed for local).
- **Idempotency:** `upload_id` is derived from `(user, attempt, seq, take)`. A repeat `complete` with the same sha256 returns the same asset; a different hash returns 409.
- **Validation:**
  - size ≤ 10 MB;
  - MIME sniff (RIFF/WAVE or ADTS/MP4 header);
  - sample rate and channels parsed from the header;
  - duration ≤ the item window + 2 s;
  - sha256 match.
  - Reject otherwise.
- **Access control:** response audio is readable only by its owner (and future teacher roles). Prompt audio is readable by any authenticated user, but **exam prompt audio is served only for the current item** of an active attempt (prevents pre-listening).
- **AI integration seam:** `score_speaking(response_id)` job (Celery later; a synchronous in-process call is acceptable for personal use) → provider adapter (`SpeechAssessor` protocol). Raw provider JSON is stored as a `score_artifact`.
- **Personal use without paid services:** `LocalFileStore` on the Mac (or the same machine as the API). There's no cloud bill. Backups are the owner's responsibility. The switch to S3/R2 is config only.

## 4. Effort
| Part | Effort |
|------|--------|
| Client audio services + policies + quality checks | 4–5 d |
| Mic check UI + level meter | 1 d |
| Backend storage abstraction + upload/serve + migration | 2–3 d |
| Tests (unit with fake players/recorders; API; manual device matrix) | 2 d |
| **Total** | **≈ 9–11 d** |

## 5. Risks
- iOS audio session category switching between playback and recording (handled by audio_session; must be tested on the device).
- Web: no file system, and Safari recording formats differ. Web stays practice-only for speaking until tested.
- `record` 7.x needs a Flutter upgrade. Pinning 6.2.1 is fine, but plan the upgrade (D-06).
