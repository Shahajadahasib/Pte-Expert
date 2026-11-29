#!/usr/bin/env python3
"""Release-build security checks (TD-02, TD-11). Exit code 1 on any violation.

Verifies, without building:
- iOS: store-safe Info.plist has no local-network/ATS exception; the
  local-network variant differs ONLY by those keys; Debug uses the variant;
  Release/Profile use $(PTE_RELEASE_INFOPLIST) defaulting to Info.plist;
  no DEVELOPMENT_TEAM or personal bundle id committed; LocalOverrides ignored.
- Android: release manifest has INTERNET and no cleartext; cleartext only in debug.
- Dart: dev-token guard is wired into app startup.
"""

from __future__ import annotations

import plistlib
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "apps/pte_app"
DEV_KEYS = {"NSAppTransportSecurity", "NSLocalNetworkUsageDescription"}
errors: list[str] = []


def check(cond: bool, msg: str) -> None:
    if not cond:
        errors.append(msg)


# --- iOS plists
store = plistlib.loads((APP / "ios/Runner/Info.plist").read_bytes())
local = plistlib.loads((APP / "ios/Runner/Info-LocalNetwork.plist").read_bytes())
check(not (DEV_KEYS & store.keys()), f"Info.plist must not contain {DEV_KEYS & store.keys()}")
check(DEV_KEYS <= local.keys(), "Info-LocalNetwork.plist must contain the dev keys")
check(
    {k: v for k, v in local.items() if k not in DEV_KEYS} == store,
    "Info-LocalNetwork.plist must equal Info.plist plus only the dev keys "
    "(add new keys, e.g. NSMicrophoneUsageDescription, to BOTH files)",
)

# --- iOS project
pbx = (APP / "ios/Runner.xcodeproj/project.pbxproj").read_text()
configs = re.findall(
    r"/\* (Debug|Release|Profile) \*/ = \{\s*isa = XCBuildConfiguration;(.*?)name = \1;", pbx, re.S
)
runner = [(n, b) for n, b in configs if "INFOPLIST_FILE" in b and "GENERATE_INFOPLIST_FILE" not in b]
check(len(runner) == 3, f"expected 3 Runner build configurations, found {len(runner)}")
for name, body in runner:
    plist = re.search(r"INFOPLIST_FILE = \"?([^\";]+)\"?;", body).group(1)
    if name == "Debug":
        check(plist == "Runner/Info-LocalNetwork.plist", f"Debug INFOPLIST_FILE is {plist}")
    else:
        check(plist == "$(PTE_RELEASE_INFOPLIST)", f"{name} INFOPLIST_FILE is {plist}")
    check("$(PTE_BUNDLE_ID)" in body, f"{name}: bundle id must come from PTE_BUNDLE_ID")
check("DEVELOPMENT_TEAM" not in pbx, "DEVELOPMENT_TEAM must not be committed (use LocalOverrides)")
rel = (APP / "ios/Flutter/Release.xcconfig").read_text()
check("PTE_RELEASE_INFOPLIST = Runner/Info.plist" in rel, "Release.xcconfig default must be Info.plist")
check("com.pteexpert.pteApp" in rel, "Release.xcconfig must keep the neutral default bundle id")
check(
    "LocalOverrides.xcconfig" in (APP / "ios/.gitignore").read_text(),
    "LocalOverrides.xcconfig must be git-ignored",
)

# --- Android
main = (APP / "android/app/src/main/AndroidManifest.xml").read_text()
debug = (APP / "android/app/src/debug/AndroidManifest.xml").read_text()
check("android.permission.INTERNET" in main, "release manifest needs INTERNET")
check("usesCleartextTraffic" not in main, "release manifest must not allow cleartext")
check('usesCleartextTraffic="true"' in debug, "debug manifest should allow cleartext for local dev")

# --- Dart startup guard
app = (APP / "lib/app/app.dart").read_text()
check("BuildConfig.resolve(" in app and "kReleaseMode" in app, "app startup must use BuildConfig.resolve")
store_main = (APP / "lib/main.dart").read_text()
personal_main = (APP / "lib/main_personal.dart").read_text()
check("allowPersonal" not in store_main, "store entry point lib/main.dart must not allow personal builds")
check("allowPersonal: true" in personal_main, "lib/main_personal.dart must be the only personal entry point")
check("allowPersonal: allowPersonal" in app, "AppServices.create must forward allowPersonal")

if errors:
    print("Release config check FAILED:")
    for e in errors:
        print(" -", e)
    sys.exit(1)
print("Release config check passed.")
