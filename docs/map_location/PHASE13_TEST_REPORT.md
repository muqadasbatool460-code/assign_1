# Phase 13 test report

## Executed in the authoring workspace

| Check | Result |
|---|---|
| Phase 12 input archive SHA-256 and CRC | PASS; 195 files |
| Retained regression/source checks (superseded phase-only dependency/permission assertions updated) | 169 passed |
| New Phase 13 offline source and provenance checks | 11 passed |
| Combined offline suite | 180 passed, 0 failed |
| Phase 12 byte preservation | 187 unchanged, 8 intentional source/manifest/dependency/check changes |
| Product catalogue dry run | PASS; 8 products, no remote access or writes |
| Firestore rules harness JS syntax | PASS (syntax only) |
| Complete output ZIP CRC, file comparison, clean-extraction offline rerun | PASS |

Commands:
    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

The source checks cover exact provenance, dependency pins and inherited lock,
coarse/fine declarations and removal guards, no startup/map acquisition,
permission flow, one sample with bounded cancellation, freshness/accuracy, session
invalidation and generation, manual fallback, privacy and preserved app/rules.
These are source-level checks, not native runtime tests.

## Flutter tests authored (not executed)

| File | Tests | Coverage |
|---|---:|---|
| device_location_fix_test.dart | 4 | Numeric bounds, precision vs accuracy, invalid estimates, 60-second age and future clock skew |
| location_service_test.dart | 18 | No startup, unsupported/unknown, granted/approximate, denial/permanent denial, settings, service off and service change during permission, timeout, error mapping, invalid fix, precision unknown, duplicate/late samples, cancellation, background/resume, logout during sample or permission, dispose |
| device_location_screen_test.dart | 8 | Explicit action, approximate UI and clear, blocked/settings, service off/settings, manual fallback with cancellation, back cancellation, session clearing, compact dark/landscape, settings entry |
| Total | 30 | Injected device platform and session fakes; no native GPS or public tile traffic |

Prior Flutter tests remain in the source archive. Their runtime results have not
been reconfirmed, and prior Windows +122 results predate the map extension.

## Unavailable runtime verification

Flutter/Dart and the Android SDK/build tools are not installed in this authoring
workspace. No pub solver, analyzer, Dart formatter, Flutter test execution,
native merged-manifest verification, Android widget rendering, actual Android
permission/GPS behavior, or APK build was possible. Firebase CLI/emulator
execution and any live provider/device access were unavailable. No claim that
native permission behavior, dependency compatibility, layout or cancellation has
been proven on Android. The plugin pin is metadata reviewed, not resolved into
a new lockfile. No live Firebase changes or GitHub pushes.

## Local acceptance gate

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug

To launch on a connected Android runtime:
    flutter run

No tile provider is needed for Phase 13 device location. For Phase 11/12 public
landmark practice only, add --dart-define=SHOPEASE_MAP_MODE=demo.
Follow MAP_LOCATION_PHASE13.md and PHASE13_IMPLEMENTATION.md. Check the merged
Android manifest and real API 31+ approximate/precise choices, service disabled,
denial, permission settings, timeout, background and actual native cancellation.
Do not treat the source ZIP as an APK or an already verified Android build.
