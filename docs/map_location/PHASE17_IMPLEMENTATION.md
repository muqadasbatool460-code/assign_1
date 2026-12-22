# Phase 17 implementation — Historical delivery destinations

## Baseline and scope

Input: ShopEase_Map_Location_Phase16.zip (243 files), SHA-256
460000a40b3543ace14b9ced2bcf4c6a6ee377bdf1644ff77a56561282d9a9c3.
The exact file manifest is phase17_input_sha256.json; the approved changes
and before/after hashes are in ../phase17_intentional_changes.json.

This phase adds order snapshot reading and historical location presentation.
It does not change order placement, receipt recovery, the cart, profile
storage, product catalogue, notification handling, navigation layout,
Firestore queries/rules, theme colors, package versions, signing or native
permissions. It does not write or migrate historical records.

## Data and owner scope

- SavedOrder.fromMap reuses DeliveryLocation.tryFromMap for the optional
  order.delivery.deliveryLocation core, with the same numeric/range/source/
  accuracy/key validation as the Phase 16 contract. An absent field means a
  legacy/text-only order. A present malformed field produces
  hasUnusableDeliveryLocation = true and a null pin, without rejecting the
  otherwise-valid order. Required base fields, item and total validation,
  timestamps, pending-write filtering, owner-scoped Firestore query and
  newest-first sorting remain intact.
- DeliveryDetails and DeliveryLocation are immutable. The historical screen
  never reads the current profile, requests a current device location, edits
  the snapshot or reverse-geocodes its pin. No new field is written.
- ProductListScreen passes its captured LocationSession to OrdersScreen and
  the details route; the map inherits that original session. OrderSessionGuard
  drops private widgets and cancels its subscription on disposal. A false
  event, stream error or replacement session permanently invalidates the
  original historical view; existing host auth redirects remove protected
  routes. Before asynchronous sharing/route actions, the original session is
  checked again. Already dispatched OS launches/network requests cannot be
  recalled; late UI results are ignored.

## UI and map behavior

- Original delivery text always remains in order details. A shared
  LocationPinPreview provides an accessible text-coordinate preview, with a
  separate message for missing and unusable pins.
- OrderDestinationMapScreen uses the existing DeliveryMap and renderer,
  without a selection callback, center-pin selector, GPS or geocoder.
  A configured approved provider is required, with disclosure before the
  surface is constructed. A separate historicalDestination input is checked
  in DeliveryMap itself to prevent accidental private pins in demo mode.
  Initial camera centers at saved coordinates (zoom 15); recenter restores
  the exact destination, ordinary pan/zoom do not modify the pin. Changing
  configured provider or historical destination clears consent and generation.
  Retry retains the current camera while rejecting callbacks from earlier
  attempts. Existing timeout, partial-failure, attribution and tile cache
  policies are reused. Text address survives map failures; compact screens
  have a scrollable summary and constrained map. Colors come from AppTheme.
- External Google Maps is deliberately independent of the in-app configured
  tile service. Only a valid saved pin offers the action. The customer sees
  the destination-sharing disclosure and must confirm per launch. URL is
  constructed with Uri.https using a fixed Google Maps search endpoint,
  api=1 and the exact latitude/longitude string; the OS opens it externally
  via the existing url_launcher. No device origin, navigation routing,
  profile fields, tokens or order/customer IDs are sent. Cancel does nothing;
  false/exception produces a generic non-sensitive message. In-flight
  requests cannot be duplicated and invalidated sessions do not launch.
  Google Maps can apply its own terms, privacy settings and location access
  independent of ShopEase. No live Google Maps requests were made.

Official integration references:
- https://developers.google.com/maps/documentation/urls/get-started
- https://pub.dev/packages/url_launcher

## Phase 18 handoff

Execute full Flutter analysis/tests, local Firebase emulator and Android
debug/release builds where SDKs are available. Review actual provider setup
and tile cache retention, historical compatibility, session/notification
navigation, disclosure, accessibility, narrow/landscape and light/dark
layouts on an authorized test device, then complete final release packaging
only in Phase 19. No live rule deployment or GitHub push is authorized.
