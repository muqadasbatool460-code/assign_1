# ShopEase 3.1.0 — Runtime Fix 03
## Install in the final project: assignment1 (Windows)

This update is based on the exact Runtime Fix 02 complete archive. It includes
all prior Phase 19 / Runtime Fix 01 / Runtime Fix 02 corrections. Do not open
the old ShopEase_Assignment3 copy in Android Studio. The Dart package name and
Android application ID are unchanged.

1. Stop Flutter (q) and back up your current assignment1 folder.
2. Extract the RuntimeFix03_Patch ZIP and copy its contents into
   C:\Users\Qadri Laptop\AndroidStudioProjects\assignment1.
   Merge folders and replace matching files, including the 15 new JPEG assets.
   The patch excludes the Firebase configuration, Firestore rules, pubspec.lock,
   Android configuration and original illustrations. Keep those local files.
3. In Android Studio open the existing assignment1 project, then run:

       flutter clean
       flutter pub get
       .\Run_ShopEase_Chrome.cmd

   The launcher uses a fixed localhost:8085 origin, resolves dependencies, and
   explicitly enables the classroom map demo. Alternatively use:

       flutter run -d chrome --web-port=8085 --dart-define=SHOPEASE_MAP_MODE=demo

   Plain Chrome debug launches now also default to classroom demo. The default
   for Android and other release/profile builds remains disabled. The launcher
   --profile option explicitly enables demo in profile mode. Set
   --dart-define=SHOPEASE_MAP_MODE=disabled to turn it off. Sign in again if the
   localhost port changes. No desktop build or emulator is required.

## Product photographs and responsive list

15 original photorealistic generated catalogue images depict fictional
unbranded demo products. They are local assets, not hotlinked network photos.
The app maps the exact old illustration paths to photos. Each of the 15 existing
demo IDs receives its own distinct matching image; any explicitly supplied
merchant/network image is preserved. Product details and the cart use the same
resolver. New seeding uses the new photo paths. DO NOT seed again just to get
the images: your 15 imported records already work.

Phone widths below 720 logical pixels use two columns (one below 300 or with
very large text); 720–1049 uses three, 1050 and up uses four. The Home content
expands up to 1200 logical pixels. Compact cards retain names, prices and tap
targets; all products remain scrollable. Zooming Chrome or large accessibility
text can reduce column count naturally.

## Recovering previously skipped products

The user screenshot showed 15 valid records and eight malformed entries.
The live Firestore records were NOT accessible in the packaging environment.
Do NOT delete those eight documents. The repair tool audits only the products
collection and safely recognizes canonical numeric prices, clear numeric/Rs/PKR
strings, and unambiguous known name/price/image aliases. It will not guess a
price, convert other currencies, round fractional paisa, overwrite valid
merchant data, read users/orders, or delete documents.

You already have the Admin JSON from the successful seed. Keep it in Downloads
outside the project. Run once in assignment1 (read-only audit):

       py .\repair_shopease_catalogue.py --project shopease-20cd4 --credentials "$env:USERPROFILE\Downloads\shopease-firebase-admin.json"

Review each REPAIR line. If the suggested changes are correct, apply:

       py .\repair_shopease_catalogue.py --project shopease-20cd4 --credentials "$env:USERPROFILE\Downloads\shopease-firebase-admin.json" --apply

This only patches missing/invalid fields when unambiguous, using the snapshot's
last-update precondition to reject concurrent edits. Re-running is safe.
REVIEW rows require owner verification of the actual name or price in Firebase
Console; no guessing or changes are made to those rows. Exit code 2 means
unresolved/failed document(s), not an app crash. Click Refresh products on Home.
If all eight are repaired, and no other records changed, 23 products should
appear; the exact outcome depends on the actual legacy data. No credentials
are included in either archive. Do not upload or commit your key.

## Browser map, location and delivery workflows

* Settings > Map preview and Delivery location picker: consent before requesting
  tiles. The default demo is for public landmarks only. Pan/zoom, place a practice
  pin and confirm it. Nothing from the public tile demo becomes a real delivery
  location. OSM attribution remains visible. Tile access requires Internet and
  the provider's usage policy; the public service is not for production or
  private addresses.
* Settings > Device location: click Use current location. Chrome must run on
  localhost or HTTPS and the user must allow the site's Location permission.
  This uses one bounded browser position subscription which is cancelled on
  completion, cancel, or session invalidation. Location is an estimate; a
  desktop computer may report coarse or no coordinates. Chrome permissions
  are managed through site settings, not Android settings buttons. Android's
  explicit native permission flow remains unchanged.
* Profile > Use private delivery pin (or equivalent button in Checkout):
  works in demo/disabled builds WITHOUT contacting any map provider.
  Request device location or type coordinates, review city/street, tick
  review consent, and Confirm delivery pin. Saving the profile persists this
  reviewed pin; placing an order persists only that order's snapshot. Cancel
  or text-only addresses remain available. This route does not send coordinates
  to map/geocoding providers, and classroom pins cannot enter it.
* For true interactive maps at private delivery addresses, configure an
  operator-approved HTTPS XYZ raster provider with browser CORS, display
  attribution and appropriate privacy/usage terms. No approved provider or
  credentials were supplied, so it would be unsafe to silently enable one.
  Example command TEMPLATE (replace the three example values with the real
  approved provider; do not literally run example.invalid):

       flutter run -d chrome --web-port=8085 --dart-define=SHOPEASE_MAP_MODE=configured --dart-define=SHOPEASE_TILE_PROVIDER_APPROVED=true --dart-define=SHOPEASE_TILE_URL_TEMPLATE="https://tiles.example.invalid/{z}/{x}/{y}.png" --dart-define=SHOPEASE_TILE_ATTRIBUTION="Approved provider" --dart-define=SHOPEASE_TILE_ATTRIBUTION_URL="https://tiles.example.invalid/terms"

  Keep bare, restricted HTTPS endpoints; URL credentials/query strings and
  public OSM endpoints are rejected for configured private maps. Public browser
  build arguments are not secrets. Never embed an unrestricted API key. The
  native optional reverse-geocoding integration remains Android-only and
  requires approval; Chrome uses manually reviewed address text. The private
  pin option needs no map provider at all.

## Final verification

Stop Chrome and run from assignment1:

       flutter analyze
       flutter test
       flutter build web
       flutter build apk --debug

Expectation: zero analyzer issues and 296 Flutter regression tests (289 earlier
plus seven new checks for responsive/photographic catalogue, browser permission,
and private profile/checkout location). The local Flutter/Dart SDK and Android
SDK were unavailable during packaging, so actual Flutter test/build and native
location verification are still required on the laptop. Read-only/mocked Python
source checks are separate, not proof of live browser permission, map access or
Firestore writes.

Offline source audit on the pristine archive (before pub get changes the lock):

       python -m unittest discover -s tools -p "check*.py"

No GitHub push, Firebase deployment, live data write, APK build or new service
credentials have been performed by the package author.

Packaging result: all 263 offline source/contract tests passed, including
the mocked legacy record audit/apply/idempotence cases. All 15 JPEGs were
decoded and individually checked, and the ZIPs were verified byte-for-byte
against the source snapshot. These checks do not certify an actual Flutter run.
