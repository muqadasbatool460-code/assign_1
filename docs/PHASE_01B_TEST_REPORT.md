# Phase 01B test report

## Executed offline checks

| Suite | Result |
|---|---|
| `python tools/check_baseline.py` | 10/10 passed |
| `python tools/check_phase01a.py` | 11/11 passed |
| `python tools/check_phase01b.py` | 10/10 passed |
| **Total** | **31/31 passed** |

The checks cover source/configuration contracts, import paths, identity and dependencies, product seed dry run and images, cart owner scope, server reads and catalogue price sourcing, transaction and deletion source contracts, quantity and subtotal source expressions, loading/retry/empty and checkout guards, reference rules, and 60 unchanged Phase 01A file SHA-256 hashes. The prior suite also verifies the 34 preserved Phase 00 files. These are offline source/data/configuration checks, not Dart execution or Firebase permission evaluation.

## Prepared Flutter tests (not executed)

20 inherited tests and 13 new tests (4 model unit tests, 9 cart widget tests), 33 total. New cases cover strict quantity parsing, integer paisa arithmetic, immutable contents, missing/malformed items, loading, changes and subtotal, minimum quantity, removal/empty state, retry, failed write, pending write guard, unavailable row, checkout navigation and disposal safety. Widget tests use a fake repository, not Firebase. They require the Flutter SDK to run.

## Runtime validation blocked

Flutter/Dart/Android SDK/Gradle/adb are unavailable. No `flutter pub get`, `dart format`, `flutter analyze`, `flutter test`, `flutter build apk`, device test or Firebase emulator/live test was executed. No APK or live integration success is claimed. The reference rules were not deployed. Original Gradle wrapper recovery instructions remain in the README.

## Manual acceptance checklist — pending

1. On a configured machine run `flutter doctor -v`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run`. Build the release APK after validation.
2. Verify sign-up/login/password reset/session restore/logout, catalogue refresh/product details and add-to-cart still work. Add one product twice; Firestore should contain one cart document with quantity 2.
3. Open cart from the app bar. Verify correct names, images, unit price, quantity and line totals. Increase and decrease quantities, check subtotal after each operation, and verify decrement is disabled at one.
4. Remove an item and then the final item, check the empty state, and return to shopping. Re-add and close/reopen the app; sign out/in and check the same user's persistent cart.
5. Test separate test accounts, concurrent increments/decrements, and denied/failed writes. Check that other users cannot access cart documents with reviewed live rules. Use only test accounts and products.
6. Test airplane mode and retry, missing or invalid catalogue product, broken image, small display and orientation change. Unavailable items must be removable and must block checkout.
7. Tap Checkout and verify the read-only summary matches the cart. Back returns to the refreshed cart. No order is placed until Phase 01C.

Historical reports: `PHASE_00_TEST_REPORT.md`, `PHASE_01A_TEST_REPORT.md`.
