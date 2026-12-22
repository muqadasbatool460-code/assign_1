"""Release packaging checks, using only source and local synthetic fixtures.

The local_release runner tests mock subprocess invocation; no Flutter or real
APK compilation, signing, Firebase or provider behavior is tested here.
"""
import contextlib
import hashlib
import io
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
import zipfile

import yaml
from local_release import VERSION, commands, run_release, apk_evidence, OUTPUTS
from preserved_files import verify_preserved

ROOT = Path(__file__).resolve().parents[1]


def read(name):
    return (ROOT / name).read_text(encoding="utf-8")


def sha(name):
    return hashlib.sha256((ROOT / name).read_bytes()).hexdigest()


def fake_apk(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path, "w") as apk:
        apk.writestr("AndroidManifest.xml", b"synthetic fixture; not Android binary XML")
        apk.writestr("classes.dex", b"synthetic fixture; not executable")


def fake_project(path):
    (path / "pubspec.yaml").write_text(f"name: shopease\nversion: {VERSION}\n")
    (path / "pubspec.lock").write_text("synthetic lock")
    (path / "android/app").mkdir(parents=True)
    (path / "android/app/google-services.json").write_text("{}")


class Phase19ReleaseChecks(unittest.TestCase):
    def test_exact_phase18_input_and_change_chain(self):
        old = json.loads(read("docs/map_location/phase19_input_sha256.json"))
        changed = json.loads(read("docs/phase19_intentional_changes.json"))
        self.assertEqual(len(old), 264)
        self.assertEqual(set(changed), {
            "pubspec.yaml", "README.md", "docs/INSTALLATION_AND_FIREBASE.md",
            "tools/check_baseline.py", "tools/check_phase09.py",
            "tools/check_map_location_phase10.py", "tools/check_map_location_phase11.py",
            "tools/check_map_location_phase13.py", "tools/check_map_location_phase14.py",
            "tools/check_map_location_phase15.py", "tools/check_map_location_phase16.py",
            "tools/check_map_location_phase17.py", "tools/check_map_location_phase18.py",
        })
        for name, pair in changed.items():
            self.assertEqual(old[name], pair["before"])
            verify_preserved(self, {name: pair["after"]})
            self.assertNotEqual(pair["before"], pair["after"])
        verify_preserved(self, old)

    def test_only_pubspec_version_changes(self):
        old = json.loads(read("docs/map_location/phase19_input_sha256.json"))
        raw = (ROOT / "pubspec.yaml").read_bytes()
        self.assertEqual(raw.count(b"version: 3.1.0+4"), 1)
        self.assertEqual(yaml.safe_load(raw)["dependencies"]["geolocator"], "14.0.2")
        historical_raw = raw.replace(b"geolocator: 14.0.2", b"geolocator: 14.1.2")
        original = historical_raw.replace(b"version: 3.1.0+4", b"version: 3.0.0+3")
        self.assertEqual(hashlib.sha256(original).hexdigest(), old["pubspec.yaml"])
        self.assertEqual(yaml.safe_load(raw)["version"], VERSION)
        self.assertEqual(sha("pubspec.lock"), old["pubspec.lock"])

    def test_every_app_asset_native_config_and_flutter_test_is_unchanged(self):
        old = json.loads(read("docs/map_location/phase19_input_sha256.json"))
        protected = ("lib/", "test/", "assets/", "data/", "android/", "tools/rules_tests/")
        names = [name for name in old if name.startswith(protected) or name in
                 ("firestore.rules", "firebase.json", "firebase.emulator.json", "pubspec.lock")]
        for name in names:
            verify_preserved(self, {name: old[name]})
        for name in protected:
            actual = {p.relative_to(ROOT).as_posix() for p in (ROOT/name).rglob("*") if p.is_file()}
            additions = json.loads(read("docs/map_location/runtimefix03_additions.json"))
            expected = {p for p in old if p.startswith(name)}
            expected.update(p for p in additions if p.startswith(name))
            self.assertEqual(actual, expected, name)
        self.assertEqual(len(list((ROOT / "test").rglob("*_test.dart"))), 38)

    def test_release_contract_version_and_no_live_operations(self):
        contract = json.loads(read("docs/map_location/phase19_release.json"))
        self.assertEqual(contract["version"], VERSION)
        self.assertEqual(contract["baseline"]["sha256"],
                         "b593c25c7410af17881c41a204bf33ea775d338d312246deca68b3eaa419c362")
        self.assertEqual(contract["baseline"]["files"], 264)
        self.assertEqual(contract["status"], "source-release-candidate")
        self.assertEqual(contract["defaultMapMode"], "disabled")
        for field in ("apkBuilt", "flutterTestExecuted", "rulesEmulatorExecuted",
                      "githubPush", "liveFirebaseChanged", "providerProvisioned"):
            self.assertIs(contract[field], False)
        self.assertNotIn("firestore", json.loads(read("firebase.json")))
        self.assertEqual(json.loads(read("firebase.emulator.json"))["emulators"]["firestore"],
                         {"host": "127.0.0.1", "port": 8080})

    def test_all_current_guides_linked_and_present(self):
        names = ("PHASE19_WINDOWS_BUILD.md", "PHASE19_USER_GUIDE.md",
                 "PHASE19_FIREBASE_HANDOVER.md", "PHASE19_RELEASE_AUDIT.md")
        for name in names:
            self.assertIn("docs/map_location/" + name, read("README.md"))
            self.assertIn("docs/map_location/" + name, read("MAP_LOCATION_PHASE19.md"))
            self.assertTrue((ROOT / "docs/map_location" / name).is_file())
        self.assertIn("Phase 19 Windows build guide", read("docs/INSTALLATION_AND_FIREBASE.md"))
        for token in ("flutter pub get", "flutter analyze", "flutter test",
                      "flutter build apk --debug", "flutter build apk --release",
                      "restore_gradle_wrapper.py", "local_release.py", "No phone"):
            self.assertIn(token, read("docs/map_location/PHASE19_WINDOWS_BUILD.md"))
        user = read("docs/map_location/PHASE19_USER_GUIDE.md")
        for token in ("SHOPEASE_MAP_MODE=configured", "SHOPEASE_TILE_PROVIDER_APPROVED=true",
                      "SHOPEASE_TILE_URL_TEMPLATE", "SHOPEASE_TILE_ATTRIBUTION",
                      "SHOPEASE_TILE_ATTRIBUTION_URL", "SHOPEASE_GEOCODER_APPROVED=true"):
            self.assertIn(token, user)
        migration = read("docs/map_location/PHASE19_FIREBASE_HANDOVER.md")
        for token in ("demo-shopease-a3", "firebase.emulator.json", "## Rollback",
                      "addressBinding", "No deployment", "19"):
            self.assertIn(token, migration)

    def test_build_plan_has_no_phone_no_deploy_or_upgrade_and_fixed_modes(self):
        for mode in ("disabled", "demo"):
            plan = commands(mode)
            self.assertEqual(plan[:4], [["--version"], ["pub", "get"],
                ["analyze", "--no-pub"], ["test", "--no-pub"]])
            self.assertEqual(plan[4], ["build", "apk", "--debug", "--no-pub",
                                      f"--dart-define=SHOPEASE_MAP_MODE={mode}"])
            self.assertEqual(plan[5], ["build", "apk", "--release", "--no-pub",
                                      f"--dart-define=SHOPEASE_MAP_MODE={mode}"])
        for mode in ("configured", "demo;firebase deploy", ""):
            with self.assertRaises(ValueError):
                commands(mode)

    def test_mock_runner_build_receipt_and_artifact_checksums(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            fake_project(root)
            calls = []
            def runner(args, *, cwd, check):
                self.assertEqual(cwd, root)
                self.assertTrue(check)
                calls.append(args[1:])
                self.assertEqual(args[0], "fixture-flutter")
                if args[1:3] == ["build", "apk"]:
                    name = OUTPUTS[0 if "--debug" in args else 1]
                    fake_apk(root / "build/app/outputs/flutter-apk" / name)
            with contextlib.redirect_stdout(io.StringIO()):
                receipt = run_release(root, "fixture-flutter", "demo", runner)
            data = json.loads(receipt.read_text())
            self.assertEqual(calls, commands("demo"))
            self.assertEqual(data["stepsSucceeded"], calls)
            self.assertEqual(data["version"], VERSION)
            self.assertEqual(data["mapMode"], "demo")
            self.assertIn("installed runtime", data["notVerified"])
            for name, evidence in zip(OUTPUTS, data["artifacts"], strict=True):
                path = root / "build/app/outputs/flutter-apk" / name
                self.assertEqual(evidence, apk_evidence(path))
            self.assertEqual(data["resolvedLockSha256"], hashlib.sha256((root/"pubspec.lock").read_bytes()).hexdigest())

    def test_mock_failed_analysis_stops_without_receipt_or_build(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            fake_project(root)
            calls = []
            def runner(args, **kwargs):
                calls.append(args[1:])
                if args[1] == "analyze":
                    raise subprocess.CalledProcessError(1, args)
            with contextlib.redirect_stdout(io.StringIO()), self.assertRaises(subprocess.CalledProcessError):
                run_release(root, "fixture-flutter", "disabled", runner)
            self.assertEqual(calls, commands("disabled")[:3])
            self.assertFalse(list(root.rglob("phase19-local-build-*.json")))

    def test_mock_success_exit_but_missing_apk_fails_without_receipt(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            fake_project(root)
            calls = []
            def runner(args, **kwargs):
                calls.append(args[1:])
            with contextlib.redirect_stdout(io.StringIO()), self.assertRaises(FileNotFoundError):
                run_release(root, "fixture-flutter", "demo", runner)
            self.assertEqual(calls, commands("demo")[:5])
            self.assertFalse(list(root.rglob("phase19-local-build-*.json")))

    def test_invalid_apk_or_wrong_project_rejected(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            fake_project(root)
            invalid = root/"invalid.apk"
            with zipfile.ZipFile(invalid, "w") as archive:
                archive.writestr("unrelated.txt", "fixture")
            with self.assertRaises(ValueError):
                apk_evidence(invalid)
            invalid.write_bytes(b"not an APK")
            with self.assertRaises(zipfile.BadZipFile):
                apk_evidence(invalid)
            (root/"pubspec.yaml").write_text("version: 3.0.0+3\n")
            with self.assertRaises(ValueError):
                run_release(root, "not-run", "disabled", lambda *a, **k: self.fail("CLI called"))


if __name__ == "__main__":
    unittest.main()
