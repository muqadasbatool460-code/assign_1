# Phase 17 test report

## Executed in authoring workspace

| Check | Result |
|---|---|
| Phase 16 input ZIP CRC and SHA-256 | PASS; 243 original files |
| Previous offline checks | 213 passed |
| New offline checks | 10 passed |
| Full combined offline suite | 223 passed, 0 failures |
| Input preservation | 233 byte-identical files; 10 documented intentional changes |
| Catalogue seed dry run | PASS; eight products, no remote writes |
| Firestore rules harness JavaScript syntax | PASS; syntax check only |
| Output ZIP CRC and clean-extraction offline regression | PASS |

Commands from ShopEase_Assignment3:

    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

Offline checks inspect the file/hash lineage, strict optional-pin read,
history and map UI structure, privacy gates, session propagation and
unchanged checkout/order transactions, branding, rules and dependencies.
They are not executed Dart tests, device UI tests or Firestore rule tests.

## Authored tests (execution pending Flutter SDK)

| Source | New cases | Coverage |
|---|---:|---|
| test/order_historical_location_test.dart | 9 | Legacy/manual/device records, corrupt optional field fallback, required-field validation, snapshot independence, boundary validation, external URL contract |
| test/order_historical_location_widget_test.dart | 12 | Legacy/corrupt fallback, consent-gated immutable map, pan/recenter/retry, demo/disabled isolation, provider/destination change, external cancel/confirm/failure/single-flight, session invalidation, Orders navigation, compact dark mode |

All previous Flutter tests remain included. The earlier Windows 122 passing
Flutter tests were before the map/location extension and are not Phase 17
runtime evidence. The existing 15-case local Firestore rules test harness
remains unchanged.

## Pending checks

The workspace does not contain Flutter, Dart, Android SDK/Gradle build
toolchain, Firebase CLI/emulator or the rules harness npm dependencies.
Accordingly flutter pub get, analyzer, Flutter test execution, APK builds,
emulator security rules, actual Android UI, real GPS/provider behavior and
live external app launch have not been verified here. No APK is included.

For local acceptance, run the build and emulator commands documented in
MAP_LOCATION_PHASE17.md and MAP_LOCATION_PHASE16.md. Using an authorized
test account and approved tile provider, place a test order with a confirmed
pin, then change the saved profile address/pin. Confirm the original order
still displays its original address and pin. Verify text-only orders,
malformed pin fallback, disabled/demo configured modes, tile errors and
retry, declined external consent, no suitable external app, session expiry
during the map and dialog, notification taps, and the existing checkout/cart
and profile workflows in light/dark and compact layouts. Phase 18 is the
security, privacy, performance and UI regression audit.

No live Firebase writes, provider requests, GitHub push or deployment.
