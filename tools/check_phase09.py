#!/usr/bin/env python3
"""Final packaging checks. Offline only; does not compile Flutter or run Firebase."""
import json
import tempfile
import unittest
import zipfile
from pathlib import Path
import yaml
from preserved_files import verify_preserved
from restore_gradle_wrapper import restore, FILES

ROOT = Path(__file__).resolve().parents[1]

def read(name):
    return (ROOT / name).read_text(encoding='utf-8')

class FinalReleaseChecks(unittest.TestCase):
    def test_release_version_and_identity(self):
        pub = yaml.safe_load(read('pubspec.yaml'))
        self.assertEqual(pub['version'], '3.1.0+4')
        self.assertEqual(pub['name'], 'shopease')
        gradle = read('android/app/build.gradle.kts')
        for contract in ('versionName = flutter.versionName', 'versionCode = flutter.versionCode', 'applicationId = "com.example.assignment1"'):
            self.assertIn(contract, gradle)
        self.assertEqual(json.loads(read('android/app/google-services.json'))['project_info']['project_id'], 'shopease-20cd4')

    def test_legacy_kotlin_plugin_explicit(self):
        gradle = read('android/app/build.gradle.kts')
        self.assertLess(gradle.index('id("org.jetbrains.kotlin.android")'), gradle.index('id("dev.flutter.flutter-gradle-plugin")'))
        self.assertIn('android.builtInKotlin=false', read('android/gradle.properties'))
        self.assertIn('id("org.jetbrains.kotlin.android") version "2.4.10"', read('android/settings.gradle.kts'))
        self.assertIn('jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17', gradle)

    def test_phase08_provenance(self):
        unchanged = json.loads(read('docs/phase08_preserved_sha256.json'))
        changed = json.loads(read('docs/phase09_intentional_changes.json'))
        self.assertEqual(len(unchanged) + len(changed), 146)
        self.assertFalse(set(unchanged) & set(changed))
        verify_preserved(self, unchanged)
        for name, hashes in changed.items():
            self.assertNotEqual(hashes['before'], hashes['after'])
            verify_preserved(self, {name: hashes['after']})
        # All previously implemented Dart code, test sources, Firebase and assets retained.
        self.assertFalse(any(name.startswith(('lib/', 'test/', 'assets/', 'data/')) for name in changed))
        for name in ('firebase.json', 'firestore.rules', 'android/app/google-services.json', 'pubspec.lock'):
            self.assertIn(name, unchanged)

    def test_wrapper_restore_preserves_existing_and_properties(self):
        with tempfile.TemporaryDirectory() as tmp:
            src, dst = Path(tmp)/'source', Path(tmp)/'app'
            for directory in (src, dst):
                (directory/'gradle/wrapper').mkdir(parents=True)
            (src/FILES[0]).write_text('fixture shell')
            (src/FILES[1]).write_text('fixture batch')
            with zipfile.ZipFile(src/FILES[2], 'w') as jar:
                jar.writestr('org/gradle/wrapper/GradleWrapperMain.class', b'fixture, not executable')
            (dst/FILES[1]).write_text('original local batch')
            props = dst/'gradle/wrapper/gradle-wrapper.properties'
            props.write_text('original distribution URL')
            self.assertEqual(restore(src, dst), [FILES[0], FILES[2]])
            self.assertEqual((dst/FILES[1]).read_text(), 'original local batch')
            self.assertEqual(props.read_text(), 'original distribution URL')
            self.assertEqual(restore(src, dst), [])

    def test_wrapper_invalid_source_rejected_before_copy(self):
        with tempfile.TemporaryDirectory() as tmp:
            src, dst = Path(tmp)/'source', Path(tmp)/'app'
            (src/'gradle/wrapper').mkdir(parents=True)
            (src/FILES[0]).write_text('fixture')
            (src/FILES[1]).write_text('fixture')
            with zipfile.ZipFile(src/FILES[2], 'w') as jar:
                jar.writestr('not-a-wrapper', 'fixture')
            with self.assertRaises(ValueError):
                restore(src, dst)
            self.assertFalse(dst.exists())

    def test_local_rules_harness_isolated(self):
        config = json.loads(read('firebase.emulator.json'))
        self.assertEqual(config['firestore']['rules'], 'firestore.rules')
        self.assertEqual(config['emulators']['firestore'], {'host':'127.0.0.1','port':8080})
        self.assertNotIn('firestore', json.loads(read('firebase.json')))
        js = read('tools/rules_tests/rules.test.mjs')
        for phrase in ('demo-shopease-a3', 'FIRESTORE_EMULATOR_HOST', 'assertFails(failed.commit())', 'assertSucceeds(batch.commit())', 'createdAt.isEqual'):
            self.assertIn(phrase, js)
        self.assertNotIn('shopease-20cd4', js)
        self.assertEqual(js.count("\ntest('"), 19)

    def test_final_guides_and_deferred_submission(self):
        setup = read('docs/INSTALLATION_AND_FIREBASE.md')
        audit = read('docs/PHASE_09_FINAL_AUDIT.md')
        for s in ('flutter pub get', 'flutter analyze', 'flutter test', 'flutter build apk --release', 'firebase emulators:exec', 'restore_gradle_wrapper.py', 'shopease-<rollno>-v3.0.apk', 'debug signing'):
            self.assertIn(s, setup)
        for s in ('Step 1', 'Step 2', 'Step 3', 'Step 4', 'Step 5', 'Bonus', 'Git/report', 'No APK is included'.lower()):
            self.assertIn(s.lower(), audit.lower())
        self.assertIn('Final v3.0.0', read('README.md'))

    def test_archive_no_local_secrets_or_build_artifacts(self):
        forbidden = {'.git', '.dart_tool', '.gradle', 'node_modules', 'local.properties', 'key.properties', 'service-account.json', '.env'}
        for p in ROOT.rglob('*'):
            if p.is_file():
                self.assertFalse(forbidden.intersection(p.relative_to(ROOT).parts), str(p))
                self.assertNotIn(p.suffix.lower(), {'.apk', '.jks', '.keystore', '.p12'}, str(p))

if __name__ == '__main__':
    unittest.main(verbosity=2)
