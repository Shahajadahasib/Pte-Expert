"""Mint a short-lived development token (dev auth mode only).

    PTE_DEV_JWT_SECRET=... uv run python scripts/mint_dev_token.py --sub me --days 7

The backend refuses dev tokens without `exp` (Review 1 R4). Keep tokens out of
Git and out of screenshots; mint a new one when it expires.
"""

from __future__ import annotations

import argparse
import os
from datetime import UTC, datetime, timedelta

import jwt


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sub", default="owner")
    ap.add_argument("--days", type=float, default=7.0)
    args = ap.parse_args()
    if not 0 < args.days <= 30:
        raise SystemExit("--days must be between 0 and 30")
    exp = datetime.now(UTC) + timedelta(days=args.days)
    print(jwt.encode({"sub": args.sub, "exp": exp}, os.environ["PTE_DEV_JWT_SECRET"], "HS256"))


if __name__ == "__main__":
    main()
