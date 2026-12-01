"""Load the app's sample bank into a running API (development only).

Goes through the public admin API: create -> review (separate reviewer) -> publish.
That also makes it an end-to-end smoke test of the authoring workflow.

    PTE_DEV_JWT_SECRET=... uv run python scripts/seed_sample_bank.py http://localhost:8000
"""

from __future__ import annotations

import json
import os
import sys
from datetime import UTC, datetime, timedelta
from pathlib import Path

import httpx
import jwt

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.spec import TASK_SECTION  # noqa: E402

BANK = Path(__file__).resolve().parents[2] / "apps/pte_app/assets/content/sample_bank.json"


def headers(sub: str, role: str) -> dict:
    now = datetime.now(UTC)
    t = jwt.encode(
        {
            "sub": sub,
            "bootstrap_roles": [role],
            "iat": now,
            "exp": now + timedelta(hours=1),
            "jti": f"seed-{sub}",
        },
        os.environ["PTE_DEV_JWT_SECRET"],
        "HS256",
    )
    return {"Authorization": f"Bearer {t}"}


def main(base: str) -> int:
    ed, rv = headers("seed-editor", "content_editor"), headers("seed-reviewer", "content_reviewer")
    bank = json.loads(BANK.read_text())
    ok = 0
    with httpx.Client(base_url=base, timeout=10) as c:
        for it in bank["items"]:
            body = {
                "public_code": it["id"],
                "task_type": it["type"],
                "topic": it.get("topic"),
                "content": it["content"],
                "answer_key": it.get("answer_key", {}),
                "model_answer": it.get("model_answer"),
                "explanation": it.get("explanation", {}),
                "licence": {"kind": it.get("licence", "original")},
                "difficulty_authored": it.get("difficulty_authored"),
            }
            r = c.post("/v1/admin/items", json=body, headers=ed)
            if r.status_code == 409:
                print(f"skip {it['id']}: {r.json()['detail']}")
                continue
            r.raise_for_status()
            iid = r.json()["id"]
            c.post(
                f"/v1/admin/items/{iid}/versions/1/reviews",
                json={"stage": "final", "decision": "approve", "notes": "seed"},
                headers=rv,
            ).raise_for_status()
            c.post(f"/v1/admin/items/{iid}/publish", headers=rv).raise_for_status()
            ok += 1
            print(f"published {it['id']}")
        print(f"{ok} items published")

        # A mini mock (SWT + Reading) for Examination Mode, in official order.
        st = headers("seed-student", "student")
        items = c.get("/v1/practice/items", headers=st).json()
        order = list(TASK_SECTION)
        chosen = sorted(
            (
                i
                for i in items
                if TASK_SECTION[i["task_type"]] in ("reading",)
                or i["task_type"] == "summarizeWrittenText"
            ),
            key=lambda i: order.index(i["task_type"]),
        )
        if not c.get("/v1/exam-attempts/forms", headers=st).json():
            c.post(
                "/v1/admin/test-forms",
                json={
                    "name": "Mini mock: SWT + Reading",
                    "section_seconds": {"speakingWriting": 600, "reading": 720},
                    "item_ids": [i["id"] for i in chosen],
                },
                headers=rv,
            ).raise_for_status()
            print(f"test form created with {len(chosen)} items")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "http://localhost:8000"))
