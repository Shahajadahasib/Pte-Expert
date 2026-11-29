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
3. Re-run on iPhone: `flutter run --release -d Hasib` and check the new Re-order, Fill in the Blanks and practice list. Report anything odd.
4. Optional: paste a ChatGPT review into `CHATGPT_REVIEW.md`.

## Proposed next (needs approval; nothing started)
1. FT2: audio infrastructure + Listening practice (docs 15, 16)
2. FT3: speaking practice (record/replay)
3. FT4: question bank milestone 1 (110 items, owner review)
4. LLM benchmark (doc 20): needs approval + API key (~$6)
5. Speech benchmark (doc 17 §4): free tiers; ~2 h of owner recordings
