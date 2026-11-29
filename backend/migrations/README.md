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
| 0002 | 2026-11-29 | Phase 1.5: `test_form_item.item_seconds` (per-question timers), `exam_attempt.item_deadlines` (default `{}` for existing rows). **Fix:** creates `fk_item_current_version`, which 0001 declared but never created (Alembic skips `use_alter` FKs inside `create_table`). |
| 0003 | 2026-11-29 | Review 1 R3: unique (`response_id`, `rules_version`) on `item_score`, so concurrent finalisation can never double-score an answer. |
