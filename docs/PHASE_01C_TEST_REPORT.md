# Phase 01C test report

## Executed offline checks

| Suite | Result |
|---|---|
| `python tools/check_baseline.py` | 10/10 passed |
| `python tools/check_phase01a.py` | 11/11 passed |
| `python tools/check_phase01b.py` | 10/10 passed (route expectations updated for real checkout) |
| `python tools/check_phase01c.py` | 10/10 passed |
| **Total** | **41/41 passed** |

These Python tests check source and configuration contracts, paths, seed assets/dry run, identity, unchanged source hashes, checkout form, delivery validators, idempotency source, order snapshots, owner scope, transaction read-before-write structure, stale quote handling, routing and reference rules. They do not execute Dart, Firestore transactions or security rules. 66 of the 74 Phase 01B files remain byte-identical; all original files remain present. Eight intended edits: README, reference rules, cart/checkout/landing screens, cart widget test, prior offline cart contract suite, and current report. The previous report is preserved as `PHASE_01B_TEST_REPORT.md`. The original Phase 01B ZIP's offline suites were also run before modifications (31/31 passed).

## Prepared Flutter tests — not executed

43 test cases total: 33 inherited (one cart route test updated for the form), 5 order model tests and 5 checkout widget tests. New tests cover delivery validation, exact money, immutable order lines, invalid/duplicate items, receipt matching, invalid form, successful receipt, stable retry ID/draft, changed cart and in-flight guard. Tests use fake order repositories and do not verify actual Firestore transactions. No new Flutter dependencies were introduced.

## Runtime blockers

Flutter, Dart, Android SDK, Gradle, adb and Firebase emulator tooling are unavailable. Java is present, but not sufficient for a Flutter Android build. No `flutter pub get`, `dart format`, `flutter analyze`, `flutter test`, `flutter build apk`, device or Firebase emulator/live validation was executed. Reference rules have not been deployed or validated by a rules emulator. The original Gradle wrapper recovery instructions remain in README. No APK supplied.

## Device/emulator acceptance checklist — pending

1. Run `flutter doctor -v`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run`. Verify login, signup, forgot password, catalogue and images, detail/add-to-cart, cart quantities, totals, removal and persistence. Build APK after tests pass.
2. With a dedicated test user and reviewed rules, add products and open checkout. Verify names, quantities and PKR line totals/subtotal. Check empty name, invalid phone, empty city/address errors. Valid delivery: name, phone 03001234567, city, street address.
3. Submit valid form, confirm only one order is created in `users/{uid}/orders/{orderId}` with correct delivery, snapshots, totalPaisa, itemCount, status and timestamp. Purchased cart documents should be deleted in the same commit. Confirm return to catalogue and order ID/total message.
4. Repeat tapping while submission is in flight; it must not start a second submission. Simulate network failure before commit: no order/cart deletion, no false success. Simulate lost response after commit, retry in same checkout: same receipt, no extra deletion. Process termination loses attempt ID; verify refreshed cart/order records before attempting again.
5. With two devices, change a quoted item's quantity or product price/name before submitting. Verify checkout rejects the stale quote and returns to a refreshed cart. Add a different item from another device: successful checkout must preserve that new item. Test two concurrent checkout attempts over the same cart items; only one should commit.
6. Test denied writes, cross-user access, order update/delete denial, offline/retry, small screen, rotation, keyboard, Back while busy and successful navigation. Reference rules verify envelope/ownership only; line pricing and totals are not a trusted backend invariant. Use isolated test data.
7. Confirm no notification or profile autofill until later phases. GitHub work remains deferred.
