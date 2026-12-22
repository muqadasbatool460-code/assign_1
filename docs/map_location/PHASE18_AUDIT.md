# Phase 18 audit — ShopEase

Input: ShopEase_Map_Location_Phase17.zip, 255 files, SHA-256
1399259c4a7b476ac7717ad04aede3a60ab915e4927617c16e6f4eeaf7408fc3.
Input hashes: phase18_input_sha256.json. All authorized file changes are
tracked with before/after digests in ../phase18_intentional_changes.json.
The full preservation chain from the original Assignment 3 baseline remains
intact. The original user interface colors, app ID and Firebase configuration
are unchanged; package versions are unchanged.

## Findings and remediation

| Finding | Risk | Phase 18 resolution | Remaining verification |
|---|---|---|---|
| Configured tile provider persisted viewed areas on disk | Sensitive destination-area cache retained | Use DisabledMapCachingProvider for configured maps; public demo retains bounded HTTP cache | Device/provider test and inspect cache; previous cache not automatically deleted |
| Firestore mobile disk persistence retained user data across app launches | Local retention of name/address/pin/history | Disable persistent cache before app startup; server transactions unchanged | Upgrade and offline-restart UI; prior database may still exist |
| Android app data may be backed up/transferred | Auth or local data restored on a shared/replaced device | allowBackup=false, fullBackupContent=false, explicit Android 12+ cloud/device-transfer excludes | Verify merged manifest and OEM behavior |
| Map surface and pending attempts stayed mounted when app hidden | Unnecessary network, stale callback, battery use | Lifecycle observer suspends hidden/paused/detached, cancels timeout, increments generation, clears consent/controller; explicit reopen | Native background/foreground and permission-overlay device test |
| Permission can change between checks and sampling | Obsolete permission decision | Final permission check, no second prompt, preserve typed fallback | Test real approximate/precise/revoked transitions |
| Cart retained an old completed Future and late mutation could refresh after logout | Stale private UI/repository action | Sticky session subscription, hide and release cart future, gate refresh/mutation, freeze route dependencies | Test actual Firebase account switches/token expiry |
| Preview route could capture a newer UID during navigation; address review could be rebound | Original account boundary lost | Capture session before route push and propagate to settings preview/GPS/maps; end old review/diagnostic scope when replaced | Real logout during route creation and geocoder request |
| Unbounded parallel product reads for large cart | Excessive network/CPU/memory pressure | Batch at most 12 independent reads, check session before each batch, keep unavailable rows, no truncation | Profile actual large cart and latency |
| Controls and retry/attribution could exceed narrow map height/width | Overflow/accessibility | Wrapping controls and constrained scroll regions; scrollable external confirmation | Accessibility, light/dark, landscape and large-font real UI |
| Order rule accepted whitespace-only name/city/street | Invalid new order records | Require nonempty trimmed contents for new orders only; preserve old reads and compatibility | Isolated rules emulator and authorized live-rule diff |

## Security and privacy boundaries

- Authenticated UID owns users/{uid}, cart and immutable orders; products are
  authenticated reads and administrative-only writes. No cross-UID API
  parameter comes from the form. Owner query and immutable order negative
  cases are retained/expanded. Optional pins allow only defined keys,
  numeric finite geographic ranges and optional valid device-only accuracy.
  Client additionally requires renderable Web Mercator latitude. Existing
  stale/malformed profile bindings may remain on legacy non-location edits;
  binding-aware readers suppress them. Updated pins must match reviewed text.
  Older order records with missing/malformed optional pins remain readable
  using their original text and are not rewritten.
- Client-side product prices and totals are independently validated by the
  existing checkout transaction; reference Firestore Rules check owner and
  shape, but cannot attest each list item's price, verify payment, or force
  every order submission to delete the correct cart rows. This is an
  assignment/demo without actual payment processing. A trusted backend is a
  prerequisite for production financial/order fulfillment guarantees.
- Foreground location is explicitly requested; coarse/fine permissions
  remain, background/FGS location declarations are removed. No automatic
  GPS at startup/resume. One bounded sample, approximate/unknown accuracy
  labelled, expired or invalid fix not committed, manual address fallback.
  Geocoding is optional/operator approved, explicit and suggestion-only.
  The OS permission dialog may leave the activity inactive; inactive does
  not revoke map consent by itself but hidden/paused/detached does.
- Private tile requests disclose approximate viewport/IP to the approved
  configured provider only after explicit Open map; public demo cannot
  render historical or device-derived private pins. Provider approval must
  cover memory-only tile caching and terms. An external Google Maps search
  receives only a confirmed saved destination after separate consent.
  SDK/native/remote providers can have their own logs/cache/retention.
  No explicit app logging call for private location was found. No personal
  coordinates in local notification payload, Share ShopEase or support
  actions. The existing order notification still includes the order ID and
  delivery estimate with private Android visibility; posting claims store
  the order ID, not GPS/address, for at-most-once behavior.
- Persistent Firestore disk caching is OFF for future accesses; in-process
  memory cache and already-started operations can remain until teardown.
  No attempt to drop pending writes or auto-delete existing caches. Old
  installed versions' caches/backups may remain; clear local app data only
  after verifying synchronization if desired. Server order history remains.
  Firebase Auth can persist sign-in credentials as part of its SDK;
  Android backup protections are not device-wide encryption or secure
  deletion. Third-party tiles/providers/SDK behavior and OEM backup transfer
  semantics must be verified. Screenshots remain available for assignment
  review; this phase does not add FLAG_SECURE.
- Account switches/signout invalidate protected routes and stale results.
  Server-permission errors are handled generically. Client authStateChanges
  is not an instant server revocation detector; actual token expiry or
  disabled-account enforcement is Firebase's responsibility. Do not
  represent these source safeguards as live rules verification.

## Dependencies and packaging audit

Existing pinned Flutter map, latlong, geolocator and geocoding versions are
unchanged, as are Firebase, share, url launcher and notifications. The
inherited lockfile predates some extension packages; resolve using the
actual Flutter SDK before acceptance. No dependency upgrades, new plugins,
native permissions, GitHub change or deployment. Android debug signing is
still used for the inherited local release config; not production signing.
No distribution APK was built. Preserve package identity for Assignment 3.

Official design/API references consulted:
- https://firebase.google.com/docs/firestore/manage-data/enable-offline
- https://pub.dev/packages/cloud_firestore/versions/5.6.12/example
- https://pub.dev/documentation/flutter_map/latest/flutter_map/NetworkTileProvider-class.html
- https://pub.dev/documentation/flutter_map/latest/flutter_map/DisabledMapCachingProvider-class.html
- https://developer.android.com/identity/data/autobackup
- https://firebase.google.com/docs/reference/rules/rules.String

## Actual runtime acceptance matrix (pending local SDK/device)

All steps must be run locally before claiming real runtime acceptance.

| Flow | Required observation |
|---|---|
| Authentication, signup/login/logout and switching accounts | No old profile, pin, cart, history or map shown; revoked token yields safe error or login |
| Catalogue/detail/cart | product list and details, unchanged prices, add/remove/quantities, loading/offline/error/retry; large cart completes in batches |
| Checkout | text-only + reviewed pin, saved autofill never replaces edited fields, checkout-only override, ambiguous retry same receipt/cart behavior; no duplicate order/notification |
| Home/Profile/Orders navigation | tab state, history sort/details, dark-mode persistence, share/contact/logout |
| Profile | optional stored pin, stale/malformed suppression, remove, legacy registration metadata preserved |
| Map | disabled/demo no private requests, approved tile map gated, pan/zoom/recenter, marker immutability, offline/load fail/retry, background no automatic resume |
| Location permission | denied, blocked, service disabled, approximate, precise, permission changed during acquisition, settings return, sample timeout, cancellation, no second native prompt |
| Address lookup | explicit request, late result/timeout/rate limit, user review/edit, cancellation, session replacement |
| History map | original delivery address and exact stored pin after profile changes, no-pin and malformed fallback, external confirmation/cancel/failure |
| Responsive UI | 320px and smaller effective width, landscape, large text, keyboard, accessibility labels/contrast in both themes |
| Security | isolated emulator 19 cases including cross-account list/read/write, immutable order, negative optional fields; inspect Android merged manifest/cache/backup |
| Android debug/release | pub get, analyzer zero issues, every Flutter test, both APK builds, install/authorized provider and permission smoke test |

Do not deploy production rules merely to run this audit. Review currently
deployed rules and obtain separate approval; this workspace does not test
the live Firebase project or actual provider accounts.
