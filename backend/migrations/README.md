# Database migrations

Alembic. Connection comes from `PTE_DATABASE_URL`.

```bash
uv run alembic upgrade head        # apply
uv run alembic downgrade -1        # roll back one
uv run alembic revision --autogenerate -m "..."   # new migration, then review by hand
```

Rules: one migration per change, reviewed by hand (autogenerate misses triggers and
data changes), and documented below. Migrations must also downgrade cleanly. The test
suite runs `upgrade head` → `downgrade base` → `upgrade head`.

| Rev | Date | Change |
|-----|------|--------|
| 0001 | 2026-11-28 | Phase 1 core schema: `app_user`, `user_role`, `consent_record` (append-only), `item`, `item_version` (immutable), `review`, `test_form`, `test_form_item`, `exam_attempt`, `item_response`, `item_score` (append-only). A trigger function `forbid_mutation()` enforces the append-only and immutable rules. |
