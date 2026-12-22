# Phase 14 — Map + device location and address assistance

Verified input: ShopEase_Map_Location_Phase13.zip (211 files, SHA-256
7dba296dfbf24a6af7ea736abe0a675e7bc55f81010bd752439560a0b5419232).

## Design and scope

GPS integration uses the existing route-owned Phase 13 LocationService and
Phase 12 map surface and selection draft. No changes to the original Auth,
catalogue, cart, checkout, profile persistence, Firestore identity/rules,
orders, theme or notification implementations. No additional Android permission.
No GitHub changes. The only new direct dependency is the approved Phase 10
candidate geocoding 5.0.1. Previous Flutter map and GPS pins remain. No dependency
resolution or APK build claimed until the local Flutter SDK runs.

The optional native Android geocoder uses the documented v5 instance API
Geocoding().placemarkFromCoordinates. References:
- https://pub.dev/packages/geocoding/versions/5.0.1
- https://pub.dev/packages/geocoding/versions/5.0.1/changelog
- https://developer.android.com/reference/android/location/Geocoder

Native lookup is best-effort, may use network and has no guaranteed availability
or address accuracy. It is disabled unless the app operator supplies
SHOPEASE_GEOCODER_APPROVED=true, alongside an approved configured map provider.
No live provider is provisioned. Forward address search/autocomplete is an
optional master-plan item and is deliberately not implemented: manual editing
and explicit reverse lookup provide the required functionality without additional
provider privacy, quota or licensing assumptions.

## Architecture

- DeliveryLocation supports strict manualPin/device core serialization and optional
  finite positive device accuracy. No timestamp, raw geocoder metadata or UID.
- ManualPinDraft uses a fresh DeviceLocationFix only in a configured map after
  consent/controller/tile readiness. GPS is a candidate, not a saved location.
  Manual retap/pin movement clears device source/accuracy even at the same point.
  Device samples expire after 60 seconds; an expired pending sample must be
  refreshed or deliberately selected manually before confirmation. Existing
  confirmed device-source pins reopened for editing are not fresh GPS samples.
- DeliveryMap accepts a one-shot MapViewport camera command, guarded by current
  generation, rendered provider, consent/readiness, selected coordinate and object
  identity. No camera command in demo. Good estimates use zoom 16; approximate,
  unknown or poor estimates zoom 13. Normal pan/zoom remains manual and does not
  implicitly modify a candidate. Accuracy and permission precision shown separately.
- ManualLocationPickerScreen includes user-initiated GPS action, settings recovery,
  timeout/permission fallback, selection provenance and cancellation. A manual tap,
  clear, cancel, map failure, provider change, backgrounding, logout or dismissal
  prevents obsolete acquisition results from moving a pin. The original separate
  Device location diagnostic remains independent and never forwards a fix to a map.
- DeliveryAddressReviewScreen is a separate responsive editor for the exact candidate.
  User may type city and street, or request optional native address suggestions.
  Address lookup is not triggered automatically by pin movement or field edits.
  Explicit suggestion choice replaces only available suggested fields and can be
  corrected; no background lookup silently overwrites text. Native fields are cleaned,
  bounded and deduplicated; up to five distinct possibilities shown. No invented
  house numbers, landmarks, city or street. Partial suggestions are allowed.
- AddressLookupController uses explicit submit with 300 ms debounce, minimum two
  seconds between starts, independent eight-second UI timeout, one native in-flight
  request, and generation/eligibility checks. Candidate or session change/cancel
  discards stale results. Native geocoder Futures are not programmatically cancellable;
  late responses are ignored and overlapping requests are blocked until the actual
  call settles. If it hangs, manual entry remains usable even after timeout.
  Native IO_ERROR can represent rate limits, offline or transient failure; UI does
  not pretend to know the exact cause. Multiple candidates, empty result, offline,
  timeout, unavailable and generic error recover without blocking pin confirmation.
- AddressReviewResult and ManualPinSelection carry locally reviewed city/street text.
  Empty text is allowed; later Profile/Checkout validators govern required fields.
  Moving a candidate retains draft text for editing but marks it stale, and
  confirmation omits unreviewed text until explicitly reviewed against the new
  candidate. The old confirmed result is unchanged on cancel/back. The pickDeliverySelection
  API provides pin + optional reviewed address for later phases; pickDeliveryLocation
  retains the original pin-only API.

## Privacy and setup

No GPS or geocoding takes place before explicit button actions. The map provider
gate remains disabled by default; public demo cannot use GPS, real address lookup,
or return a real delivery pin. The configured map consent explains that the tile
provider receives map region/IP and may receive tile requests around a GPS-assisted
candidate. Address lookup sends only selected latitude and longitude via the native
service after the user taps Suggest address and sees disclosure. No public Nominatim,
address autocomplete, background tracking, raw provider logging, profile/order
writes, persistent location storage, or third-party credentials added. The native
geocoder's network/provider behavior is platform-dependent. Real use requires
operator-approved terms and privacy checks before building with the flags.

## Android acceptance

1. Default mode: no automatic tile/GPS/geocode requests. Existing shopping works.
2. Demo: practice manual pin, confirm/cancel; GPS/review controls absent and no real result.
3. Approved configured map: consent, readiness, current location with authorized
   approximate or precise access; camera moves only to the selected valid fix.
4. Denial, settings, service off, timeout, map error/retry, stale fix and manual
   override; verify stale GPS response cannot replace a newer pin.
5. Address text entered manually; lookup is only explicit. Test ambiguous, partial,
   no result, error/offline, timeout and rate limit. Results must not alter typed
   text until chosen. Edit, review, confirm or cancel.
6. Change pin after reviewing address; old text remains editable but is excluded
   from final result unless reviewed again. Device provenance drops after manual
   selection. Cancel/back retains original confirmed preview.
7. Background, rotate, logout/account switch, compact portrait and landscape,
   light/dark. Confirm no background location or geocode continuation updates UI.
8. Verify original catalogue/login/profile/cart/checkout/orders/notifications.
