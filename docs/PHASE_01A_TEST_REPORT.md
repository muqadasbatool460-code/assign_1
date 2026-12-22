# Phase 01A test report

## Executed offline validation

- `python tools/check_baseline.py`: 10/10 passed. Baseline placeholder assertion updated to check the intentional new catalogue. Identity, authentication contracts, branding, imports, XML/JSON/YAML, dependency versions, reference-only rules and release Internet permission checked.
- `python tools/check_phase01a.py`: 11/11 passed. Checks demo schema and PKR precision, PNG integrity and asset registration, seed dry run, incorrect project rejection, atomic non-overwriting seed source contract, catalogue fetch/navigation/state contracts, detail/cart source contracts, reference rules, image fallback, and SHA-256 verification of 34 unchanged Phase 00 files.
- `python tools/seed_products.py`: dry run listed eight products; no credentials, network or writes used.
- Archive CRC and complete extracted-file verification performed during packaging.

These are offline data/configuration/source checks, not Dart execution, Flutter compilation, live Firebase tests, or security rules evaluation.

## Prepared Flutter tests (not executed)

The eight inherited Phase 00 unit/widget tests remain unchanged. Added four product model/price-format unit tests and eight catalogue/detail widget tests using an injected fake repository and fake cart callback. They cover parsing, invalid input, formatting, loading, two columns, image fallback, empty state, retry, ID navigation, Back, missing product, add progress, failed add and disposal while a request is pending. Twenty Flutter test cases total are prepared; none have been run here.

## Blocked runtime validation

Flutter, Dart, Gradle, Android SDK and adb are unavailable in this environment. `flutter pub get`, `dart format`, `flutter analyze`, `flutter test`, and `flutter build apk` cannot be run. Firestore rules emulator and authorized live Firebase tests are also unavailable. No successful build, APK or live data operations are claimed.

## Manual acceptance checklist (not run)

1. Run `flutter doctor -v`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run` on a configured machine.
2. Verify original signup/login/forgot password/session restore/live greeting/logout; Back after logout must not return to the catalogue.
3. Verify existing products appear in two columns with the correct images/name/PKR price. Refresh and rotate; scroll and return from details. Use a test product with a missing image URL.
4. Tap a product and confirm detail ID, description and price; use a test product to verify missing-document handling. Confirm airplane-mode retry and successful recovery when network returns.
5. Add a test product once, then again; inspect only the test user's cart document for quantities 1 and 2 and the timestamp. Verify denied/offline writes do not display success, concurrent additions do not lose increments, and another user's cart is inaccessible with appropriate rules.
6. Verify release APK build and installed app Internet connectivity. Review current Firebase rules before deploying anything. Use a test project/account; never delete existing product records to test empty states.

See README for setup and reference rules. Phase 00 report is preserved in PHASE_00_TEST_REPORT.md.
