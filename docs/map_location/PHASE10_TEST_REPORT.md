# Phase 10 validation report — 21 December 2026

## Executed in the preparation workspace

| Check | Result |
|---|---|
| Input archive CRC and SHA-256 | PASS; digest 47b56ea735fcba9a34f3b77de2c9efd729d633a1f6558ff91e653c884968a383, 159 files |
| Existing offline Python checks before changes | 119 passed, 0 failed |
| New Phase 10 Python contract/provenance checks | 30 passed, 0 failed |
| Full offline regression suite (existing + new) | 149 passed, 0 failed |
| Preservation of all original 159 files | PASS, per-file SHA-256 equality vs input |
| Catalogue dry run | PASS, eight demo products; no remote access/writes |
| Isolated rules test JS syntax via node --check | PASS; syntax only, not actual emulator execution |

Commands (from ShopEase_Assignment3 root; use python or py -3 on Windows):

    python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

New checker covers original file integrity, retained IDs/theme/tabs, unchanged dependencies and permissions, isolated rules config, approved-mode provider plan, foreground permission policy, optional location, coordinate/accuracy numbers and bounds, malformed maps, stale binding, legacy updates, explicit removal, profile-only binding, order optional pin, deep comparison of nested receipt fields. It is a **Python design/reference oracle only**, not evidence that Flutter/Dart implementations or Firestore rules already enforce these future features.

## Not available in the current environment

| Test | Status / reason |
|---|---|
| flutter pub get / exact candidate resolution | NOT RUN: Flutter and Dart absent; possible transitive dependencies require real SDK solver. No dependency changes this phase. |
| flutter analyze and flutter test | NOT RUN: Flutter SDK absent. |
| Gradle Android debug/release build and manifest merge | NOT RUN: Flutter and Android build toolchain absent; local SDK and wrapper generated on original device not in archive. |
| Firestore emulator actual rules execution | NOT RUN: Firebase CLI/emulator and installed rule test Node dependencies absent. Node 24.24.0 and OpenJDK 21.0.13.1 present; Java/Node alone cannot execute the emulator tests. No live fallback. |
| Android runtime permissions, live map/lookup, device GPS, live Firebase | NOT RUN: no Android device/emulator/approved live provider; features are not yet implemented. |
| GitHub push or live Firebase deploy | NOT PERFORMED (explicitly excluded). |

Previous Windows evidence supplied by the user for the original fixed 3.0 application: flutter analyze reported no issues, flutter test reported 122 passed, both debug and release APK builds succeeded (release 51.7 MB). Those are historical results, not fresh Flutter tests or a new APK. This phase changes only design/audit docs and offline checks, so all original application source is frozen. The user may run Flutter regression commands locally when ready; no device required to compile/test, but real permission/GPS/map and Firebase acceptance must be validated later.

## Reproduction on user's Windows SDK, prior to Phase 11 package integration

Use the existing consistent SDK path. Extract this archive in a separate folder or back up local project; no need to overwrite working local.properties, generated wrapper, or the user's resolved lockfile. Open ShopEase_Assignment3 (pubspec.yaml directory). Run:

    flutter --version
    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug

Do not run major dependency upgrades or flutter create over the working app. A successful compile does not test physical GPS. Phase 11 must resolve candidate packages and run actual map-related tests; Phase 13 must inspect merged Android permission declarations; Phases 15/16 must port reference vectors to real Dart and isolated rules tests; Phase 18 must perform final regression matrix. Phase 19 handles version bump and APK release if supported.
