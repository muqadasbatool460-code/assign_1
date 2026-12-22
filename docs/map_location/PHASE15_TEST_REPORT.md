# Phase 15 test report

## Executed in authoring workspace

| Check | Result |
|---|---|
| Phase 14 input archive SHA-256/CRC | PASS; 226 files |
| Inherited offline regressions/source checks | 191 passed (updated approved change expectations) |
| New Phase 15 offline checks | 11 passed |
| Combined offline suite | 202 passed, 0 failures |
| Phase 14 input preservation | 212 byte-identical files; 14 documented intentional changes |
| Product catalogue dry run | PASS; 8 products, no remote access or writes |
| Rules harness JavaScript syntax | PASS; syntax only |
| Output archive CRC/byte comparison and clean-extraction regression rerun | PASS |

Commands (from ShopEase_Assignment3):

    PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s tools -p 'check*.py' -v
    python3 tools/seed_products.py
    node --check tools/rules_tests/rules.test.mjs

Source checks confirm Phase 14 provenance, approved file changes, unchanged
checkout/order/native dependencies/branding, address-binding adapter, exact
transaction replacement/deletion and auth guards, UI selection and draft
invalidation, permission/config/demo guards, strict rule source validation,
legacy compatibility reference transitions and existence of new test files.
These are source and reference-oracle checks, not execution of Flutter code or
evaluation of Firestore rules.

## New automated test sources (not executed here)

| Test source | New cases | Coverage |
|---|---:|---|
| test/profile_location_binding_test.dart | 11 | Legacy/no-pin, trimmed binding, device/manual round trip, optional absence, invalid addresses/coordinates/keys, stale legacy address, exact matching, immutable serialization, zero and non-renderable points |
| test/profile_delivery_location_test.dart | 11 | Draft versus save/reload, cancel, edit/replace/remove, text invalidation, stale cleanup, save failure/retry, demo disabled, account-switch stale callback, invalid result, real reusable picker with fake renderer, dark/narrow scroll |
| tools/rules_tests/rules.test.mjs | 7 | Owner create/reload/replace/delete, old-client field merge and reconfirm, invalid pin fuzz matrix, exact address binding/length, owner/auth/metadata, unchanged malformed legacy, order boundary |
| Total new authored cases | 29 | 22 Flutter tests plus 7 emulator cases |

Previous 4 emulator cases remain in place (11 total). All prior Flutter test
sources are preserved. The user's historic Windows-reported 122-test run
predates this extension and is not claimed as a current runtime result.

## Not available in this environment

- Flutter and Dart executables unavailable; no pub resolution, Dart analyzer,
  Dart formatter or Flutter test execution.
- Android SDK unavailable; no debug/release APK, merged manifest or physical
  Android verification.
- Firebase CLI and local rules-unit-testing/firebase npm dependencies unavailable;
  Java is installed but the Firestore emulator is not installed. The 11 emulator
  cases have not run; node --check is syntax verification only.
- No real approved raster endpoint provisioned; no user GPS or native geocoder
  calls. Real provider/device and actual live rules compatibility outstanding.

## Local acceptance

1. flutter pub get, flutter analyze, flutter test, flutter build apk --debug.
2. Run isolated emulator command in MAP_LOCATION_PHASE15.md. Do not deploy.
3. On Android with approved map provider, verify the profile pin lifecycle:
   manual and GPS confirmation, manual address review, save, app restart/login
   and reload; cancel without writing, edit source and accuracy, direct address
   edit, removal, offline/save retry, denied permissions, dark mode, small
   portrait/landscape, logout during picker, sign-in as a different account.
4. Test existing text-only profile and a legacy address edit that leaves old
   pin metadata untouched. Verify stale pin hidden and clearing on save.
5. Before any actual live location writes: review live rules and approve an
   additive deployment separately. Never perform it from the demo test command.
6. Test previous catalogue/cart/checkout/order/settings/notifications flows.
   Phase 16 will implement saved-pin reuse at checkout and order snapshots.

No GitHub push, live Firebase writes or provider account changes.
