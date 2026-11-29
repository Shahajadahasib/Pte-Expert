# Test Evidence (summary)

Raw outputs are never edited after capture. Each capture lives in its own folder.

| Date | Commit | pte_core | pte_app | backend | Static analysis | Other | Raw output |
|------|--------|----------|---------|---------|-----------------|-------|-----------|
| 2026-11-29 (Review 1 corrections) | see CURRENT_STATUS | **195 passed** | **53 passed** | **135 passed** | clean | release_config ✓, built-app checker self-test ✓ | `docs/test-evidence/2026-11-29-review1/` |
| 2026-11-29 (Phase 1.5) | 65afdf4 | **195 passed** | **46 passed** | **127 passed** | clean (dart, flutter, ruff) | release_config check passed | `docs/test-evidence/2026-11-29-phase1.5/` |
| 2026-11-29 (audit) | d292791 | 140 passed | 25 passed | 96 passed | clean | — | `docs/test-evidence/*.txt` |

Environment: Linux x86_64, Flutter 3.41.6 / Dart 3.11.4, Python 3.13, PostgreSQL 16.15.

## GitHub Actions
| Run | Commit | Result | Notes |
|-----|--------|--------|-------|
| #10 | b7e7c45 | failure | First Android build ever: android/ Gradle files from Flutter 3.50.1 don't compile on 3.41.6 |
| #11 | 0c6af09 | failure | Same Android cause (pre-fix); all other jobs green |
| #12 | 9095c4e | **success** | Android debug APK builds after regenerating Gradle files with 3.41.6 |
| #13 | 84c4e31 | **success** | All 5 jobs |
| #14 | f3bc6d4 | **success** | |
| #15 | 65afdf4 | **success** | all 5 jobs |
| #16 | 983eacc | **success** | all 5 jobs |
| #17 | 3330698 (review doc) | **success** | all 5 jobs |
| #18 | 1bd0e5a (Review 1 corrections) | queued at writing | check before re-review |

## Still untested
- Running on an Android device or emulator (only the CI build is verified).
- iOS build of the new configuration on the owner's Mac (no Mac in CI).
- Accessibility audit; load; OIDC with a real provider.
