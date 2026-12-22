# Phase 07 test report

Phase 06 baseline: 91 inherited offline source/configuration checks passed before changes. Phase 07 adds ten offline checks for source provenance, autofill wiring and draft safety, three-tab state retention, UID-bound history, stored-order parsing and sorting, loading/error/cache handling, detail navigation, inherited checkout and notification integration, and prepared tests. These checks do not execute Dart, Flutter or Firestore. Earlier source-contract assertions were updated for the new destination and checkout constructor parameters; historical checksum manifests remain intact.

15 additional Flutter tests (5 model, 5 Orders widget, 5 checkout autofill widget) bring the prepared suite to 115 cases. They cover exact saved prices, newest-first ordering, invalid records, empty history, error retry, cached state, detail Back navigation, live updates, repository changes, autofill, partial profiles, manual edits, late responses, retry and disposal. The inherited navigation fixtures now supply a third destination. No Flutter tests were executed because Flutter/Dart/Android SDK and Gradle tooling are absent. Dependency resolution, analyzer, APK build, physical device and Firebase integration remain unverified.

## Device acceptance checklist

1. Run offline checks on the archive before modifying any files; then follow README for `flutter pub get`, `flutter analyze`, `flutter test`, and APK build.
2. Save a valid profile and open checkout: confirm all four fields fill. Change an address and submit; the original profile must remain unchanged. Verify partial profile fields and failed network reads allow manual entry. Enter values before the load completes; late data must not overwrite them, including deliberately cleared fields.
3. Confirm Home/Profile/Orders tabs, rotation, cart access and logout. Place an order and verify order confirmation, cart clearing, notification and the new record appearing in Orders. Check newest-first ordering, date, status, ID and exact stored totals. Open details and compare saved item prices, quantities and delivery data with Firestore. Edit the catalogue/profile and confirm historical order details do not change.
4. Test empty history, cached/offline history, retry and a malformed record in an isolated demo environment. Use two accounts and verify each sees only its own order history, logout clears protected screens and switching accounts does not leak previous tab data. Verify actual live owner-only rules separately.
5. Repeat Phase 06 notification, dark mode, sharing, email and prior shopping regression checklist. No live Firebase data/rules were changed. No GitHub actions.

## Executed results

Executed: 101 offline checks (91 inherited + 10 Phase 07), all passed. Product seed dry run passed (8 products, no remote access). All 128 Phase 06 files remain present; 116 are byte-identical and 12 intentionally updated. See packaged offline checks: `python -m unittest discover -s tools -p 'check*.py' -v`. Run before dependency resolution or changing source files because hashes verify the packaged archive. The dependency lockfile remains inherited and unresolved.
