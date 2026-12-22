# ShopEase — Map & Location Extension Master Plan v1.0

Prepared 21 December 2026 for Rao Muhammad Faisal (23-CS-21).

## 1. Approved starting point, scope and assumptions

Start from the Flutter Assignment 3 application in this chat only. Combine the complete `ShopEase_Assignment3_Final_v3.0.zip` with the root-relative overlay `ShopEase_v3.0_Runtime_Fix01_Patch.zip`. The consolidated starting point is `ShopEase_v3.0.0_RuntimeFix01_Complete_Baseline.zip`. No earlier phase or native Kotlin Assignment 3 archive is substituted. The consolidated archive is a byte-for-byte merge of the two input archives, including the original lockfile (resolve it locally using `flutter pub get`). No map or location functionality has yet been implemented.

- Existing application: Flutter, Firebase Authentication and Cloud Firestore, Android package `com.example.assignment1`, Firebase project `shopease-20cd4`, version 3.0.0+3.
- Existing tabs: Home, Profile, Orders. Keep their selected-tab and UI state. Keep the product catalogue, details, cart, checkout, profile, dark theme, settings, secure logout, order notifications, order history and retry semantics.
- Brand colors: navy #172A5A, orange #F4AB3E, light blue #9DBBE3.
- Proposed extension release: 3.1.0+4, subject to approval. Do not change the version until the release phase.
- Feature 1 (Map): actual interactive map, pan and zoom, selection and repositioning of a delivery pin, map preview and read-only order destination.
- Feature 2 (Location): explicit foreground device-location acquisition, permission and accuracy handling, address assistance, user confirmation, optional saved location, checkout reuse, immutable order snapshots.
- Interpretation: customer delivery location, not live rider tracking. No courier location, dispatch backend, real-time ETA, continuous surveillance, background monitoring, route calculation, fourth navigation tab, or address book unless separately approved. The existing checkout must remain possible with a manually entered delivery address even without a map, network-based address lookup or location permission (order placement itself retains existing connectivity requirements).
- No GitHub operations; no live Firebase changes, billing activation, credential publication or provider account changes without explicit approval.

### Baseline evidence

- Source ZIP and patch CRC checked; merged source verified byte for byte for every archive entry.
- Local Windows evidence supplied in this chat: flutter analyze: no issues; flutter test: 122 passed; debug APK and release APK built (release 51.7 MB).
- Recovered-source offline check: 119 passed via `python3 -m unittest discover -s tools -p 'check*.py'`; catalogue dry run: eight products, no writes.
- Flutter SDK not present in the current authoring environment; no new APK or Flutter test result is claimed. The original delivered archive excludes the user's locally resolved lockfile and generated build artifacts. Physical/emulator testing and live Firebase verification remain outstanding.

## 2. Target user flow

1. Profile → Delivery address → Select on map or Use current location.
2. Map opens without asking for GPS permission. Pan, zoom, tap or move the map to position a clearly marked delivery pin.
3. Use current location only on explicit request. Show permission, service, progress, accuracy and recovery states; allow manual map selection in all cases.
4. Confirm the pin. Where an approved geocoder is available, suggest city and street; review/edit them, including apartment, street or landmark. Do not silently replace existing text or treat approximate coordinates as a verified address.
5. Save profile explicitly. Checkout offers the saved address and pin as a starting point; the customer can choose a different pin or a text-only address for this order without altering the profile.
6. Place order → existing atomic checkout and notifications → Orders → Order details → view original delivery location in read-only map, or show text for older orders without a pin.

## 3. Technical design and provider decision

Use a reusable map picker screen/dialog, map preview widget and abstractions such as MapProvider, LocationService, Geocoder and DeliveryLocation. Select exact compatible dependencies and versions in Phase 10; candidate packages: google_maps_flutter OR flutter_map, geolocator, and a permitted geocoder (native geocoding or a configured service). Keep SDK and existing dependencies stable.

Recommended initial decision: evaluate flutter_map + a policy-compliant OpenStreetMap-derived tile provider for a small student project where no paid account is desired. Avoid claiming unlimited free tile or geocoding service. If Google Maps is required by the assignment or preferred, use google_maps_flutter, Maps SDK for Android, a properly restricted app API key and the owner's billing-enabled Google Cloud project; do not reuse a Firebase client key uncritically. Confirm credentials, terms, quota and geocoding choice before wiring the live provider. Use attribution, permitted caching, appropriate user-agent/identification and provider-specific privacy/storage requirements. No public Nominatim autocomplete or bulk queries; do not send private home address/location data to public Nominatim. Prefer an approved native or contracted geocoder; address lookup can be unavailable while pin selection still works. Use test doubles for deterministic tests and avoid embedding billable server secrets in an APK.

Official reference documents to recheck at implementation:
- https://developers.google.com/maps/flutter-package/overview
- https://developers.google.com/maps/flutter-package/config
- https://developers.google.com/maps/api-security-best-practices
- https://operations.osmfoundation.org/policies/tiles/
- https://operations.osmfoundation.org/policies/nominatim/
- https://developer.android.com/develop/sensors-and-location/location/permissions

### Proposed persistence contract (confirm in Phase 10)

Keep `users/{uid}` existing name, email, phone, city, address, createdAt. Add an optional `deliveryLocation` map to the profile and the existing order `delivery` map. Optional keys should be strictly allowlisted: latitude (finite number -90 to 90), longitude (finite number -180 to 180), source (manualPin/device), and optional accuracyMeters (finite positive device estimate when available). A plain numeric representation avoids dependence on a particular map SDK; serializers and rules must agree. Do not claim map-selected pins have measured GPS accuracy. Omit or explicitly remove the optional field when no pin is confirmed; absence is valid. Clear or mark the pin stale if city/street changes outside the picker until reconfirmed, preserving manual address entry. Store only the final user-confirmed coordinates and user-reviewed address, not location history, background telemetry or unnecessary raw geocoder metadata. Verify provider permission for stored data and use only user-confirmed information suitable for storage. Use authenticated UID from the session, not from user-controlled input.

Update `UserProfile`, `ProfileService`, `DeliveryDetails`, `OrderDraft.matchesStored` (deep structural comparison for nested fields), `SavedOrder.fromMap`, UI widgets, reference Firestore rules and emulator tests in coordinated phases. Preserve existing metadata and order idempotency. Old profiles and orders without coordinates must continue to deserialize. Validate malformed persisted coordinates without crashing or exposing another account's data. No bulk migration necessary. Profile pin edits/removal must not mutate already placed orders. No server-authoritative pricing changes in this extension.

## 4. Implementation phases (continue from previous Phase 09)

| Phase | Work | Completion gate |
|---|---|---|
| 10 — Baseline, requirements and provider setup | Freeze merged Fix01 baseline; verify source and locally available tests; inventory screen/service/model/rules touchpoints; choose map/geocoding provider, dependency pins and Android compatibility; agree location schema, permission flow and cost policy; document config placeholders. | Baseline checks pass; selected provider and data contract approved; no keys or paid resources created without approval. |
| 11 — Interactive map foundation | Add map abstraction and reusable in-app map surface. Pan, zoom, controls, map-load progress, attribution, theme-aware surrounding UI, retry, missing-key/provider-outage state; fake map for widget tests. Initial center from an existing confirmed pin or clearly unselected default region, never a fake current location. No GPS prompt. | Android map can render with configured provider; controls work; unavailable-map flow leaves manual address usable. |
| 12 — Manual map delivery picker | Dedicated delivery picker with movable/tappable pin, selection status, confirm/cancel, reset/recenter and preview. Return only a deliberate selection, validate lat/lng, distinguish camera center from confirmed pin, handle rotation/back/resume and avoid stale asynchronous results. | Manual selection works without location permission, cancellation preserves previous state and invalid coordinates are rejected. |
| 13 — GPS/location foundation and Android permissions | Isolate device-location acquisition behind testable interface; add foreground coarse/fine Android declarations and runtime flow; distinguish granted/approximate/denied/permanently denied/service off/timeout/unsupported; explain permission and offer app/location settings plus manual fallback. Acquire one position with bounded timeout; avoid streams unless justified and cancel work on dismissal/logout. | Permission matrix passes with fakes and later an Android device/emulator; no startup prompt/background permissions or unexpected acquisition. |
| 14 — Map + current location and address assistance | Use current location button, camera recenter, device accuracy indicator, coordinate validation and explicit confirm. Implement reverse geocoding via approved provider, optionally submit-based address search only where permitted. Debounce/cancel stale requests, handle ambiguous/no result/rate limit/offline. Permit address correction; never silently overwrite manual fields. | Map and location work together; approximate fixes are clearly identified, failed lookups do not block selection and old requests cannot replace new selections. |
| 15 — Profile delivery location and persistence | Update profile UI/models/repository and coordinated reference rule validation. Add select/use location, address suggestions, preview, save/edit/remove pin, load/retry, clear stale pin and session-bound Firestore merge. Preserve auth email and creation timestamp. | Legacy and new profiles load; confirmed pins persist and reload for owner; cancel/remove/failure/cross-account behavior tested. |
| 16 — Checkout integration and order placement | Autofill saved address/pin without overwriting user-edited fields or racing with location results. Choose location for just this order or use manual address; separate explicit save-to-profile action if needed. Validate/freeze delivery details before creating attempt ID; update deep comparison, snapshots, transaction payload and reference rules/emulator tests. | Existing cart totals, atomic order/cart transaction and notification flow preserved; ambiguous retry same attempt + same pin is idempotent, profile unchanged unless explicitly saved. |
| 17 — Order details and historical location | Read optional pin safely in order history; add read-only destination preview/detail map and an optional explicit Open in Maps action using destination-only coordinates if supported. Text-address fallback for old/corrupt/no-pin orders and map errors. Preserve Orders tab and notification navigation. | Order still shows original address/pin after profile changes; old orders and all other order details remain usable. |
| 18 — Security, privacy, performance and UI regression audit | Review owner-only Firestore rules, strict types/bounds/optional fields, legacy document compatibility, immutable orders, no personal location in logs. Test permission changes, background/foreground, session switch, offline, auth expiry, map error, GPS accuracy, accessibility, responsive light/dark UI, memory/cancellation and duplicate prevention. Compare all prior app features. | Existing and new tests pass; no analyzer issues; emulator rules negative cases pass when supported; Android debug/release builds succeed. Document actual evidence and blockers, not simulated passes. |
| 19 — Release candidate and handover | Final version 3.1.0+4 if approved; provider setup, privacy/permission guide, Firebase rule migration/rollback, Windows Android Studio build instructions, test matrix, generated APKs when build environment supports them, complete source ZIP and checksum. Do not change live Firebase or GitHub. | All available regression checks pass; candidate artifact builds; explicitly identify any remaining real-device/provider/live-Firebase verification before declaring runtime acceptance. |

## 5. Phase-by-phase protocol

- Use only the preceding approved phase ZIP; preserve original application package, existing user data and branding.
- At the end of each phase: document changes, dependency decisions, tests executed with counts, failures/skips, unresolved risks and how to reproduce; run source/ZIP integrity checks.
- Run `flutter pub get` when Flutter is available, then `flutter analyze`, `flutter test`; run existing offline Python checks and extend intentionally changed checks instead of weakening assertions. For integration phases, run isolated `firebase.emulator.json` rule tests with demo project ID, where available. Run debug APK builds at native integration milestones and debug/release at final acceptance. Avoid major package upgrades or changing Gradle solely to silence future warnings.
- If no Android device/emulator is available, continue with Flutter mocks, analysis, rules emulator (if installed), and build checks. A compiled APK alone does not validate live map, device GPS, Android permissions, live Firebase or notifications. Device/emulator verification remains a dedicated acceptance gate when the user is ready.
- Do not deploy reference rules before the owner reviews and approves an additive change, and before isolated negative tests pass. Deploy rules before an updated app writes new fields only if authorized; keep compatibility with old clients.
- Package each next phase as one full ZIP with updated docs, not only an overlay. Stop after each approved phase. Retain the previous source ZIP for rollback.

## 6. Final acceptance scenarios

- Permission never requested before user action; either permission result still permits manual address and map selection (if the map provider is online/configured).
- Precise/approximate location, disabled services, blocked permission, timeout, geocoder miss or network interruption never fabricate location/address.
- Cancel picker, back navigation, rotate, repeated quick taps, retry and account switch preserve correct selection; no async write after logout.
- Map pin/delivery label confirmation, profile save/reload/edit/remove, checkout one-off location change; clear stale pins rather than mixing mismatched text and coordinates.
- Orders preserve historical pin/address and remain immutable; nested comparison handles exact retries without duplicates; notification opens authorized order.
- Legacy user/order documents and old clients continue to work; malformed coordinate data handled; owner-only access and negative rules tests.
- Existing 122 Windows-reported Flutter tests and 119 recovered-source offline tests are baseline evidence; future changes should extend regression coverage.
- All screens preserve colors and work with light/dark, keyboard, narrow screens and larger fonts; map controls have accessible labels, attribution visible.
- Final deliverables include full verified source ZIP, setup/permission/handoff documents and actual APKs if supported; no GitHub push.
