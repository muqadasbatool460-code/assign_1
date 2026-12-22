# Final release audit — ShopEase Assignment 3 v3.0.0

Input: `ShopEase_Assignment3_Phase08.zip` (146 files). Assignment basis: `SMD_Assignment3_Student_Manual(2).pdf`, 20 pages, including Appendix B's Flutter implementation. Version updated to 3.0.0+3; Android obtains versionName/versionCode from Flutter. No new application features outside the approved plan. The Flutter/Dart business code, Firebase identity, Android package, brand assets, and reference rules are unchanged from Phase 08. The source declares all 85 application/UI marks' requirements and optional +5 bonus; this is not an awarded grade or verified runtime result.

| Manual requirement | Source implementation | Verification remaining |
|---|---|---|
| Step 1 pp.4–6 (15) | MainNavigationHost, NavigationBar, IndexedStack, authenticated toolbar | Rotation, tab state, cart and logout |
| Step 2 pp.7–9 (15) | HomeScreen, ProductCatalogue, ProductDetailScreen, FirestoreProductRepository | Grid, Back, offline retry, rapid tab changes |
| Step 3 pp.10–12 (20) | ProfileScreen, ProfileService, validated merge preserving email/createdAt | Save/reopen, invalid phone, owner isolation, network errors |
| Step 4 pp.13–15 (15) | SettingsSection, ThemeSettings, SharedPreferencesAsync, SharePlus, mailto, shared logout | Restart persistence, theme all routes, native share/mail, no email client, Back after logout |
| Step 5 pp.16–17 (15) | OrderNotifications, Android adapter, receipt decorator, Orders channel, permission | API 33+ allow/deny, notification after success only, tap/cold start, dismiss, duplicate handling |
| UI p.19 (5) | Material 3 ShopEase brand, theme-aware surfaces, compact scrolling, bounded widths | Small phone/landscape/tablet, keyboard, light/dark, large font, no overflows |
| Bonus p.19 (+5) | Checkout saved-profile autofill, OrdersScreen, OrderDetailScreen | Late autofill, preserve manual edits, newest first, immutable prices, multi-account isolation |
| Git/report pp.18–19 (15) | Deferred at user request | Branch/commits/PR/release/report/classroom |

Prerequisite audit: Splash, Login, Sign up, password recovery, products, details, cart, checkout and atomic order transaction all remain. No application Dart code was modified in Phase 09. The app is Android-targeted (no web/iOS project directory). Existing demo seed data and all 122 prepared Flutter test cases remain included. See Phase 08 audit for detailed previous fixes and device testing.

## Final packaging changes

- Corrected version and README status. Updated the old version assertion. Historical reports and checksum manifests retained; Phase 09 manifests document every intentional change.
- Explicitly apply `org.jetbrains.kotlin.android` before Flutter's Gradle plugin. The previous app script used `kotlin.compilerOptions` and a Kotlin MainActivity while `android.builtInKotlin=false` and no explicit Kotlin plugin application. Keep KGP 2.4.10, AGP 9.1.1, Gradle 9.3.1 and legacy compatibility flags because older Firebase/plugin versions remain. This is a source configuration correction, not a proven build. The upstream minimums are documented at https://docs.flutter.dev/release/breaking-changes/android-build-tool-minimum-versions and migration guidance at https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin/for-app-developers. Actual dependency/SDK compatibility remains to be verified.
- Added local wrapper-restoration utility, with fixture-based Python tests. The missing original wrapper scripts/JAR could not be obtained in this environment; no fake wrapper was inserted. The helper takes trusted local files only and does not touch Gradle configuration.
- Added installation and Firebase guide, opt-in local-only emulator configuration and four prepared rules-test groups. The normal firebase.json, existing Firebase configuration and rules are byte-identical. No rules deployment or live reads/writes occurred.

## Residual limitations

Flutter/Dart SDK, Android SDK, Gradle and Firebase CLI/emulator are not available. Network DNS resolution for Flutter storage failed. No dependency resolution, Flutter analyzer, Flutter tests, Android build, emulator rule execution or device rendering/delivery testing was possible. JDK 21 is present but insufficient on its own. The old lockfile is deliberately not regenerated. Use the setup guide and regenerate it locally. The APK output is conditional and no APK is included. Release signing remains debug-only. Client-created orders are not trustworthy production payment records: rule validation does not independently verify every line's price. Notification deduplication is device-local; retry IDs are not persisted across checkout termination. See Phase 08 audit. These limitations are not disguised as passed tests.

## Final device acceptance checklist

Use an authorized test account and preferably a separate test environment for destructive scenarios. Do not delete actual catalogue records or expose existing private data.

- [ ] Fresh install, splash, signup, existing account login, invalid credentials, password reset, logout; verify Back cannot reopen protected content.
- [ ] Home and Profile tabs, Orders tab, ordinary rotation, cart from each tab, repeated navigation, asynchronous tab switches, compact landscape and large text.
- [ ] Products load with images/prices; details and Back; missing images fallback; airplane mode error/retry; empty catalogue on isolated test data.
- [ ] Add duplicate product, quantities 1–500, remove, persisted cart on relaunch, subtotal matches integer paisa, unavailable product removal.
- [ ] Invalid checkout fields, profile autofill (partial/late/error), preserve manual input, order success and ID, cart clearing, failed order and stale quote, same-attempt retry.
- [ ] Profile email read-only, editable name/phone/city/address, invalid phone, merge preserves email and creation timestamp, reopen saved values, Home greeting updates.
- [ ] Dark mode survives app restart and logout, readable light/dark all screens, native sharing, email subject/recipient, no email client fallback.
- [ ] Android 13+ permission allow and deny; Orders channel; successful order notification only; notification ID/message, warm and cold tap, automatic dismissal, no duplicate for same receipt; order succeeds when notifications denied.
- [ ] Orders history newest first, details and old prices/address unchanged after catalogue/profile update, cached indicator, no other user's records; sign out/account switch clears previous routes.
- [ ] Execute isolated rules suite, including failed batch retains cart, before reviewing deployment. Verify APK metadata/version and installation on device.

No GitHub actions, live Firebase changes, releases or submissions were performed.
