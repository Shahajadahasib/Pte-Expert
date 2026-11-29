#!/usr/bin/env python3
"""Check an ACTUAL built iOS app before distributing it (Review 1 R4).

    python3 tool/check_built_ios_app.py build/ios/iphoneos/Runner.app
    python3 tool/check_built_ios_app.py path/to/App.ipa
    python3 tool/check_built_ios_app.py --self-test

Fails if the built app (store build) contains:
- the local-network / ATS exception keys in its Info.plist, or
- something that looks like a compiled-in JWT (e.g. PTE_DEV_TOKEN) in the
  Flutter App.framework binary.

A personal build (lib/main_personal.dart) is EXPECTED to fail this check.
Requires macOS-built output; CI only runs --self-test.
"""

from __future__ import annotations

import plistlib
import re
import sys
import tempfile
import zipfile
from pathlib import Path

DEV_KEYS = {"NSAppTransportSecurity", "NSLocalNetworkUsageDescription"}
JWT = re.compile(rb"eyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}")


def check_app(app: Path) -> list[str]:
    errors = []
    info = plistlib.loads((app / "Info.plist").read_bytes())
    found = DEV_KEYS & info.keys()
    if found:
        errors.append(f"Info.plist contains development keys: {sorted(found)}")
    for binary in app.glob("Frameworks/App.framework/App"):
        if JWT.search(binary.read_bytes()):
            errors.append(f"{binary} contains a compiled-in JWT-like token")
    return errors


def check_path(path: Path) -> list[str]:
    if path.suffix == ".ipa":
        with tempfile.TemporaryDirectory() as tmp:
            zipfile.ZipFile(path).extractall(tmp)
            apps = list(Path(tmp).glob("Payload/*.app"))
            if not apps:
                return ["no Payload/*.app in ipa"]
            return check_app(apps[0])
    return check_app(path)


def self_test() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        clean = Path(tmp, "Clean.app")
        (clean / "Frameworks/App.framework").mkdir(parents=True)
        (clean / "Info.plist").write_bytes(plistlib.dumps({"CFBundleName": "x"}))
        (clean / "Frameworks/App.framework/App").write_bytes(b"\x00binary\x00")
        assert check_app(clean) == [], check_app(clean)
        dirty = Path(tmp, "Dirty.app")
        (dirty / "Frameworks/App.framework").mkdir(parents=True)
        (dirty / "Info.plist").write_bytes(
            plistlib.dumps({"NSAppTransportSecurity": {"NSAllowsLocalNetworking": True}})
        )
        (dirty / "Frameworks/App.framework/App").write_bytes(
            b"..eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJvd25lciJ9.c2lnbmF0dXJlLXZhbHVl.."
        )
        errs = check_app(dirty)
        assert len(errs) == 2, errs
    print("check_built_ios_app self-test passed.")


if __name__ == "__main__":
    if len(sys.argv) == 2 and sys.argv[1] == "--self-test":
        self_test()
        sys.exit(0)
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    problems = check_path(Path(sys.argv[1]))
    if problems:
        print("Built app check FAILED:")
        for p in problems:
            print(" -", p)
        sys.exit(1)
    print("Built app check passed.")
