#!/usr/bin/env python3
"""Check an ACTUAL built iOS app before distributing it (Review 1 R4).

    python3 tool/check_built_ios_app.py build/ios/iphoneos/Runner.app
    python3 tool/check_built_ios_app.py path/to/App.ipa
    python3 tool/check_built_ios_app.py path/to/Runner.xcarchive
    python3 tool/check_built_ios_app.py --self-test

Fails if the built app (store build) contains:
- the local-network / ATS exception keys in its Info.plist, or
- something that looks like a compiled-in JWT (e.g. PTE_DEV_TOKEN) in the
  Flutter App.framework binary.

Fails closed: a missing/unparsable Info.plist, a missing main executable,
or a missing/empty App.framework/App is a failure, never a pass.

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
    """Fail closed (Review 2): anything that can't be inspected is an error."""
    if not app.is_dir():
        return [f"{app} is not an .app directory"]
    plist = app / "Info.plist"
    if not plist.is_file():
        return [f"{plist} is missing"]
    try:
        info = plistlib.loads(plist.read_bytes())
    except Exception as e:  # noqa: BLE001 - any parse failure fails the check
        return [f"{plist} could not be parsed ({type(e).__name__})"]
    errors = []
    found = DEV_KEYS & info.keys()
    if found:
        errors.append(f"Info.plist contains development keys: {sorted(found)}")
    executable = info.get("CFBundleExecutable")
    if not executable or not (app / executable).is_file():
        errors.append(f"main executable {executable!r} is missing")
    binary = app / "Frameworks/App.framework/App"
    if not binary.is_file():
        errors.append(f"{binary} is missing (Flutter code cannot be inspected)")
    elif binary.stat().st_size == 0:
        errors.append(f"{binary} is empty")
    elif JWT.search(binary.read_bytes()):
        errors.append(f"{binary} contains a compiled-in JWT-like token")
    return errors


def check_path(path: Path) -> list[str]:
    if not path.exists():
        return [f"{path} does not exist"]
    if path.suffix == ".ipa":
        try:
            with tempfile.TemporaryDirectory() as tmp:
                zipfile.ZipFile(path).extractall(tmp)
                apps = sorted(Path(tmp).glob("Payload/*.app"))
                if not apps:
                    return ["no Payload/*.app in ipa"]
                return [e for a in apps for e in check_app(a)]
        except zipfile.BadZipFile:
            return [f"{path} is not a valid ipa (zip)"]
    if path.suffix == ".xcarchive":
        apps = sorted(path.glob("Products/Applications/*.app"))
        if not apps:
            return ["no Products/Applications/*.app in xcarchive"]
        return [e for a in apps for e in check_app(a)]
    return check_app(path)


def _make_app(root: Path, name: str, info: dict, app_bin: bytes | None, exe: bool = True) -> Path:
    app = root / name
    app.mkdir(parents=True)
    (app / "Info.plist").write_bytes(plistlib.dumps(info))
    if exe:
        (app / "Runner").write_bytes(b"\xcf\xfa\xed\xfe")
    if app_bin is not None:
        (app / "Frameworks/App.framework").mkdir(parents=True)
        (app / "Frameworks/App.framework/App").write_bytes(app_bin)
    return app


def self_test() -> None:
    base = {"CFBundleName": "x", "CFBundleExecutable": "Runner"}
    jwt_bytes = b"..eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiJvd25lciJ9.c2lnbmF0dXJlLXZhbHVl.."
    with tempfile.TemporaryDirectory() as tmp:
        t = Path(tmp)
        clean = _make_app(t, "Clean.app", base, b"\x00binary\x00")
        assert check_app(clean) == [], check_app(clean)
        dirty = _make_app(
            t, "Dirty.app", {**base, "NSAppTransportSecurity": {"NSAllowsLocalNetworking": True}},
            jwt_bytes,
        )
        assert len(check_app(dirty)) == 2, check_app(dirty)
        # Fail closed: missing or empty pieces are errors, never a pass.
        assert check_app(_make_app(t, "NoApp.app", base, None)), "missing App binary passed"
        assert check_app(_make_app(t, "Empty.app", base, b"")), "empty App binary passed"
        assert check_app(_make_app(t, "NoExe.app", base, b"x", exe=False)), "no executable passed"
        noplist = t / "NoPlist.app"
        noplist.mkdir()
        assert check_app(noplist), "missing Info.plist passed"
        bad = _make_app(t, "Bad.app", base, b"x")
        (bad / "Info.plist").write_bytes(b"not a plist")
        assert check_app(bad), "unparsable Info.plist passed"
        assert check_path(t / "missing.app"), "nonexistent path passed"
        (t / "broken.ipa").write_bytes(b"not a zip")
        assert check_path(t / "broken.ipa"), "broken ipa passed"
        empty_ipa = t / "empty.ipa"
        zipfile.ZipFile(empty_ipa, "w").close()
        assert check_path(empty_ipa), "ipa without app passed"
        good_ipa = t / "good.ipa"
        with zipfile.ZipFile(good_ipa, "w") as z:
            for f in clean.rglob("*"):
                z.write(f, Path("Payload") / f.relative_to(t))
        assert check_path(good_ipa) == [], check_path(good_ipa)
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
