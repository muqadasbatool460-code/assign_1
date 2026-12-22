# Phase 10 — baseline audit & readiness

## Input and integrity

The source is the previously saved, combined `ShopEase_v3.0.0_RuntimeFix01_Complete_Baseline.zip`, from this conversation only. SHA-256: `47b56ea735fcba9a34f3b77de2c9efd729d633a1f6558ff91e653c884968a383` (393541 bytes; 159 original files). The Runtime Fix 01 overlay is already present. Its notification package pin is 20.0.0 and its historical provenance file is `docs/phase10_intentional_changes.json`. The map/location preparation is namespaced under `docs/map_location` to avoid conflict. Every original source, platform config, asset, rule, existing test, and document remains byte-for-byte unchanged. Baseline hashes are in `phase10_baseline_sha256.json`. New files only. The release is not bumped until Phase 19.

## Existing architecture and smoke-test inventory

| Existing area | Source / behavior | Map/location integration and regression obligation |
|---|---|---|
| Startup / theme | main.dart initializes Firebase, theme settings and order notification service; AppTheme navy #172A5A, orange #F4AB3E, blue #9DBBE3 | No future GPS startup prompt or hidden map network request. Keep both themes and notifications. |
| Session / tabs | screens/product_list_screen.dart binds repositories and key to authenticated UID; auth listener clears protected routes on change; MainNavigationHost retains Home/Profile/Orders | Inject map/location adapters per protected route/session, never a global selected pin. No fourth tab. Logout/account switch invalidates all drafts. |
| Login / signup | login_screen.dart, sign_up_screen.dart, splash_screen.dart, auth_validators.dart | Keep email/password and reset flows. No location prerequisite for sign-in or signup. |
| Catalogue / details | home_screen.dart, product_catalogue.dart, product_detail_screen.dart, product_service.dart | No dependency on maps; maintain Firestore product paths and retry behavior. |
| Cart | cart_screen.dart, cart_service.dart, cart_item.dart | Preserve item operations, pricing and checkout availability. |
| Profile | UserProfile (name/phone/city/address), ProfileScreen, ProfileService | Profile uses session-bound server read + transaction merge, preserving auth email/createdAt. Optional pin and explicit remove later; exact address binding guards old-client edits. |
| Checkout | CheckoutScreen, DeliveryDetails, OrderDraft | Existing per-field dirty tracking, profile request generation, immutable draft and stable attempt ID. Extend as one address-plus-pin group; freeze all delivery data before order attempt. |
| Place order | OrderService, NotifyingOrderRepository | Transaction reads authoritative current cart/products, validates quote, creates order + deletes purchased cart atomically. Recovered attempt matches saved data; current comparison is shallow and must become deep only when nested location exists. Existing local notification duplicate claim stays. |
| History | SavedOrder.fromMap, OrderHistory, FirestoreOrderHistoryRepository, OrdersScreen, OrderDetailScreen | Owner-specific stream, local sort, pending writes ignored. Optional malformed pin must not hide an otherwise valid order. Text fallback, immutable read-only historical pin. |
| Settings | settings_service, settings_actions, settings_section, android_order_notifications | Keep native share/email, persistent dark mode, auth logout, existing Orders channel and native notification navigation. |
| Access control | firestore.rules (reference, not live deployment), firebase.emulator.json | Existing rule allowlists prohibit new fields. Future additive schema changes need isolated rules tests and separate owner approval before live writes. |
| App package | com.example.assignment1; Firebase shopease-20cd4 | No rename, new Firebase project, key regeneration, privileged credential or GitHub work. |

## Baseline configuration facts

- `pubspec.yaml`: Dart >=3.13.0 <4.0.0; version 3.0.0+3.
- User's successful Windows environment in this chat: Flutter 3.47.9, Dart 3.13.7, Android SDK 37, bundled Java 25; Android Studio previously also invoked C:\flutter. Use one SDK consistently; the successful terminal SDK was D:\FlutterDev\SDK\flutter.
- Android compileSdk maxOf(flutter.compileSdkVersion, 35); targetSdk maxOf(flutter.targetSdkVersion, 33); minSdk comes from Flutter. AGP 9.1.1, Gradle 9.3.1, Kotlin 2.4.10, Java/Kotlin target 17, desugaring enabled; AndroidX true. Legacy DSL/Kotlin flags retained, matching the tested build.
- Main manifest currently declares INTERNET and POST_NOTIFICATIONS only. All location declarations are deferred until Phase 13. No unrelated manifest changes.
- Source lockfile is the original distribution lock, NOT the user's post-fix locally resolved lock. The four direct plugins shared_preferences, share_plus, url_launcher, flutter_local_notifications are absent from that lock; run normal flutter pub get, not --enforce-lockfile on the first run. Existing Firebase pins resolved to 3.15.2/5.7.0/5.6.12 in the provided log.
- Source omits generated wrapper executables/JAR and local.properties; refer to docs/INSTALLATION_AND_FIREBASE.md. Do not run flutter create over this application.
- Reference rules are only linked via firebase.emulator.json; normal firebase.json does not deploy rules. No actual Firebase access this phase.
- Release signing retained from baseline (debug signing, suitable only for assessment/testing). No published production release promised.

## Risk register & controlling gates

| Risk | Phase / mitigation |
|---|---|
| Plugin solver/AGP/Kotlin conflict or new transitive package requirements | 11/13/14: add one package group at a time, review resolved lock, run analysis/tests/APK before advancing. Do not wholesale change Firebase or Gradle just to silence warnings. |
| Community tile-service constraints or no live/paid account | 11: configurable renderer, explicit student demo only; verify attribution, cache, headers, errors and data policy. Approved live tile provider needed for actual customer delivery map use. |
| Permission denied, revoked, approximate, GPS off, timeout | 13/14: explicit one-shot retrieval with bounded timeout, user-reviewed pin, manual fallback, settings action. |
| New fields rejected by reference rules | 15/16: additive owner rule changes and isolated demo emulator tests before any authorized live migration. |
| Stale pin after edit by v3.0 client | 15/16: profile pin address binding; new readers ignore mismatch; permit old writers to preserve unchanged stale data; clear or reconfirm on new save. |
| Ambiguous order retry compares nested maps incorrectly | 16: deep structural comparison of exact frozen snapshot; do not silently replace pin on same attempt; preserve atomic cart checks and notification behavior. |
| Android, Firebase and provider actual runtime not verified here | 11 onward and final 18/19 acceptance: compile/test on user's SDK; explicit real-device/emulator acceptance and Firebase permission checks. |

## Scope boundaries

No background location permission, persistent tracking, rider dispatch, ETA/route calculation, multilateral public location sharing, paid service, new tab, bulk migration, changes to active rules, extra dependencies, or changes to existing application code in Phase 10. No APK generated here; test evidence reflects the actual execution environment rather than assumed success.
