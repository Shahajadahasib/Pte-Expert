import os
import subprocess
from datetime import UTC, datetime, timedelta

os.environ.update(
    PTE_ENV="test",
    PTE_AUTH_MODE="dev",
    PTE_DEV_JWT_SECRET="test-secret-not-for-production-use-0123456789",
    PTE_DATABASE_URL=os.environ.get(
        "PTE_TEST_DATABASE_URL", "postgresql+psycopg://pte:pte@localhost:5432/pte_test"
    ),
)

import jwt  # noqa: E402
import pytest  # noqa: E402
from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import text  # noqa: E402

from app.auth import utcnow  # noqa: E402
from app.db import get_engine  # noqa: E402
from app.main import create_app  # noqa: E402
from app.models import Base  # noqa: E402


@pytest.fixture(scope="session", autouse=True)
def migrated_db():
    # Exercise the real migrations, including downgrade, instead of create_all.
    for args in (["downgrade", "base"], ["upgrade", "head"]):
        subprocess.run(["alembic", *args], check=True, capture_output=True)  # noqa: S603,S607
    yield


@pytest.fixture(autouse=True)
def clean_db():
    yield
    names = ", ".join(t.name for t in Base.metadata.sorted_tables)
    with get_engine().begin() as c:
        c.execute(text(f"TRUNCATE {names} RESTART IDENTITY CASCADE"))


class Clock:
    def __init__(self):
        self.now = datetime(2026, 1, 1, 9, 0, tzinfo=UTC)

    def advance(self, **kw):
        self.now += timedelta(**kw)


@pytest.fixture
def clock():
    return Clock()


@pytest.fixture
def client(clock):
    app = create_app()
    app.dependency_overrides[utcnow] = lambda: clock.now
    return TestClient(app)


def token(sub: str, *roles: str) -> dict:
    now = datetime.now(UTC)
    t = jwt.encode(
        {
            "sub": sub,
            "bootstrap_roles": list(roles),
            "iat": now,
            "exp": now + timedelta(hours=1),
            "jti": f"test-{sub}",
        },
        os.environ["PTE_DEV_JWT_SECRET"],
        algorithm="HS256",
    )
    return {"Authorization": f"Bearer {t}"}


EDITOR = token("editor-1", "content_editor")
REVIEWER = token("reviewer-1", "content_reviewer")
STUDENT = token("student-1")
OTHER_STUDENT = token("student-2")


MCSA = {
    "public_code": "rmcs-0001",
    "task_type": "readingMultipleChoiceSingle",
    "topic": "urban environment",
    "content": {
        "passage": "Rooftop gardens cool the building below but rarely the street.",
        "question": "What limits the cooling effect?",
        "options": {"A": "Water", "B": "It is local", "C": "Soil heat"},
    },
    "answer_key": {"correct": "B"},
    "explanation": {"summary": "The effect is largely local."},
    "licence": {"kind": "original"},
}
RO = {
    "public_code": "ro-0001",
    "task_type": "reorderParagraphs",
    "content": {
        "paragraphs": {"P1": "first", "P2": "second", "P3": "third"},
        "shuffled": ["P3", "P1", "P2"],
    },
    "answer_key": {"order": ["P1", "P2", "P3"]},
    "licence": {"kind": "original"},
}
SWT = {
    "public_code": "swt-0001",
    "task_type": "summarizeWrittenText",
    "content": {"passage": "A passage about scooters and cities and regulation."},
    "licence": {"kind": "original"},
}


def publish(client, body) -> str:
    r = client.post("/v1/admin/items", json=body, headers=EDITOR)
    assert r.status_code == 201, r.text
    item_id = r.json()["id"]
    r = client.post(
        f"/v1/admin/items/{item_id}/versions/1/reviews",
        json={"stage": "final", "decision": "approve"},
        headers=REVIEWER,
    )
    assert r.status_code == 201, r.text
    assert client.post(f"/v1/admin/items/{item_id}/publish", headers=REVIEWER).status_code == 200
    return item_id
