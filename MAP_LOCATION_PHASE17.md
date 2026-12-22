# ShopEase — Phase 17 historical delivery location

Full Phase 16 source extended. App version remains 3.0.0+3 pending the Phase
19 release. Existing ShopEase colors, navigation and order notifications are
retained. See [implementation](docs/map_location/PHASE17_IMPLEMENTATION.md)
and [test report](docs/map_location/PHASE17_TEST_REPORT.md).

## Customer workflow

1. Sign in, open the **Orders** bottom-navigation tab, and select an order.
2. Order details still show the original items, quantity, price, total, status,
   date, name, phone, city and street address.
3. If checkout saved a valid map pin, **Delivery location** shows the original
   destination coordinates (six decimal places for display only). The saved
   data is not rounded or changed. Later profile changes do not alter it.
4. Tap **View delivery map** when an approved configured tile provider is
   available. The next screen shows the historical address and pin. Read the
   disclosure and tap **Open map** to start authorized map tile requests.
5. Pan, zoom or recenter the read-only map on the saved destination. If tiles
   fail or time out, retry or use the text address. Back returns to the order.
6. Optionally tap **Open in Maps**. Cancel to stay in ShopEase, or confirm to
   launch a Google Maps destination search via the Android app/browser. This
   is a separate third-party request, even if in-app tiles are disabled. The
   URL contains only the saved destination coordinates and the required API
   version flag. It does not request navigation from current GPS or include
   customer/order identifiers, phone, street text, or authentication data.
7. Old orders without pins and records with unusable optional pins remain
   readable by text address. No map actions are offered for those records.

The in-app classroom/OpenStreetMap demo never displays a real historical
private pin. Existing valid coordinates can be viewed as text without
networking. Google Maps is optional and launches only after the explicit
external confirmation; Google Maps' own privacy and location settings apply.

## Build and verify

Open the extracted ShopEase_Assignment3 folder in Android Studio. Preserve
your local SDK configuration and signing settings. Run:

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug

Use the approved configured tile setup described in MAP_LOCATION_PHASE14.md
for private in-app destination maps. No new package, permission, API key or
Firestore reference rule is introduced by Phase 17. Existing valid order
writes with pins still need the Phase 16 reference-rule additions reviewed and
separately deployed if not already active. Do not deploy or push GitHub as
part of this phase.

See MAP_LOCATION_PHASE16.md for local-only Firestore emulator commands.
No real device, GPS, external site launch, live tile request, live Firebase
operation or APK generation was performed in the authoring workspace.
