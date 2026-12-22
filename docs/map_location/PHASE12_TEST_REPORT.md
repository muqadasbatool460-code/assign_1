# Phase 12 test report

## Executed in the authoring workspace

| Check | Result |
|---|---|
| Phase 11 archive CRC and SHA-256 | PASS; 181 source files |
| Original offline regression/source and provenance suite | 159 passed |
| New Phase 12 offline source/provenance checks | 10 passed |
| Combined offline suite | 169 passed, 0 failed |
| Phase 11 file preservation | 178 byte-identical; 3 intentional changes, recorded before/after |
| Product seed catalogue dry run | PASS; 8 products, no remote writes |
| Firestore rules test harness JavaScript syntax | PASS; syntax only |

Commands from project root:

    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

The new offline source checks verify input provenance, validation and precision contract,
draft/confirmation state machine, demo isolation, map tap and marker wiring,
center and readiness gating, cancel/clear and responsive structure, preview entry,
dependency/permission/persistence preservation and presence of Flutter test sources.
They are source-level assertions, not a substitute for running Dart or Android.

## Authored Flutter tests (not executed)

- manual_pin_selection_test.dart: 7 tests for invalid coordinate inputs, geographic versus
  Mercator bounds, accurate serialization, explicit selection and one-shot confirmation,
  retry and clear, cancellation, scoped classroom data, disabled mode.
- manual_location_picker_test.dart: 6 widget tests with an injected fake map. Cover explicit
  tap selection/reposition, confirmation and edit/back cancellation, map-center control,
  stale callbacks/retry, typed delivery launcher, disabled provider and settings route,
  compact dark mode and rotation, provider change.
- raster_map_pin_test.dart: 1 actual flutter_map adapter widget test with synthetic in-memory
  PNG tiles, tapping to replace the marker and verifying a drag does not move the pin.

Total new Flutter tests authored: 14. Phase 11's 13 new Flutter tests and earlier tests
are preserved. Original Windows 122-test success reported before the map extension is
historical, not a claim about the current map build.

## Outstanding runtime checks

Flutter, Dart and Android SDK/build tools are not installed in the workspace.
No dependency solve, analyzer, Dart formatter, Flutter test, live Android rendering,
merged manifests, APK generation, actual tile traffic or Firebase emulator tests were possible.
No approved real tile provider or device/emulator was operated. No public tile requests
were issued for tests; no Firebase or GitHub changes were made.
Existing Phase 11 package pins and original lockfile are unchanged;
the locally regenerated lock and APK must be verified using the user's Flutter setup.
The Phase 12 responsive layout, asynchronous safety, and gesture fidelity have been
designed and test cases authored, but not proven by device/runtime execution.

## Local commands

On the user's Windows project, use the same Flutter SDK that built the earlier ShopEase APK.
Run from project root:

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=demo

If a device/emulator is available:
    flutter run --dart-define=SHOPEASE_MAP_MODE=demo

See MAP_LOCATION_PHASE12.md for exact navigation and PHASE12_IMPLEMENTATION.md
for manual acceptance criteria. No major dependency upgrade or GitHub push is required.
