# ShopEase Assignment 3 — Phase 08 audit

Basis: `SMD_Assignment3_Student_Manual(2).pdf`, 20 pages; Phase 07 source archive (140 files). This is the existing Flutter app, not a rewrite to Java. Appendix B (p.20) authorizes the Flutter equivalents. All changes are local to the archive; no GitHub operation, live Firebase modification, deployment or purchase was performed.

## Assignment compliance and acceptance matrix

| Manual / marks | Source implementation and audit | Required on-device verification |
|---|---|---|
| Step 1, pp.4–6 / 15 | MainNavigationHost: NavigationBar, IndexedStack, Home/Profile and optional Orders; shared cart/logout toolbar; UID-keyed host | Default Home, tab switching, rotation, cart menu, logout, no duplicate pages |
| Step 2, pp.7–9 / 15 | Home owns ProductCatalogue; two-column default grid, server reads, error/retry, detail navigation, async guards; compact grid scrolls header | Products with images and PKR prices; detail Back; airplane-mode load failure/retry; rapid switches; ordinary scroll retention |
| Step 3, pp.10–12 / 20 | ProfileScreen + ProfileService; read-only Auth email; name, phone, city, address; merge transaction preserves registration metadata | Save and reopen, wrong phone, failed network, verify unchanged email/createdAt and saved fields in own Firestore doc |
| Step 4, pp.13–15 / 15 | Settings below profile; SharedPreferences, MaterialApp.themeMode, share_plus, url_launcher and shared sign-out | Dark mode survives restart; all pages legible; actual share sheet, support email and no-email-client handling; logout then Back |
| Step 5, pp.16–17 / 15 | Native local notifications after committed receipt; Android permission/channel, Orders, exact delivery text, stable IDs, app tap navigation, dedupe | Allow/deny Android 13+, order commit and cart clear, correct notification, tap/cold launch, automatic dismissal, permission denied still orders |
| UI / 5, p.19 | Retained navy/orange/light blue; improved contrast, widths, scrollability, price wrapping, bounded cart values | 320x568, 360x800, 800x400, tablet; light/dark; 1x and 2x font; keyboard visible; TalkBack; verify no overflow |
| Bonus / +5, p.19 | Profile autofill without overwriting manual input; Orders user-scoped live history and stored order details | Partial/no profile, late load, manual edits, order appears, newest first, immutable previous prices/address, account isolation |
| Git/report / 15, pp.2,18–19 | Explicitly deferred by user | Five required commits, branch, PR, release v3.0, one-page PDF with links, submission remain future work |

Assignment 1/2 prerequisites remain: splash, email/password signup/login/reset, authenticated landing, catalogue/details, cart, checkout and confirmed order creation. Test valid/invalid accounts, existing profile, duplicate adds, quantity changes, unavailable product removal, retry and stale price, no partial order/clearing, Back navigation. Firebase catalogue demo seed is opt-in; do not use real credentials for test data. The app source covers 85 application/UI marks plus optional 5, not an award of marks or runtime certification.

## Defects addressed

- Authentication: prevent repeated reset requests while active; after successful account creation but profile write failure, enter authenticated Home with recovery message instead of inviting duplicate signup. ProfileService already recovers a missing user document. If profile write failed before storing name, user must enter it in Profile. Signup cannot be backed out of via normal Back while creating an account. Align signup name limit with profile/checkout (120).
- Session: subscribe to authStateChanges in ProductListScreen; when previously bound UID signs out or switches, remove protected routes and return to Login or fresh account host. Cancel subscription on disposal. Guard checkout/receipt navigation against a route no longer current and guard post-order Home selection against changed UID.
- Cart: enforce 1–500 quantity across parser, model, transactions, button and reference rules; checkout can contain at most 100 distinct products. Excess/invalid existing rows can be removed. Capture synchronous repository exceptions as failed futures, not build-time failures.
- UI: preserve primary navy, orange, light blue. Explicit foreground/container color pairs, finite minimum button width, theme-aware disabled loading indicator. Center auth forms at a 520dp maximum; scroll splash in short landscape layouts. Catalogue retains normal two-column GridView and uses a scrollable sliver grid including refresh/warnings in short or large-font viewports. Greeting is compact. Orders notices and list share one scroll surface. Checkout and order detail price rows wrap rather than forcing a large trailing widget.
- Firestore rules: retain owner-scoped access and admin-only product writes, immutable order documents and server timestamps. Profile creation validates authenticated email, timestamp and allowed fields. Profile updates restrict affected keys to name/phone/city/address, validate type/length/phone, preserve registration metadata and unrelated legacy fields. Cart writes cap quantity at 500. The rules remain **reference only** and are not connected to automatic deployment.

## Security limitations and proposed isolated rule tests

Client-side transactions check current catalogue price/name and cart quantities, but Firestore rules cannot independently recompute arbitrary order arrays and verify all totals using this client-only design. Malicious clients could fabricate own order contents/totals. This is a demo, not a production checkout or payment backend. A trusted server is required before accepting money or fulfilling real orders. No new backend is added in Phase 08. Same-screen retry protection uses an immutable ID; no persisted checkout attempt across process death. Notifications are device-local at-most-once posting attempts, not guaranteed delivery across devices. Firebase auth state listener reacts to local auth events; remote revocation still requires Firebase token refresh/reauthentication. Cached data and Android lifecycle privacy need device tests.

Before adopting rules, test with an isolated Firestore emulator: anonymous product/profile/cart/order access denied; authenticated product read allowed and writes denied; owner create profile with matching token email/server time allowed, invalid email/phone/length denied; other UID denied; merge edits preserve existing email/createdAt; owner metadata changes denied; owner cart quantity 1 and 500 allowed, 0/501/wrong ID/nonexistent product denied; owner deletion of discontinued product allowed; cross-user order reads denied; own immutable order create/read allowed and update/delete denied. Test atomic transaction with missing product, changed price and denied write; verify cart is not cleared on failure. Reference rules may need migration review for historical malformed documents; never deploy them blindly to the live project. None of these emulator rules cases were executed here.

## Dependency review (documentation checked 2026-12-09)

- Existing Dart constraint >=3.13.0 <4.0.0 and inherited lock Flutter >=3.38.4 retained; choose installed stable Flutter that actually includes Dart 3.13 or newer. Current API uses AppBarThemeData: https://api.flutter.dev/flutter/material/ThemeData/appBarTheme.html
- share_plus 12.0.2 requires Java 17, Kotlin 2.2.0 or compatible, AGP >=8.12.1, Gradle >=8.13: https://pub.dev/packages/share_plus/versions/12.0.2
- flutter_local_notifications 19.5.0 requires compileSdk >=35 and desugaring; existing plugin pin, target >=33 and Java 17 retained: https://pub.dev/packages/flutter_local_notifications/versions/19.5.0
- shared_preferences and url_launcher constraints retained; no added packages. Package resolver must verify all transitive compatibility, including legacy Firebase plugins.
- AGP 9.1.1 and KGP 2.4.10 updated to documented newer Flutter minimums, Gradle 9.3.1 retained: https://docs.flutter.dev/release/breaking-changes/android-build-tool-minimum-versions
- Existing `android.newDsl=false` and `android.builtInKotlin=false` compatibility flags deliberately retained for inherited plugins; follow actual Flutter migration/build diagnostics if the installed version no longer supports legacy flags: https://docs.flutter.dev/release/breaking-changes/migrate-to-built-in-kotlin
- Missing wrapper scripts/JAR are inherited from original upload. Follow README recovery steps; do not overwrite Firebase configuration. Release signing is debug-only for assignment testing, not production distribution.
- No Flutter/Dart/Android SDK/Gradle executable in environment; pub.dev DNS resolution failed. Dependency resolution, analyzer, all Dart tests, Android APK and native/device/Firebase testing are blocked. No dependency lock entries were fabricated. Run pub get locally and review resulting lockfile; do not treat static checks as a build pass.

## Run locally after extracting

1. Before editing or pub get: `python -m unittest discover -s tools -p 'check*.py' -v` (requires PyYAML; seed dry run requires Pillow as documented in README).
2. `flutter doctor -v`; confirm Dart/Flutter and Java 17+; install Android platform required by compileSdk. Restore Gradle wrapper if missing.
3. `flutter pub get`, `flutter analyze`, `flutter test`, `flutter build apk --debug`; diagnose actual build failures. Run all acceptance matrix cases with Android emulator/phone and isolated Firebase test data. Include Android 13+ and a pre-13 device for notification behavior.
4. Check the prior phase reports for individual acceptance steps. Report actual failures rather than claiming unchecked cases passed. No GitHub tasks are performed until requested.
