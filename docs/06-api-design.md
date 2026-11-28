# 06: API Design (REST, OpenAPI 3.1, `/v1`)

Auth: `Authorization: Bearer <OIDC JWT>`. All mutating routes accept `Idempotency-Key`.
Errors use RFC 9457 problem+json. Pagination uses cursor-based `?cursor=&limit=`.

## Student
| Method & path | Purpose |
|---|---|
| `GET /me` · `PATCH /me` | Profile, locales, pronunciation variety, target score |
| `GET/POST /me/consents` | Consent ledger (grant / withdraw) |
| `POST /me/data-requests` | Export or delete account |

## Exam Mode
| Method & path | Purpose |
|---|---|
| `POST /exam-attempts` `{test_form_id}` | Start. Returns attempt, section deadlines (server time) and the first item **without answer key**. |
| `GET /exam-attempts/{id}` | Resume: authoritative `current_seq`, remaining time, current item payload |
| `POST /exam-attempts/{id}/uploads` `{seq, mime}` | Pre-signed PUT URL for audio (≤10 MB, audio/* only) |
| `POST /exam-attempts/{id}/responses` `{seq, response, audio_key?, started_at, ended_at}` | Submit item response; server advances `current_seq`; rejects out-of-order/after-deadline |
| `POST /exam-attempts/{id}/submit` | Final submit (idempotent; also done automatically by server on deadline) |
| `GET /exam-attempts/{id}/report` | Score estimate report when status = `scored` |

## Teacher Mode
| Method & path | Purpose |
|---|---|
| `GET /practice/items?task_type=&topic=&difficulty=` | Browse items (includes explanation/model answer metadata) |
| `GET /practice/items/{id}` | Item **with** answer key, explanation and model answer |
| `POST /practice/items/{id}/responses` | Submit. Objective items are scored synchronously; speech/writing return a `job_id`. |
| `GET /practice/responses/{id}` | Feedback: traits, issues (what/why/fix/avoid/example), confidence |
| `GET /practice/responses/{id}/compare/{other_id}` | Attempt comparison |
| `GET/POST/DELETE /notebooks/{kind}/entries` | Pronunciation / grammar / vocabulary notebooks |
| `GET /teacher/plan/today` | Daily recommendations |
| `POST /teacher/chat` | Tutor chat grounded on the student's mistake history (streamed) |
| `GET /dashboard` | Estimates with intervals, history, weak/strong task types, practice time |
| `POST /official-results` | Consented upload of official result (requires `official_score_collection` consent) |

## Admin (roles: content_editor, content_reviewer, admin)
| Method & path | Purpose |
|---|---|
| `GET/POST /admin/items` · `GET/PATCH /admin/items/{id}` | CRUD (PATCH creates a new `item_version`) |
| `POST /admin/assets/uploads` | Pre-signed upload for audio/images (MIME sniffed and checked server-side) |
| `POST /admin/items/{id}/versions/{v}/reviews` | Review decision per stage |
| `POST /admin/items/{id}/publish` · `/retire` | Lifecycle (publish requires approved final review) |
| `GET /admin/items/{id}/stats` | p-value, discrimination, IRT params, defect flags |
| `GET /admin/items/{id}/duplicates` | Similarity hits |
| `POST /admin/generation-jobs` | AI draft generation from blueprint (drafts only, never auto-published) |
| `GET /admin/calibration-models` · `POST .../{v}/activate` | Data-scientist role only |

## Realtime
Scoring completion: poll `GET .../report` with `Retry-After`, plus a push notification
(FCM/APNs). No WebSocket is needed in v1.
