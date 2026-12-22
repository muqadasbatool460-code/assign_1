# Phase 14 test report

## Executed in authoring workspace

| Check | Result |
|---|---|
| Phase 13 input archive SHA-256/CRC | PASS; 211 files |
| Prior offline regression/source checks (phase-owned expectations updated) | 180 passed |
| New Phase 14 offline source/provenance checks | 11 passed |
| Combined offline suite | 191 passed, 0 failures |
| Phase 13 preservation | 198 files byte-identical; 13 documented intentional changes |
| Product seed dry run | PASS; 8 products; no remote access/writes |
| Firestore rules harness JavaScript syntax | PASS (syntax only) |
| Output archive CRC, file comparison and fresh extraction regression rerun | PASS |

Commands:
    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

The new source checks cover provenance, exact pins and lock, device/manual schema,
freshness/confirmation, one-shot recenter, lifecycle/session/manual override,
optional native lookup isolation, timeout/rate limit/stale-response guards, explicit
address review, preservation of shopping and map renderer, test/docs presence.
They are source checks, not Dart compilation or native runtime tests.

## Authored Flutter tests (not executed here)

| File | Count | Coverage |
|---|---:|---|
| phase14_delivery_selection_test.dart | 8 | Device/manual serialization, invalid accuracy/extras, readiness, fresh/expired fixes, manual provenance reset, demo isolation, reviewed versus stale address, immutable edit/cancel |
| address_lookup_controller_test.dart | 8 | Partial/deduplicated suggestions, explicit lookup, debounce cancellation, change candidate/late response, native busy after timeout, empty/offline/rate-limit, minimum interval/session gate, disposal |
| phase14_picker_widget_test.dart | 7 | GPS camera movement and accuracy, manual override of pending GPS, demo/disabled isolation, denied permission and session invalidation, address review result, explicit suggestion/typed text correction, compact dark portrait/landscape |
| Total | 23 | Fake map, device platform, session and address service; no real GPS/geocoding or public tile traffic |

All prior Flutter tests retained. The user's historical 122-test Windows success
predates the map/location extension and is not the result of a current SDK run.

## Outstanding verification

No Flutter/Dart or Android SDK/build tools are installed here. Flutter pub
resolution, analyze, test, formatting, merged Android manifest, native geocoder
behavior, Android interactive layout and GPS/camera rendering, APK creation,
Firebase emulator and live provider tests could not be performed.
Package APIs checked against official information; no dependency solver or
resolved lockfile claimed. The archive is complete source, not an APK.
Native geocoding may continue internally after UI cancellation/timeout; generations
discard stale results and lock overlapping calls until actual completion.
Configured map tile service and native geocoder operator approval must be supplied
locally. No new real provider provision, live network lookup or Firebase change.
No GitHub activity.

Local acceptance:
    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug

For actual GPS-to-map use, compile with the approved configured map flags and
optional SHOPEASE_GEOCODER_APPROVED=true described in MAP_LOCATION_PHASE14.md.
Verify on Android with approximate and precise permission, cancellation, offline,
suggestion ambiguity, manual address and all shopping regression flows.
