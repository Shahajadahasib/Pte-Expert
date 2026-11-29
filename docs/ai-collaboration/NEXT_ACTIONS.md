# Next Actions

## Owner (needed now)
1. **Review Phase 1.5** (CURRENT_STATUS.md) and approve or reject **D-17** (personal release builds).
2. **On the Mac, before `git pull`:** discard the Xcode project edits made during setup, because signing now lives in a local override file:
   ```
   git checkout -- apps/pte_app/ios/Runner.xcodeproj/project.pbxproj
   git pull
   cp apps/pte_app/ios/Flutter/LocalOverrides.xcconfig.example apps/pte_app/ios/Flutter/LocalOverrides.xcconfig
   ```
   Then edit `LocalOverrides.xcconfig`: set `PTE_BUNDLE_ID = com.hasib.pteexpert` and your `DEVELOPMENT_TEAM`.
3. Re-run on iPhone: `flutter run --release -d Hasib` (offline sample bank) and check the new Re-order, Fill in the Blanks and practice list.
   - Personal build talking to the Mac backend (after Review 1 R4): mint a token with `backend/scripts/mint_dev_token.py`, then
     `flutter run --release -d Hasib -t lib/main_personal.dart --dart-define=PTE_BUILD_PURPOSE=personal --dart-define=PTE_API_URL=http://<mac-ip>:8000 --dart-define=PTE_DEV_TOKEN=<token>`
   - Before any distribution: `python3 tool/check_built_ios_app.py build/ios/iphoneos/Runner.app` on a store build.
4. Optional: paste a ChatGPT review into `CHATGPT_REVIEW.md`.

## Waiting for
- ChatGPT re-review of the Review 1 corrections (`CLAUDE_RESPONSE.md`).
- Owner approval of D-17/D-17a, D-18, D-19 and FT2.

## Proposed next (needs approval; nothing started)
1. FT2: audio infrastructure + Listening practice (docs 15, 16)
2. FT3: speaking practice (record/replay)
3. FT4: question bank milestone 1 (110 items, owner review)
4. LLM benchmark (doc 20): needs approval + API key (~$6)
5. Speech benchmark (doc 17 §4): free tiers; ~2 h of owner recordings
