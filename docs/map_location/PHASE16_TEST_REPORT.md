# Phase 16 test report

## Executed in authoring workspace

| Check | Result |
|---|---|
| Phase 15 input ZIP CRC/SHA-256 | PASS; 235 files |
| Prior offline regressions/source checks | 202 passed (approved change expectations updated) |
| Phase 16 new offline source/reference checks | 11 passed |
| Combined offline suite | 213 passed, 0 failures |
| Input preservation | 221 byte-identical files; 14 documented intentional changes |
| Product seed dry run | PASS, 8 products, no remote access/writes |
| Rules harness JavaScript syntax | PASS; syntax only |
| Output ZIP CRC, byte comparison, clean-extraction regression rerun | PASS |

Commands from ShopEase_Assignment3:

    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

Source checks cover scope/provenance, unchanged profile/renderer/cart/notification
transaction, optional order core payload, exact recursive receipt matching,
untouched-field autofill, picker cancellation/late-result isolation, locked
attempt retry, auth context, owner-only reference rule validation and isolated
test-harness coverage. These are not executed Dart or Firestore rules tests.

## Authored automated tests (not executable in this environment)

| Test source | New cases | Coverage |
|---|---:|---|
| test/order_location_snapshot_test.dart | 9 | Text-only and manual/device serialization, nested receipt equality, source/accuracy/coordinate changes, malformed and missing pins, strict integers/keys/list order, independent snapshots and required fields |
| test/checkout_location_test.dart | 17 | Saved pin, dirty-field and late profile races, cancelled and one-off picker, text-only, stale binding, locked retry, session invalidation, incomplete result, fake-map real picker route, dark/narrow form, in-flight profile and commit results |
| tools/rules_tests/rules.test.mjs | 4 net new (15 total) | Prior boundary case replaced with optional-order-pin acceptance; additionally atomic snapshot/cart/profile, invalid pin batch rejection, immutable owner-only orders, strict optional fields |

All prior Flutter test sources retained. The historical Windows 122-test
success was before the extension and is not a current Phase 16 runtime result.
Flutter tests authored this phase: 26. Rules suite: 15 total cases.

## Outstanding verification

No Flutter/Dart/Android SDK tools installed. Dependency resolution, Dart
format/analyzer, Flutter test execution, APK build, real Android GPS/map,
geocoder and UI acceptance remain outstanding. Firebase CLI/emulator and
rules-unit-testing/firebase npm dependencies were absent; only JS syntax
was checked. No compiled APK, live Firebase operation, provider setup or
real-device test is claimed. An actual approved configured tile service and
reviewed deployed rules remain prerequisites for real order pin writes.

Local verification:
1. flutter pub get; flutter analyze; flutter test; flutter build apk --debug.
2. Run local-only rules suite in MAP_LOCATION_PHASE16.md; no deployment.
3. On authorized Android test account/provider, verify saved pin autofill,
   one-off override and remove; verify direct text edits and cancel; inspect
   order receipt payload and confirm profile unchanged after order.
4. Verify text-only orders, no GPS permission, declined consent, geocoder
   unavailable, offline profile, corrupt/legacy pin, logout, ambiguous retry
   and changed cart. Verify cart totals and existing notifications.
5. Review actual rules separately, approve and deploy additive rules only
   when authorized. The new order pin field otherwise may be rejected.
6. Phase 17 will render stored order destinations without requesting GPS.

No GitHub push.
