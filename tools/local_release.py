#!/usr/bin/env python3
"""Local Windows/Linux Android build helper for the ShopEase source candidate.

Does not use a device, install an APK, deploy rules, or configure a provider.
Runs the real installed Flutter CLI and stops at its first nonzero exit.
"""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parents[1]
VERSION = "3.1.0+4"
OUTPUTS = ("app-debug.apk", "app-release.apk")


def commands(map_mode):
    if map_mode not in ("disabled", "demo"):
        raise ValueError("Only disabled and public-landmark demo builds are automated.")
    flag = f"--dart-define=SHOPEASE_MAP_MODE={map_mode}"
    return [
        ["--version"],
        ["pub", "get"],
        ["analyze", "--no-pub"],
        ["test", "--no-pub"],
        ["build", "apk", "--debug", "--no-pub", flag],
        ["build", "apk", "--release", "--no-pub", flag],
    ]


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for block in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def apk_evidence(path):
    """ZIP structure/integrity evidence only, not signature/device verification."""
    with zipfile.ZipFile(path) as archive:
        names = archive.namelist()
        if len(names) != len(set(names)) or not {"AndroidManifest.xml", "classes.dex"} <= set(names):
            raise ValueError(f"Unexpected APK structure: {path.name}")
        bad = archive.testzip()
        if bad is not None:
            raise ValueError(f"Corrupt APK entry: {bad}")
    return {"file": path.name, "sizeBytes": path.stat().st_size, "sha256": sha256(path)}


def run_release(root, flutter, map_mode, runner=subprocess.run):
    root = Path(root)
    if f"version: {VERSION}" not in (root / "pubspec.yaml").read_text(encoding="utf-8").splitlines():
        raise ValueError("Open the Phase 19 project, not an older ShopEase folder.")
    if not (root / "android/app/google-services.json").is_file():
        raise ValueError("Missing existing Firebase Android client configuration.")
    steps = commands(map_mode)
    artifacts = []
    for step in steps:
        print("\n> flutter " + " ".join(step), flush=True)
        runner([str(flutter), *step], cwd=root, check=True)
        if step[:2] == ["build", "apk"]:
            name = OUTPUTS[0 if "--debug" in step else 1]
            artifacts.append(apk_evidence(root / "build/app/outputs/flutter-apk" / name))
    evidence = {
        "version": VERSION,
        "mapMode": map_mode,
        "completedUtc": datetime.now(timezone.utc).isoformat(),
        "stepsSucceeded": steps,
        "resolvedLockSha256": sha256(root / "pubspec.lock"),
        "artifacts": artifacts,
        "notVerified": ["APK signing identity", "installed runtime", "GPS", "live Firebase",
                        "Firestore emulator rules", "tile provider", "device UI"],
    }
    # Exclusive new receipt; a failed run never creates, overwrites or
    # presents an old success receipt as its own.
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    receipt = root / "build" / f"phase19-local-build-{stamp}.json"
    with receipt.open("x", encoding="utf-8") as file:
        json.dump(evidence, file, indent=2)
        file.write("\n")
    return receipt


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--map-mode", default="disabled", choices=("disabled", "demo"),
                        help="demo uses public landmarks only, not private delivery pins")
    parser.add_argument("--flutter", default="flutter",
                        help="Flutter executable or absolute path to your Flutter SDK's bin/flutter(.bat)")
    args = parser.parse_args()
    flutter = shutil.which(args.flutter)
    if flutter is None:
        parser.exit(2, "Flutter SDK executable was not found. Configure PATH or supply --flutter.\n")
    try:
        receipt = run_release(ROOT, flutter, args.map_mode)
    except (OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as err:
        print(f"Stopped: {err}. No new success receipt was produced.", file=sys.stderr)
        return 1
    print(f"Local CLI checks and APK ZIP verification succeeded. Receipt: {receipt}")
    print("Installed app, real providers, Firebase Rules and device acceptance are still pending.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
