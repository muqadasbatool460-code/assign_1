# ShopEase — Assignment 3 / Map & Location v3.1.0 release candidate

## Start here — Phase 19 handover

**Version 3.1.0+4 (release candidate, source package).** All Phases 00–19 are
packaged. Flutter/Android builds and real provider/Firebase/device acceptance
are still pending. Follow these current guides rather than historical commands:

- [Windows Android Studio installation and APK build](docs/map_location/PHASE19_WINDOWS_BUILD.md)
- [Map, GPS and delivery address user guide](docs/map_location/PHASE19_USER_GUIDE.md)
- [Firebase migration, verification and rollback](docs/map_location/PHASE19_FIREBASE_HANDOVER.md)
- [Release audit and test evidence](docs/map_location/PHASE19_RELEASE_AUDIT.md)
- [Release notes](MAP_LOCATION_PHASE19.md)

The build defaults to **maps disabled** (text checkout remains usable); a
public-landmark-only demo is available with an explicit build flag.
Actual private delivery pins and GPS-assisted map selection require an
approved configurable HTTPS tile provider. Native reverse lookup is optional
and separately approved. No provider account or live service was configured.
No APK is bundled. The existing Firebase client configuration, Android app ID,
navigation and branding are retained. No GitHub or live Firebase changes.

The remainder of this README is the historical Assignment 3 / Final v3.0.0
implementation record; the Phase 19 guides supersede its version, installation,
dependency, rules and acceptance details.

This extends the original Flutter Assignment 1 application with the Phase 01A Firestore product catalogue and product details. The original Assignment 3 release was 3.0.0+3. Phase 01B adds the persistent Firestore shopping cart, quantity editing, removal, exact subtotals and a checkout summary route. Phase 01C adds the delivery form, atomic order placement and cart clearing. Phase 02 adds the Home/Profile navigation host. Phase 03 completes Home catalogue ownership. Phase 04 adds the editable profile. Phase 05 adds persistent dark mode, native sharing, support email and Profile logout. Phase 06 adds native local order notifications. Phase 07 adds saved-profile checkout autofill and authenticated Orders history.

## Existing application

- Splash and Firebase session routing
- Email/password sign in, registration, password recovery and logout
- Firestore user profile creation and live greeting
- Original Material 3 navy/orange design; two-column catalogue, product detail and add-to-cart

The original Firebase project `shopease-20cd4` and Android package `com.example.assignment1` are retained. No remote Firebase or GitHub changes were made.

## Historical — open and run locally (v3.0.0)

**Recommended starting point:** [Final installation and Firebase setup](docs/INSTALLATION_AND_FIREBASE.md). Follow the final guide in preference to historical phase notes below.

1. Extract the ZIP. Open the `ShopEase_Assignment3` directory (the one containing `pubspec.yaml`) in Android Studio with the Flutter and Dart plugins installed.
2. Use a Flutter SDK providing Dart >=3.13.0 and <4.0.0, as required by the supplied dependency lockfile; the lockfile also declares Flutter >=3.38.4. Use `flutter --version` to confirm both. Install the Android SDK and an emulator or connect an Android phone; configure the Android SDK and a compatible JDK in Android Studio.
3. In the project terminal (run offline archive checks before dependency resolution if desired). **Phases 05 and 06 change pubspec.yaml; the inherited pubspec.lock is intentionally retained, not regenerated, because Flutter and package downloads are unavailable in the preparation environment. Run `flutter pub get` to resolve the four new packages and update the lockfile before building. Do not use `--enforce-lockfile` on this initial run.**

   ```sh
   flutter doctor -v
   flutter pub get
   flutter analyze
   flutter test
   flutter devices
   flutter run
   ```

4. The original repository intentionally ignored the Gradle wrapper scripts and JAR, and those files are absent from the supplied archive. Flutter tooling normally provisions these during an Android build. If your installation reports they are missing, generate a temporary Android Flutter project with your installed SDK and restore only `gradlew`, `gradlew.bat`, and `gradle/wrapper/gradle-wrapper.jar` from that project's Android directory. Keep this application's original `gradle-wrapper.properties`, Firebase configuration and Gradle build scripts; do not overwrite the project with `flutter create .`. On Linux/macOS, ensure `android/gradlew` is executable. Phase 09 explicitly applies the legacy Kotlin plugin to match the retained compatibility flags. See the final setup guide.
5. To test Firebase, use a test account on the existing project. Email/password authentication and Cloud Firestore must be enabled. Confirm existing security rules allow a signed-in user to create and read their own `users/{uid}` document. Do not deploy rules simply to resolve a permission error.
6. To build an APK after tests pass: `flutter build apk --release`. The supplied Gradle configuration signs release builds with debug credentials for local testing; use proper release signing if distributing later.

## Populate and test the catalogue

The app reads the existing Firebase project's `products` collection from the server. It does not silently insert sample documents or fall back to local dummy products. If the collection is empty, it shows **No products yet**. If reads are denied or the network is unavailable, it shows a retry action.

For a new catalogue, use the eight optional demo records in `data/products_seed.json`. They include original bundled illustrations (not product photographs). In Firebase Console > Firestore Database, create documents in `products` with each record's `id` as its document ID, `name` and `description` as strings, `price` as a number in PKR, and `imageUrl` as a string. Existing products can use HTTPS image URLs or the bundled asset paths. HTTP images may be blocked by Android network policy; use HTTPS. An absent/invalid image shows a fallback.

Optional command-line setup for an authorized Firebase administrator:

```sh
python tools/seed_products.py  # dry run only, no remote access
python -m pip install firebase-admin
# Configure authorized Google Application Default Credentials outside this repo.
# Only run the following when you intend to create missing demo documents:
python tools/seed_products.py --apply --project shopease-20cd4
```

The apply command creates missing documents only and skips existing IDs, never overwriting them. No credentials are supplied. It has not been run against Firebase. If the project already contains a catalogue, leave it unchanged; compare its schema to the fields above. Verify live rules allow catalogue reads and owner-scoped cart reads/writes before testing. Review the reference rules with the project owner; no deployment is performed by the app or script.

After signing in, select a product, verify its detail, tap **Add to cart**, and check `users/{yourUid}/cart/{productId}` in Firebase Console. A successful addition stores `productId`, `quantity`, and `updatedAt`; a second addition increments quantity. Open the cart using the shopping cart icon in the ShopEase app bar. The cart loads from Firestore, reads current product details and prices, and supports +/−, Remove, refresh and Checkout. Quantity cannot decrease below one; use Remove to delete the item. Checkout opens a summary and delivery form. Enter full name, an 11-digit Pakistani phone beginning with 03, city and street address. Reopen or refresh the cart to see changes made on another device. Test offline retry, empty catalogue (on a test project/collection rather than deleting real products), broken image URL, Back and logout. The product fetch intentionally requires server connectivity to make the manual's airplane-mode retry meaningful.

## Offline checks

Run `python tools/check_baseline.py` (Python 3 and PyYAML required) for ten source and configuration checks. These are not a substitute for `flutter analyze`, `flutter test`, or a device build. Run `python tools/check_phase01a.py` (also requires Pillow) for eleven catalogue checks. Run `python tools/check_phase01b.py` for ten additional cart source/configuration checks. Run `python tools/check_phase01c.py` for ten checkout checks. Run `python tools/check_phase02.py` for navigation source/configuration checks. See `docs/PHASE_00_AUDIT.md`, `docs/PHASE_01A_IMPLEMENTATION.md`, `docs/PHASE_01B_IMPLEMENTATION.md` and `docs/TEST_REPORT.md` for scope and results.

`firestore.rules` is the current Phase 08-hardened reference, intentionally not connected to `firebase.json` and not deployed. Review current live rules before adopting it. It permits authenticated catalogue reads and owner-scoped cart reads, additions, updates and deletion, in addition to the existing user profile permissions. It also permits owner-only order creation and reading, with immutable client orders. Other paths are denied by default. Do not replace broader live rules without review.

## Historical final status (Assignment 3)

All planned application source stages are packaged. Start with [Installation and Firebase setup](docs/INSTALLATION_AND_FIREBASE.md) and [Final release audit](docs/PHASE_09_FINAL_AUDIT.md). Android runtime validation, GitHub and the submission report remain deferred.

## Cart-specific setup and manual checks

The existing `users/{uid}/cart/{productId}` schema is unchanged: `productId`, positive integer `quantity`, and server `updatedAt`. No price is stored in this user-writable document. Live Firestore rules must permit the signed-in owner to read/create/update/delete these documents, and authenticated reads of `products`. The supplied rules add owner-only cart deletion; do not deploy over existing rules without checking all other application paths.

Test with a dedicated account: add a product twice, check quantity 2, increase/decrease, remove, reopen the app and sign in again to verify persistence. Test with two accounts and concurrent additions; verify one account cannot read or modify the other's cart. Disable the network and check the error/retry path. Missing or malformed product records are removable and block checkout until resolved. Subtotals use the currently loaded catalogue prices in integer paisa; no shipping charges or taxes are introduced at this stage. The server-read cart is intentionally online-only for confirmed edits. A device test is required for real Firebase permissions, transaction behaviour and persistence.

## Checkout and orders (Phase 01C)

Live Firestore rules must allow the authenticated owner to read/create `users/{uid}/orders/{orderId}` and read/delete their cart documents; catalogue reads are also required. The reference rules are not wired into `firebase.json` and have not been deployed. Review them with the owner, or test in an isolated Firebase project/emulator. Rules validate ownership, shape, delivery fields and order metadata, but **do not independently validate every line price or total against the catalogue**. This is a client-only classroom application, not a trusted payment/fulfilment backend. Do not use client-created totals as proof of payment. No payment processing or remote push notification service is introduced.

Place order checks the entered details and quoted items. A transaction reads the order attempt ID, all quoted cart documents and the corresponding catalogue records, then creates an immutable order and deletes only the purchased cart documents. If the quantity, name or price changed, or a quoted product is missing, the transaction aborts and the user must return to the refreshed cart. If another device added a different product after checkout opened, it remains in the cart rather than being silently deleted. An uncertain failure offers retry with the same ID and frozen form data while this checkout is open. A recovered order must match the original payload and will not delete any cart items again. The attempt ID is in memory only: after process termination, check the refreshed cart and Firestore order history before re-adding or retrying products. Success returns to the catalogue with the confirmed order ID and total. Phase 06 posts a local notification after the confirmed receipt, subject to device permission.

Order path: `users/{uid}/orders/{orderId}`. The document ID is the order identifier. Fields: `delivery` (name, phone, city, address), `items` (productId, name, quantity, unitPricePaisa, lineTotalPaisa), `totalPaisa`, `itemCount`, `status` (`placed`), and server `createdAt`. `itemCount` is the sum of quantities. Money is integer paisa. Checkout accepts 1–100 distinct products, each with 1–500 units, to bound document size, transaction work and arithmetic. No shipping fees or taxes are added, and Phase 07 automatically fills untouched checkout fields from the saved profile. Use `docs/TEST_REPORT.md` for device acceptance tests.

## Bottom navigation (Phase 02)

`ProductListScreen` is still the authenticated route opened by splash, login and signup. It supplies the same toolbar, cart route, logout handler, greeting stream and product repository to `MainNavigationHost` and `HomeScreen`. Home is initially selected; Profile now contains the Phase 04 editable form. A Material 3 NavigationBar with Home and Profile controls one IndexedStack; mounted tab content and selection are retained during ordinary rotation, rebuilds, and route pushes. Selection is in memory, not a saved preference across application termination. New authenticated sessions start at Home. The original catalogue stays functional under Home instead of being temporarily removed for the manual's placeholder exercise. Phase 03 has completed moving catalogue ownership into Home (see below). Successful checkout selects Home even if the cart was opened from Profile. Canceling or returning from cart retains the previous tab. No new dependencies or Firebase rules.

## Home integration (Phase 03)

Home now constructs ProductCatalogue from the injected repository and cart callback; the host no longer constructs the catalogue. Loading uses a FutureBuilder and server reads; retry and refresh start a new request, repository replacement discards stale responses, and leaving the screen is safe. Opening a detail passes the product document ID and a duplicate-route guard prevents rapid repeated pushes. The existing IndexedStack retains the catalogue and scroll position when switching Home/Profile and when returning from details. Explicit refresh may reset scrolling. The original theme, Firebase schema and cart/checkout behaviour are unchanged. Run `python tools/check_phase03.py` after the earlier check scripts. See `docs/PHASE_03_IMPLEMENTATION.md` and `docs/TEST_REPORT.md`. Historical preservation manifests are unchanged; earlier checks allow only the recorded intentional Phase 03 edits with before/after SHA-256 verification. Flutter runtime checks still require an installed SDK.

## Editable profile (Phase 04)

Sign in, open Profile, check the authenticated email and existing name, then edit name, phone (11 digits starting with 03), city and address. Name and phone are required; city/address are optional for profile but required for checkout. Save profile uses a server-confirmed merge transaction on `users/{uid}`. Existing email, createdAt and unrelated fields remain unchanged; if the entire document is missing, the transaction creates it with the authenticated email and recovery timestamp. Existing security rules are unchanged and must be reviewed in Firebase Console. A load failure hides the form until Retry succeeds; a failed save preserves entered data for retry. The IndexedStack retains form state through tab switching and rotation. External edits are retrieved on a new authenticated session, not automatically merged into an active draft.

Run `python tools/check_phase04.py` alongside earlier offline checks. See `docs/PHASE_04_IMPLEMENTATION.md` and `docs/TEST_REPORT.md`. Settings, dark mode and native sharing/support are now covered by Phase 05 below. No remote changes.


## Settings (Phase 05)

Open Profile and scroll below Save profile to Settings. The dark-mode switch uses `SharedPreferencesAsync` (`dark_mode` key), restored before `runApp`. The theme is device-wide, defaults to light, and remains saved after logout/restart. A failed preference write keeps the previous theme and displays an error. Navy/orange branding remains; dark surfaces use light-blue primary actions and readable foreground colours. Splash keeps its original navy branding. Theme changes do not create new authenticated routes.

Share ShopEase opens the native share chooser with `I shop on ShopEase. Try it!`. Contact support opens an installed email composer with subject `ShopEase help`. The default recipient `support@shopease.pk` is the fictional address in the manual. To test a real inbox, run `flutter run --dart-define=SUPPORT_EMAIL=your-address@example.com` (replace with your actual test email). The app does not send email itself. Missing email application or failed launch shows `No email app found`. Both toolbar and Settings logout share the Firebase sign-out handler and clear the authenticated route stack on success. Settings remain available even when the profile fetch fails.

New declared packages: shared_preferences ^2.5.5, share_plus ^12.0.2, url_launcher ^6.3.2. Existing Phase 05 dependency constraints remain unchanged; Phase 06 adds the native notification package and Android desugaring setup. The old lock is a starting point, not a resolved v3.0.0 lock. SDK compatibility must be checked after pub get. Run `python -m unittest discover -s tools -p 'check*.py' -v` on the extracted archive before running pub get or editing files. Hash checks are against the packaged source, so local changes (including a newly resolved lockfile) will require a new provenance manifest. See `docs/PHASE_05_IMPLEMENTATION.md` and `docs/TEST_REPORT.md`.


## Order notifications (Phase 06)

The Android-only `flutter_local_notifications` adapter is pinned to 20.0.0 (documented named initialize/show API). Android compile SDK is at least 35, target SDK at least 33, Java 17 retained, core library desugaring 2.1.4 enabled. Install the SDK platform used by Gradle. The manifest declares POST_NOTIFICATIONS and the monochrome shopping-cart drawable is retained for resource shrinking. No alarm, scheduling, reboot receiver or FCM service is required. Reference: https://pub.dev/packages/flutter_local_notifications/versions/20.0.0.

Sign in on Android 13+ with a fresh app install or cleared test app data. Allow or deny the permission prompt; the device preference records that it has been requested. A denial/dismissal does not repeatedly prompt on login or restart. Change permission later in Android Settings > Apps > ShopEase > Notifications. The Orders channel (`orders`, default importance) is created during initialization. For older Android versions the plugin does not show an Android 13 runtime prompt. Device-level/channel-level settings still control notification delivery.

Place an order using authorized test data. Only after the Firestore transaction returns a confirmed receipt, the order repository decorator dispatches an independent best-effort notification. It shows `Order placed` and `Order <id>: delivery in 3–5 days.`; a denied permission or plugin failure does not change the committed order, cart clearing or in-app confirmation. Tap the notification to open ShopEase; normal authenticated startup applies on cold launch. On a warm tap the visible authenticated host selects Home; if a detail/cart/checkout route is already open it remains intact instead of being forcibly popped. The payload is a generic Home action, not private order data. Auto-cancel removes the tapped notification.

Duplicate protection is device-local: same-order concurrent attempts are guarded in memory, and a SharedPreferencesAsync claim is written before posting. The claim is retained even if the native result is uncertain. This intentionally favors avoiding duplicate alerts over guaranteed delivery after a crash between claim and post. No notification replay queue, cross-device deduplication, remote push or exact delivery guarantee is included. Clearing app data removes the claim and permission history. Android's per-order notification tag and stable integer ID distinguish orders.

Run all offline checks before dependency resolution; then `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug` and the manual device checks in docs/TEST_REPORT.md. The inherited lockfile is not regenerated in this SDK-less environment. No GitHub or live Firebase operations were performed.

## Bonus features (Phase 07)

- Checkout loads the signed-in user's saved profile from the server on opening. It fills only untouched, empty delivery fields; manual edits (including an intentionally cleared field) take precedence, and order-specific edits never update the profile. Partial/missing profiles leave fields blank. Network failures offer manual entry or Retry profile. The existing validation and immutable retry draft still apply.
- The bottom bar now contains Home, Profile and Orders, retaining the original indices for Home and Profile. Orders is an authenticated read-only Firestore listener at `users/{uid}/orders`, sorted newest first by saved timestamp. The history receives updates even when another tab is selected, and distinguishes cached results from server results. The Refresh orders button resubscribes; it is not a forced server-only read.
- Tap an order to see its ID, creation time, status, saved product names, quantities, unit prices, line totals, total, and delivery information. Historical prices are not fetched from the catalogue. Malformed records are counted and omitted from the list rather than crashing; pending writes are omitted until confirmed.
- The existing owner-only order rules already permit history reads. Verify/deploy appropriate rules in your own authorized test project before live testing. No schema migration, new dependencies, or Firebase changes are required by this phase. History loads all orders for the signed-in user; production-scale pagination is outside assignment scope.
- All native and Flutter runtime checks still require a compatible Flutter/Android SDK and dependency resolution (`flutter pub get`); the lockfile has not been regenerated. See `docs/TEST_REPORT.md`.

## Phase 08 — compliance and hardening audit

All five mandatory functional steps and both bonus features remain in the source. Phase 08 adjusts responsive layouts and theme contrast, registration recovery, external auth-session invalidation, cart quantity limits and reference rules. See `docs/PHASE_08_AUDIT.md` for the manual-to-code acceptance matrix, outstanding device checks and the security boundary. The reference rules have NOT been deployed. The project is not a production payment system.

Build review: AGP 9.1.1 and Kotlin Gradle Plugin 2.4.10 meet the published newer Flutter minimums; Gradle 9.3.1 and Java 17 are retained. The inherited Android legacy DSL/Kotlin migration flags are deliberately retained for the older plugin set. Verify the actual installed SDK and plugin compatibility; no successful Gradle build is claimed. `pubspec.lock` remains inherited, not regenerated. Use a stable Flutter SDK that supplies Dart >=3.13.0. Restore missing wrapper files only as documented above. The audit did not change the Firebase project or package ID.

Run `python -m unittest discover -s tools -p 'check*.py' -v` before local changes. Then run `flutter doctor -v`, `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug`, and the device matrix in `docs/PHASE_08_AUDIT.md`. Do not deploy reference rules without reviewing existing data and testing rules in an isolated emulator/project. Phase 09 sets the final version to 3.0.0+3.

### Runtime Fix 01 (Flutter 3.47.9)
After the first local analyzer/test run, the notification adapter uses the named API and pins `flutter_local_notifications: 20.0.0`. Retry callbacks now assign futures inside synchronous block-bodied `setState` callbacks. Checkout tests target the outer form scroll view. Legacy Material imports are intentionally retained with a narrow import-level deprecation suppression, not a migration to standalone Material types. Run `flutter pub get`, `flutter analyze`, and `flutter test` after applying the patch. The local lockfile is not included in the overlay. See `docs/RUNTIME_FIX_01.md` for details.
