# PTE Expert API

FastAPI modular monolith + PostgreSQL. See `docs/02-architecture.md`, `docs/05` and `docs/06`.

## Run locally

```bash
cp .env.example .env              # set PTE_DEV_JWT_SECRET (>= 32 chars)
uv sync
uv run alembic upgrade head
uv run uvicorn app.main:app --reload
uv run python scripts/seed_sample_bank.py http://localhost:8000   # optional sample items
```

OpenAPI UI: http://localhost:8000/docs

## Test

Needs a PostgreSQL database (default `postgresql+psycopg://pte:pte@localhost:5432/pte_test`,
override with `PTE_TEST_DATABASE_URL`). The suite runs the real migrations
(downgrade to base, then upgrade to head) before testing.

```bash
uv run pytest -q
uv run ruff check . && uv run ruff format --check .
```

## Modules

| Module | Responsibility |
|--------|----------------|
| `app/auth.py` | Bearer JWT (OIDC via JWKS, or HS256 in dev only), auto-provisioning, DB-held roles, `require_roles` |
| `app/scoring/` | Objective and Form rules. **Python port of `pte_core`; both must pass `packages/pte_core/test/vectors/*.json`.** |
| `app/modules/content.py` | Item authoring, versioning (immutable versions), review with separation of duties, publish/retire, practice delivery and scoring |
| `app/modules/exam.py` | Test forms (official order enforced), exam attempts with server-authoritative timing, idempotent answers, report (no 10–90 conversion) |
| `app/modules/exam_engine.py` | Pure timing engine mirroring `pte_core` `ExamSession` |
| `app/modules/me.py` | Profile/locales, append-only consent ledger |

## Security notes

- In `production`, `auth_mode=dev` is refused at startup.
- Roles are read from the database. The token's `bootstrap_roles` claim is honoured only
  in dev mode, and only when the user is first created.
- Exam payloads never include answer keys, model answers or explanations (tested).
- `item_score` and `consent_record` are append-only, and `item_version` is immutable.
  Database triggers enforce this.
- Not yet implemented: rate limiting, audio upload / pre-signed URLs, account deletion
  workflow, audit log shipping.
