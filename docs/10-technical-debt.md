# 10: Code Quality and Technical Debt (Audit §8, 2026-11-29)

Method:
- Full-repository search: TODO/FIXME/HACK (none found), random-number APIs (none), and vendor/AI calls (none; the only vendor-name match is a comment).
- Manual review of every source file listed in docs/09 §4.
- Dependency review of `pubspec.yaml` and `pyproject.toml`.

Effort is given in focused developer-days (d) and is an estimate.

## Summary by priority

| Priority | Count |
|----------|-------|
| Critical | 2 |
| High | 9 |
| Medium | 13 |
| Low | 9 |

**Critical** means it would produce wrong exam behaviour or a security exposure in normal use of the next phase.

## Register

| ID | Pri | Category | Issue | Evidence (file) | Recommended solution | Effort |
|----|-----|----------|-------|-----------------|----------------------|--------|
| TD-01 | **Critical** | Incorrect behaviour | **No per-item timers** for SWT (10 min), WE (20 min) and SST (10 min). Only section clocks exist. A full mock would let a student spend Part 1's whole allowance on one essay. | `pte_core/lib/src/exam/exam_session.dart`, `backend/app/modules/exam_engine.py` | Add item-level deadlines to both engines; the server stays authoritative; shared timing vectors (doc 14 §A) | 2–3 d |
| TD-02 | **Critical** | Security / config | **Dev-only iOS network exceptions ship in every build.** `NSAllowsLocalNetworking` and `NSLocalNetworkUsageDescription` are in the single `Info.plist`, so release builds get them too. Also, `PTE_DEV_TOKEN` is compiled into any build that defines it. | `apps/pte_app/ios/Runner/Info.plist:72-78`, `apps/pte_app/lib/app/app.dart` | Debug-only plist entries (separate Info-Debug.plist via build settings); refuse `PTE_DEV_TOKEN` in release builds (`kReleaseMode` assert) | 0.5 d |
| TD-03 | High | Placeholder | Mini-mock section times are invented demo values (10 min / 12 min), and the UI doesn't say so | `apps/pte_app/lib/features/exam/exam_gateway.dart:264-265`, `backend/scripts/seed_sample_bank.py:83` | Label as "custom practice timing" in the UI and data; keep real timings for full mocks | 0.5 d |
| TD-04 | High | Missing test | The 501 "needs AI scoring" path (`NotScorableHere`) has no test | `backend/app/scoring/dispatch.py`, `modules/content.py` | API test for a speaking/SST practice submission → 501, and for exam report → item reported unscored | 0.25 d |
| TD-05 | High | Bug | **Practice idempotency key isn't scoped to the item.** Reusing a key on a different item returns the *other* item's earlier score. | `backend/app/modules/content.py` (practice_response conflict branch) | Unique (user, key) is fine, but on conflict verify the same item_version and payload hash, else 409 | 0.25 d |
| TD-06 | High | Bug risk | Exam answer idempotency looks up a prior response by (user, key) without checking attempt and seq. A mismatched replay returns 200 without storing. | `backend/app/modules/exam.py` (`answer`) | Match attempt_id and seq; 409 on mismatch | 0.25 d |
| TD-07 | High | Design smell | `GET /exam-attempts/{id}/report` **mutates state** (scores the attempt on first read) | `backend/app/modules/exam.py` (`report` → `_score_attempt`) | Score on submit (sync for objective, queued for AI); GET is read-only | 0.5 d |
| TD-08 | High | UI fidelity | Re-order is a single list (the real test uses source/target panels). Reading FIB uses dropdowns instead of drag-and-drop. | `widgets/items/reorder_view.dart`, `blanks_view.dart` | Doc 14 §C | 2 d |
| TD-09 | High | Misleading UX | Writing "Form 1/1" can be read as a quality score | `features/teacher/feedback_panel.dart` | Prominent "Form check only, not a writing score" banner; traits shown as "not assessed" | 0.25 d |
| TD-10 | High | Missing capability | No Android build verified; no device integration tests | — | Build an APK in CI; manual run on a device or emulator | 0.5 d |
| TD-11 | High | Repo consistency | Owner's Xcode changes (bundle ID `com.hasib.pteexpert`, team, Local Network capability) exist only on the owner's Mac | `ios/Runner.xcodeproj/project.pbxproj` | Commit bundle ID as config; never commit the team ID; use an xcconfig override (doc 14 §D) | 0.25 d |
| TD-12 | Medium | Duplication (intentional) | Scoring rules exist twice (Dart + Python) | `pte_core/lib/src/scoring/*`, `backend/app/scoring/*` | Keep (offline Teacher Mode); **already guarded by shared JSON vectors**; extend vectors to every new rule | ongoing |
| TD-13 | Medium | Duplication (unguarded) | Task catalogue duplicated: `task_specs.dart` vs `spec.py` (names, sections, order) with **no shared vector** | `pte_core/.../task_specs.dart`, `backend/app/spec.py` | Generate `spec.json` from Dart and assert equality in the Python tests | 0.5 d |
| TD-14 | Medium | Hardcoded | `version: 1` hardcoded for API items; report items built with empty content | `content/api_content_repository.dart`, `features/exam/api_exam_gateway.dart` | Return version from the API; dedicated report-row model instead of a fake `Item` | 0.5 d |
| TD-15 | Medium | Workaround | Local report computes max points by scoring an empty response (`_emptyMax`) | `features/exam/exam_gateway.dart` | Add `maxPoints(item)` to the scorer | 0.25 d |
| TD-16 | Medium | Error handling | Broad `on Object` catches in 6 places; practice list shows raw exception text | `exam_screen.dart`, `exam_intro_screen.dart`, `exam_store.dart`, `api_exam_gateway.dart`, `exam_gateway.dart`, `practice_list_screen.dart` | Typed errors (network / auth / rule) with friendly messages; log details | 1 d |
| TD-17 | Medium | Offline | An exam answer that fails to upload is kept only as a draft; the user must tap Next again. No outbox queue. | `features/exam/exam_screen.dart` | Persistent outbox with retry and backoff (also needed for audio uploads) | 1 d |
| TD-18 | Medium | Performance / scalability | N+1 queries in exam report and forms list; practice items unpaginated | `backend/app/modules/exam.py`, `content.py` | Joins plus cursor pagination | 0.5 d |
| TD-19 | Medium | Security | No rate limiting; no request size limits beyond defaults; no audit log | backend | Rate limiter middleware (per user and route); body size limits; structured audit log | 1 d |
| TD-20 | Medium | Privacy | No account deletion or export; no retention jobs | backend | Required before storing any recordings from others; for personal use, document the risk | 1.5 d |
| TD-21 | Medium | Auth | App has no login. Dev tokens are minted manually. | `app/app.dart` | Choose an identity provider (decision pending) | 1–2 d |
| TD-22 | Medium | i18n | Language settings stored but not applied; English-only UI | `app/settings.dart` | Flutter `gen-l10n` skeleton; hide untranslated languages | 1 d |
| TD-23 | Medium | Test gap | No widget tests for the Re-order drag, Blanks dropdown selection, or Settings screen | `apps/pte_app/test` | Add | 0.5 d |
| TD-24 | Medium | Stale doc text | docs/01 still marks prompt-length mapping as page-order inferred. It's now verified by headers for MCMA, FIB, HIW and WFD (doc 16). | docs/01 | Update in Phase 1.5 | 0.1 d |
| TD-25 | Low | Housekeeping | `.idea/`, `*.iml`, `.flutter-plugins-dependencies`, `.pytest_cache`, `.ruff_cache` not ignored (none committed) | `.gitignore` | Add patterns | 0.1 d |
| TD-26 | Low | Dependencies | `httpx` used by the seed script but declared only as a dev dependency | `backend/pyproject.toml` | Acceptable (dev tool); document | 0 |
| TD-27 | Low | Dependencies | All declared dependencies are used (http, shared_preferences, pte_core; fastapi, uvicorn, sqlalchemy, psycopg, alembic, pydantic-settings, pyjwt). No unused packages found. | — | — | — |
| TD-28 | Low | State mgmt | Manual `setState` plus service passing. Fine now; will strain at ~20 screens. | app | Revisit at the dashboard phase (Riverpod or similar), with a written decision | — |
| TD-29 | Low | Design | No design system: default Material 3, no dark mode | app | Doc 19 | 3 d |
| TD-30 | Low | Accessibility | No semantics or contrast audit | app | Doc 19 §Accessibility | 1 d |
| TD-31 | Low | Generated file | `migrations/README` (alembic default) alongside `README.md` | backend/migrations | Remove default | 0 |
| TD-32 | Low | Config | Dev CORS origins via env (correct); no HTTPS/HSTS guidance yet | backend | Deployment doc | 0.25 d |
| TD-33 | Low | Docs | docs/09 earlier said CI had "never executed". **Wrong:** 7 GitHub Actions runs, all green. Corrected in docs/09 and 11. | docs/09 | Done in this revision | — |

## Security review summary

No known exploitable vulnerability was found in the implemented surface:
- JWT verification with required claims; production refuses dev auth.
- Roles come from the DB, never the token, except the dev-only bootstrap.
- RBAC on every admin route (tested 403).
- Per-user isolation of attempts (404, tested).
- Answer keys excluded from exam payloads (tested).
- SQL only through the ORM (no string SQL on user input).
- CORS allowlist; append-only triggers.

Gaps are TD-02 (Critical, config), TD-05/06 (idempotency edge cases) and TD-19/20 (rate limiting, privacy). There's no dependency vulnerability scan in CI yet. Recommendation: add `pip-audit` and `dart pub outdated --mode=security` checks.
