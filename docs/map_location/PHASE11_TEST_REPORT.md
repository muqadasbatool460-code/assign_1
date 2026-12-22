# Phase 11 test report

## Executed in the authoring environment

| Check | Result |
|---|---|
| Phase 10 input SHA-256/ZIP CRC | PASS; exact 168-file Phase 10 archive |
| Original Phase 10 offline suite after intentional provenance/lock updates | 149 passed, 0 failed |
| New Phase 11 offline source checks | 10 passed, 0 failed |
| Combined offline suite | 159 passed, 0 failed |
| Preserved file SHA-256 across Phase 10 | PASS; 164 original files byte-identical, 4 intentionally changed as recorded in docs/phase11_intentional_changes.json |
| Python product catalogue dry run | PASS (8 products, no remote writes) |
| Node Firestore rules test JS syntax | PASS (syntax only) |

Run from the extracted ShopEase_Assignment3 directory:
    python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

New offline checks cover exact input and intentional change chain, dependency pins and original lock, fail-closed provider config, consent, map adapter source wiring and cache configuration, loading/error/retry generation cleanup, branded accessibility and existing settings, no map Firebase/GPS code, fake test source and no APK/private build artifact. They check source and design contracts, not actual provider traffic or Flutter compilation.

## Authored but not executed

- test/map_provider_test.dart: 5 unit tests for disabled/demo mode, provider validation and camera bounds.
- test/map_preview_test.dart: 7 widget tests using an injected fake renderer (consent, load state, zoom/reset, retry/generation, timeout/partial/disposal, provider change, dark compact view/attribution, settings route).
- test/raster_map_surface_test.dart: 1 widget test using actual flutter_map adapter with synthetic PNG tiles, pan and move without any public tile requests.
- Existing Flutter test files retained without modifications. User historically reported 122 passed on Windows before the map extension. Current 13 additional tests are not yet run; no claimed current Flutter test count.

## Unavailable and outstanding verification

Flutter/Dart and Android SDK/build tools are not installed in the authoring environment; `flutter pub get`, `flutter analyze`, `flutter test`, merged Android manifest, debug/release APK build, Dart formatting and actual widget rendering could not be run. No resolved map dependency graph or new lockfile is claimed. Firebase CLI/emulator dependencies remain unavailable; no live Firebase tests/deploy. No device/emulator or authorized live map provider was used; no public tiles were requested from automated tests. Real HTTP cache/headers/conditional revalidation, performance and visuals remain pending. API and candidate versions were reviewed via official package documentation; a separate published lock has this exact map/coordinate pair, but that does not constitute ShopEase dependency resolution.

## Windows reproducibility and acceptance gate

From project root with the user's working SDK (3.47.9 in supplied history):

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=demo

Keep the locally regenerated lockfile and capture any error output. Do not use --enforce-lockfile against this intentionally inherited distribution lock. Do not run global package major upgrades, change Firebase data or change AGP solely to silence existing warnings. Open the demo only on an Android environment when ready; Profile > Settings > Map preview > Open map. Verify manual gestures, buttons, attribution, loading/failure/retry, route back/logout, light/dark, no initial tile/GPS request, disabled mode, actual User-Agent/cache behavior with an authorized fixture, and network-off recovery. Verify original Home/Profile/Orders, checkout and notifications remain usable. Phase 12 may proceed at source-design level, but compilation/device acceptance is still outstanding until these tests genuinely succeed.

No GitHub push or live Firebase change. No APK generated in this phase.
