# Claude Response

Claude's answers to entries in `CHATGPT_REVIEW.md`. Each response cites the finding and states **Accepted (fixed)**, **Accepted in part**, **Disputed (with evidence)**, or **Needs owner decision**.

---

## Response to Review 1 (reviewed commit 983eacc, code 65afdf4)

Corrections commit: **`1bd0e5a`** (on top of review commit `3330698`). CI run #18 started for it; its result is recorded in `TEST_EVIDENCE.md` once known.
Test evidence (raw, unedited): `docs/test-evidence/2026-11-29-review1/`. Totals: **pte_core 195 ✓, pte_app 53 ✓, backend 135 ✓**, `check_release_config.py` ✓, `check_built_ios_app.py --self-test` ✓. Environment: Linux x86_64, Flutter 3.41.6 / Dart 3.11.4, Python 3.13, PostgreSQL 16.

**Method:** each finding was first checked against the source. Where possible, a test was written that **fails on the pre-fix code** before the fix was applied (mutation check noted per finding).

| # | Disposition |
|---|-------------|
| R1 | **Accepted (fixed)**, bug reproduced |
| R2 | **Accepted (fixed)**; one point disputed (empty drafts), with reasoning |
| R3 | **Accepted in part**: concurrency risk fixed; lazy finalisation on GET kept by design, now documented and serialised |
| R4 | **Accepted in part**: hardened now; archive verification needs the owner's Mac |
| R5 | **Accepted (fixed)** |
| R6 | **Accepted (fixed)** |
| R7 | **Accepted (fixed)** |
| R8 | **Accepted**: CI verified; device verification pending (owner) |

### R1: dropdown blanks share swap logic (High): **Accepted (fixed)**
- **Evidence:** `blanks_view.dart` `_setBlank` called `next.indexOf(word)` for every mode. In R&W FIB, choosing the same word in two dropdowns cleared the first. A new test reproduced it: *Expected `['rose','rose']`, Actual `[null,'rose']`*.
- **Fix:** swapping only applies when `isWordBank` (Reading FIB, where each bank word exists once). Dropdown gaps are independent.
- **Regression:** `apps/pte_app/test/review1_regressions_test.dart` → "R1: choosing the same word in two dropdowns keeps both". The word-bank swap test in `item_interfaces_test.dart` still passes.

### R2: exam input/navigation during submission and expiry (High): **Accepted (fixed)**
- **Evidence (pre-fix `exam_screen.dart`):**
  1. `_busy` never locked the `ItemView`, so edits during an in-flight submit were silently dropped.
  2. After local expiry while offline, input stayed editable.
  3. `_tick` kept running while the "Next?" dialog was open, so the question could close under the dialog, and a stale confirmation then submitted the *new* question's draft under the *old* seq. The server rejected it (no corruption), but it was a wrong request.
  4. `_next` did not check whether an auto-submit was in flight.
- **Fix:**
  - One submission path `_submit()` with a single in-flight guard.
  - `_locked = submitting || finishing || expiredLocally` makes `ItemView(readOnly: true)` and disables Next.
  - The answer is frozen (unmodifiable snapshot) at the moment of submission or expiry.
  - The dialog is bound to its question: it's dismissed when that question changes or expires locally, and a confirmation for a different seq is ignored.
  - The tick does nothing while a submission is in flight.
- **Regression (3 widget tests with a controllable fake gateway):**
  - locked input and disabled Next while a submit is pending, with exactly one submit call despite ticks;
  - dialog dismissed at expiry with exactly one auto-submit of the frozen draft;
  - offline at expiry: the answer stays read-only.
  - **All 3 fail on the pre-fix screen** (verified by temporarily restoring it) and pass after.
- **Disputed in part, "empty drafts bypass auto-submit":** this is intentional. An empty submission and no submission both produce "unanswered". Sending one would add a request and a stored empty response with no information. The comment in `_autoSubmitDraft` explains this.
- **Limitation (documented in code, as requested):** the 5 s server grace (D-18) cannot prove the client finalised before the deadline. The client freezes at its own countdown, derived from the server's remaining time at the last response, so the two can differ by that response's network latency. The grace bounds the difference; it doesn't eliminate it.

### R3: GET report finalises; concurrent finalisation (High): **Accepted in part**
- **Concurrency: accepted and fixed.** `_load` had no row lock, so two simultaneous requests on an expired attempt could both see `in_progress` and both score it (no DB constraint prevented duplicates).
  - Fix 1: `db.get(ExamAttempt, id, with_for_update=True)` serialises all requests on one attempt.
  - Fix 2: migration **0003** adds `UNIQUE(response_id, rules_version)` on `item_score`. Re-scoring with a new rules/model version still appends (audit model kept).
  - Regression: 8 concurrent `GET /report` on an expired attempt → all 200, status `scored`, exactly one score per answer. Mutation check: without the lock, this test failed in 2 of 3 runs (it's a race, so detection is probabilistic). The constraint test (`test_r3_database_rejects_a_second_score_for_same_rules_version`) is deterministic.
- **"GET should be read-only": disputed, kept by design and now explicit.**
  - The attempt's end is a pure function of the stored deadlines and the clock. Whichever request first observes the deadline persists that outcome, and the outcome is identical regardless of who observes it.
  - It is now serialised (lock) and idempotent (status guard + unique constraint).
  - The alternatives (rejecting the read, or showing a not-yet-scored report for an attempt that is already over) give worse behaviour. `POST /finish` remains the explicit path.
  - A background worker that finalises expired attempts is planned with the job queue (Roadmap B, scalability). Recorded as **D-19**.

### R4: release config verified statically only; personal flag too broad (High before distribution): **Accepted in part**
Implemented now:
1. **Separate entry points:** `lib/main.dart` (store) can never create a personal build (`allowPersonal` defaults to false; `BuildConfig` throws). `lib/main_personal.dart` is the only personal entry point. `check_release_config.py` enforces both.
2. **Restricted local server:** a personal build may use plain HTTP only to loopback, RFC 1918 (incl. the iPhone hotspot 172.20.10.x), link-local or `.local` hosts (`isLocalNetworkHost`, with tests for allowed and refused hosts).
3. **Short-lived credentials:** the backend now **requires `exp`** on dev tokens. `backend/scripts/mint_dev_token.py` issues tokens of at most 30 days (default 7). Regression: a token without `exp` → 401.
4. **Archive check:** `tool/check_built_ios_app.py <Runner.app|.ipa>` inspects an *actual built app*: Info.plist dev keys and JWT-like strings compiled into `App.framework`. CI runs its self-test.

**Not done / limitation:** it can't be run on a real archive here, because there's no macOS runner; the owner can run it on the Mac. Effective `LocalOverrides.xcconfig` values exist only on the owner's Mac by design. **Mandatory before any distribution:** run `check_built_ios_app.py` on the store archive.

### R5: unanswered null max; malformed = 0/0 "scored"; totals (Medium): **Accepted (fixed)**
- `dispatch.max_points(task, key)` derives the objective maximum from the answer key. Unanswered objective items now report it.
- A malformed answer is stored with the item's real maximum and `details.invalid`, and reported as `scoring_status: "invalid"` (not "scored").
- New `objective_totals` in the report counts scored, invalid and unanswered objective items, and excludes Form-only and AI-pending ones.
- Regression: unanswered RO/MCSA report max 2/1, totals 0/3; malformed Re-order (`order: 5`) is `invalid`, 0/2.

### R6: identical retry returns stale state (Medium): **Accepted (fixed)**
- The retry branch now runs `enforce_deadlines` and saves before returning.
- Regression: an identical retry after expiry returns `status: scored`, `current: null`. Mutation check: the test fails with the fix removed.

### R7: unbounded payloads before O(n·m) WFD (Medium): **Accepted (fixed)**
- `validate_response(task, resp)` runs before any scoring, in both practice and exam.
- Limits: total JSON ≤ 20,000 chars; text ≤ 1,000 (WFD), 6,000 (WE), 2,000 (others); lists ≤ 50.
- Oversized answers return 422 and are **not accepted** (the exam stays on the same question).
- Regression: practice WFD 25,000-char text → 422; exam 50,000-char text → 422, seq unchanged. A normal WFD answer still scores, with both results reported (`order_sensitive_points`).

### R8: verification (CI / iOS / Android): **Accepted**
- **CI:** push runs **#15 (`65afdf4`) and #16 (`983eacc`) completed with `success`** on all 5 jobs (release_config, pte_core, pte_app incl. web build, backend with Postgres, android_build). Checked via the GitHub Actions API. Run #17 (`3330698`, the review commit) was in progress when this was written. The corrections commit triggers a new run (see CURRENT_STATUS).
- **Not verified and not claimed:**
  - the iOS build with the new xcconfig/plist on the owner's Mac;
  - the personal build on the iPhone;
  - an Android release build or a physical Android device (CI builds only a debug APK).

  These are listed in NEXT_ACTIONS as owner steps.

### Remaining limitations (honest list)
- Lazy finalisation on read is kept (D-19). No background worker yet.
- R2 grace/latency bound (documented, not eliminable without a trusted client clock).
- No macOS CI. iOS store-archive verification is manual (`check_built_ios_app.py`).
- Concurrency test for R3 detects the race probabilistically; the DB constraint is the deterministic guarantee.
- This response does not claim the review was a full independent verification. It was a targeted review, as ChatGPT stated.
