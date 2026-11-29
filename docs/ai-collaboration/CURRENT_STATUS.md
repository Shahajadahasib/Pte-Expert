# Current Status

_Updated by Claude at each milestone. Newest entry first._

## 2026-11-29: Review 1 corrections pushed (awaiting ChatGPT re-review and owner approval)

- Responds to ChatGPT Review 1 (commit `3330698`) in commit **`1bd0e5a`**. Details: `CLAUDE_RESPONSE.md`. CI: #17 ✓; #18 (1bd0e5a) queued at writing.
- **Tests:** pte_core 195 ✓ · pte_app 53 ✓ · backend 135 ✓ · release-config check ✓ · built-app checker self-test ✓ (raw: `docs/test-evidence/2026-11-29-review1/`)
- **Changed files:**
  - app: `lib/widgets/items/blanks_view.dart`, `item_view.dart`, `lib/features/exam/exam_screen.dart`, `lib/config/build_config.dart`, `lib/app/app.dart`, **new** `lib/main_personal.dart`, tests `review1_regressions_test.dart`, `build_config_test.dart`
  - backend: `app/modules/exam.py`, `content.py`, `app/scoring/dispatch.py`, `app/auth.py`, `app/models.py`, **new** migration `0003`, `scripts/mint_dev_token.py`, `seed_sample_bank.py`, tests `test_review1.py`, `conftest.py`
  - tooling: `tool/check_release_config.py`, **new** `tool/check_built_ios_app.py`, `.github/workflows/ci.yml`
- **Not started:** FT2 and any paid service (per owner instruction).


## 2026-11-29: Phase 1.5 foundation corrections implemented (awaiting owner review)

- **Repository:** https://github.com/Shahajadahasib/Pte-Expert · **Branch:** `claude/pte-platform-architecture-r8h7k5`
- **Code commits:** b7e7c45 → 0c6af09 → 9095c4e → 84c4e31 → f3bc6d4 → 65afdf4
- **Tests at 65afdf4:** pte_core 195 ✓ · pte_app 46 ✓ · backend 127 ✓ · release-config check ✓ (raw: `docs/test-evidence/2026-11-29-phase1.5/`)
- **CI:** runs #12, #13, #14 green (5 jobs incl. Android APK build). #15 (65afdf4) was in progress at writing; this docs commit triggers another full run.

### Changed (by task)
| # | What changed | Main files |
|---|--------------|-----------|
| 1–2 | Store-safe iOS Info.plist; Debug uses Info-LocalNetwork.plist; Release/Profile choose via `$(PTE_RELEASE_INFOPLIST)`; bundle id/team via git-ignored `LocalOverrides.xcconfig`; Android INTERNET (release) + cleartext only in debug; `BuildConfig` refuses dev token / http in release unless `PTE_BUILD_PURPOSE=personal`; `tool/check_release_config.py` in CI | `apps/pte_app/ios/**`, `android/app/src/**`, `lib/config/build_config.dart`, `tool/` |
| 3 | Question timers SWT 10 / WE 20 / SST 10 min in Dart and Python engines; 5 s submit grace (D-18); silence rule only ASQ/RA/RS/DI/RL; RA per-item windows; shared `exam_timing.json`; migration 0002; draft auto-submit at expiry; custom-timing note | `pte_core/lib/src/exam/*`, `backend/app/modules/exam*.py`, `migrations/versions/0002_*` |
| 4–5 | Idempotency keys replay only identical requests (409 otherwise); scoring at submission, report read-only; `scoring_status` per item | `backend/app/modules/content.py`, `exam.py` |
| 6 | WFD order-sensitive + insensitive (D-08); empty-answer vectors for all objective types; no-penalty property tests; task-catalogue parity vector | `objective.dart/.py`, `test/vectors/*.json` |
| 7 | Two-panel Re-order; drag-and-drop Reading FIB with tap alternative | `widgets/items/reorder_view.dart`, `blanks_view.dart` |
| 8 | Writing "Form check only" banner + trait list; grouped practice list (22 + PI) with honest status; exam report "needs AI scoring" | `features/teacher/*`, `features/exam/*` |
| 9 | Android Gradle files regenerated for Flutter 3.41.6 (were 3.50.1) | `apps/pte_app/android/*.kts`, wrapper |

### Found and fixed along the way
- Migration 0001 never created the `item.current_version_id` foreign key (Alembic skips `use_alter` FKs in `create_table`). Fixed in 0002.
- The Android project couldn't build on the pinned Flutter version. Found by the new CI job; fixed.
- An older test asserted the buggy idempotency behaviour; corrected.

### Not verified / open
- iOS build of the new xcconfig/plist setup on the owner's Mac (CI has no macOS job).
- Android app running on a device (only the CI build is verified).
- D-17 needs owner approval.
- Remaining debt: TD-12, 14–24, 26–33 (docs/10).
