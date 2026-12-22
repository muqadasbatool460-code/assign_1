# Phase 13 — Device location and Android permissions

## Verified input, scope and dependency

Input: ShopEase_Map_Location_Phase12.zip, 195 files, SHA-256
3317abea5d2aa4273d84a1b66d95f6037fad6f6b8dc185c20b037380577032f2.
Version, Android application ID, Firebase identity, ShopEase theme and existing
shopping flows remain unchanged. Phase 13 owns Android device acquisition and
permission recovery, not GPS-to-map selection, geocoding or Firestore storage.

The exact approved Phase 10 candidate **geolocator 14.1.2** is added to pubspec.yaml.
The inherited lockfile is intentionally unchanged because Flutter/Dart are unavailable
here. Android compileSdk already has a minimum of 35; the metadata/API-level review
is not a verified dependency solve or native build. No overrides or unrelated
package upgrades. Review locally regenerated lock and merged manifest before runtime acceptance.

Relevant official references reviewed:
- https://pub.dev/packages/geolocator/versions/14.1.2 (package API and time limit)
- https://pub.dev/documentation/geolocator/latest/geolocator/Geolocator-class.html (API)
- https://developer.android.com/develop/sensors-and-location/location/permissions/runtime
  (Android permission model).

## Architecture

| File | Responsibility |
|---|---|
| models/device_location_fix.dart | Immutable transient sample, validates coordinates, sample freshness and optional horizontal accuracy; permission precision separate from estimate. Not a DeliveryLocation and has no serialization. |
| services/device_location_platform.dart | Testable platform boundary, typed permission/errors, cancellable sample source and settings actions; session interface. |
| services/geolocator_device_location.dart | Android-only plugin adapter; translates native permissions/errors and sample fields; no Firebase or UI. |
| services/location_service.dart | Route-owned coordinator, explicit acquisition, permission matrix, one sample, timeout, guarded generation/session and cancellation. |
| services/firebase_location_session.dart | Captures original authenticated UID and signals invalidation on logout/account switch. UID stays inside auth boundary. |
| screens/device_location_screen.dart | Profile Settings route with explicit consent explanation, status, recovery actions, approximate/accuracy preview, clear/cancel and manual fallback. Uses app theme, scrollable responsive layout. |
| widgets/location_pin_preview.dart | Optional presentation title lets a raw device sample be distinguished from a selected map pin. Default prior behavior unchanged. |

### Permission and recovery matrix

| Condition | Action |
|---|---|
| Entry to screen / resume | No native permission request or position call. |
| Unsupported platform or missing location plugin | Explain Android support / unavailable plugin; manual fallback. |
| Location services off | No permission prompt or sample; offer device location settings. |
| Already granted while-in-use | Proceed after explicit button; recheck service after permission/precision. |
| Permission initially denied | Request once for the action. User may choose approximate. |
| Denial | Show retry/app settings/manual; no sample. |
| Permanent denial | Offer app settings; route remembers denial and checks before any future prompt. Android's checkPermission cannot reliably distinguish permanent denial alone after restart, so request response supplies the distinction. |
| Approximate granted | Accept; clearly label approximate and recommend manual refinement. |
| Precise granted | Label permission as precise, separately show estimated horizontal accuracy. Low/unknown accuracy still needs review. |
| Unknown permission | Unavailable state; no sample. |
| Timeout, stale/nonfinite/out-of-bounds coordinates or native failure | No usable fix; show retry and manual options. |
| External settings return | Remain in current state, wait for user action. No automatic prompt/fix. |

### Single acquisition, cancellation and lifecycle

Only two active location permissions are added: ACCESS_COARSE_LOCATION and
ACCESS_FINE_LOCATION. Android 12+ allows approximate access even when both are
declared. The project never requests background location or starts foreground
location tracking. Manifest merger removal guards exclude ACCESS_BACKGROUND_LOCATION
and FOREGROUND_SERVICE_LOCATION if supplied by a dependency. The Geolocator
plugin may contain an internal bound service; no foreground notification or tracking
options are configured. Verify the actual merged manifest and plugin behavior locally.

Geolocator's one-position Future has no Dart-side subscription to immediately cancel;
to meet the plan's dismissal/logout requirement, the adapter uses a single bounded
position-stream subscription with no foreground notification. The coordinator consumes
exactly the first sample/error, cancels and awaits teardown. The native timeLimit
and independent 15-second deadline bound acquisition. Failed cancellation/teardown
fails closed for the current route, requiring exit/reopen; the native time limit is
also configured. A process-scoped adapter guard prevents a newly opened route
from overlapping an outstanding native permission dialog or position subscription.
This is not continuous location tracking. No cached last-known API.

Generation token and session guard after async boundaries discard obsolete results.
The service locks duplicate requests until the original native request settles, including
the OS-owned permission dialog, which cannot be programmatically dismissed.
Backgrounding cancels acquisition and clears any sample. The temporary inactive
state during Android permission UI is allowed only for that dialog; if its result
arrives before the app is resumed, no fix begins and the user can retry explicitly.
Normal back, cancel, manual fallback, dispose, logout or account change invalidate
the generation and cancel active subscription. Resume never starts a new acquisition.
Permission prompt duration is OS/user controlled (not the 15-second sample timer).

### Validation and privacy

Latitude and longitude must be finite and geographic. No snapping, clamping or
rounding the model. Timestamp must be within 60 seconds of the capture clock
(with up to five seconds future skew as a clock tolerance). Accuracy must be finite,
positive and at most 20,100,000 m, otherwise shown as unavailable; a value over
100 m, approximate/unknown permission or non-renderable coordinate needs review.
Web Mercator renderability is separate from geographic validity.
Coordinates displayed to six decimals only; exact value is retained in memory.
The screen describes this as a one-time sample, not a verified address or live
tracking. Phase 14 must recheck freshness before using a sample. GPS settings
and preview are independent of map mode. Manual fallback never passes the fix to
either the configured or public classroom map. No logging of coordinates, persistent
permission history, storage, geocoding, new Firebase reads/writes of location, or
remote API calls by this feature. User's typed address remains usable.

## Acceptance on Android

1. Fresh install: login, browse products, confirm no location dialog at startup.
2. Profile → Settings → Device location: no prompt until Use current location.
3. Test service off; settings → enable → return; no acquisition until button.
4. Deny once; retry. Deny permanently; app settings action; return and explicitly
   sample again. Android 12+ test approximate and precise separately.
5. Valid sample: coordinates and measured estimate displayed; no profile/order
   changes or map network request. Clear, retry and choose manual fallback.
6. GPS timeout/no available fix; cancel, retry, back, switch app, sign out/account
   switch, and rotate during acquisition; verify obsolete result never appears.
7. Confirm debug and release APKs, inspect merged manifest for background/FGS
   location declarations and location indicator stop after cancellation.
8. Test both existing map routes, Home/Profile/Orders, login/logout, catalogue,
   cart, checkout, notifications and settings in light/dark. No real device data in
   the public classroom map.
