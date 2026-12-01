"""Mint a short-lived development token (dev auth mode only).

    PTE_DEV_JWT_SECRET=... uv run python scripts/mint_dev_token.py --sub me --days 7

The backend requires iat/exp/jti, caps the lifetime (PTE_DEV_TOKEN_MAX_DAYS,
default 30), rejects tokens issued before PTE_DEV_TOKENS_NOT_BEFORE (set it to
"now" to invalidate every existing token) and any jti in PTE_DEV_REVOKED_JTIS.
Keep tokens out of Git and out of screenshots.
"""

from __future__ import annotations

import argparse
import os
import sys
import uuid
from datetime import UTC, datetime, timedelta

import jwt


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sub", default="owner")
    ap.add_argument("--days", type=float, default=7.0)
    args = ap.parse_args()
    if not 0 < args.days <= 30:
        raise SystemExit("--days must be between 0 and 30")
    now = datetime.now(UTC)
    jti = uuid.uuid4().hex
    claims = {"sub": args.sub, "iat": now, "exp": now + timedelta(days=args.days), "jti": jti}
    print(jwt.encode(claims, os.environ["PTE_DEV_JWT_SECRET"], "HS256"))
    # The jti goes to stderr so it can be revoked later via PTE_DEV_REVOKED_JTIS.
    print(f"jti={jti} (revoke: add to PTE_DEV_REVOKED_JTIS)", file=sys.stderr)


if __name__ == "__main__":
    main()
