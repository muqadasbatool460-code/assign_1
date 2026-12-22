# ShopEase — Phase 16 checkout delivery location

Full Phase 15 source extended. App version remains 3.0.0+3.
See [implementation](docs/map_location/PHASE16_IMPLEMENTATION.md) and
[test report](docs/map_location/PHASE16_TEST_REPORT.md).

## Customer workflow

1. Sign in and add products to the cart. Open Checkout.
2. The existing saved profile autofills the fields that the customer has not
   edited. A valid saved delivery pin appears as **Saved profile pin** only
   when both address fields match its reviewed binding.
3. Optionally choose **Edit delivery pin** / **Select on map or use GPS**.
   Consent to opening the configured map, place a pin manually or request a
   foreground device fix, review city and street, and explicitly confirm.
   This edit is only for the current order; cancel retains the pre-picker draft.
4. Choose **Use address only** to omit the optional map pin. Any manual city
   or street edit invalidates the pin; select it again or leave it off.
   Name and phone edits do not invalidate a matching pin.
5. Press **Place order**. All required fields, cart items, totals and optional
   location are frozen before an attempt ID is allocated. A successful
   transaction stores the order snapshot and removes the purchased cart items.
6. If confirmation is uncertain, retry the same attempt. Delivery fields and
   pin controls stay locked. If returning to the cart, refresh and review before
   trying again; do not add items again until you check the cart.
7. Orders keep the original delivery text and optional coordinates. Their map
   visualization and optional pin reading in order history are scheduled for
   Phase 17. Existing text-address order history remains usable now.

There is no automatic save-to-profile during checkout. To change a reusable
delivery location, go to Profile and explicitly save it there. No pin or GPS
permission is required to place a text-only order.

## Build and verify

Open the extracted ShopEase_Assignment3 folder (with pubspec.yaml) in Android
Studio. Preserve your local SDK, local Gradle properties and signing files.
Run:

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug

No additional dependencies or native permissions changed in Phase 16. Resolve
the inherited lockfile using your local Flutter SDK.

New real private pin selection requires an approved configured map as described
in MAP_LOCATION_PHASE14.md. Optional native address suggestions require their
separate approval flag. The disabled and classroom modes cannot select private
pins. An already saved valid profile pin may still be reused without any map
network request; the customer can always remove it and order with text only.

IMPORTANT: firestore.rules now includes additive reference validation for an
optional order deliveryLocation. Review your actual live rules and run isolated
emulator tests before separately authorizing any deployment. Phase 15 reference
rules reject new order pins; without the additive rule change, such writes will
fail safely and text-only checkout remains compatible.

Local-only test commands (Firebase CLI, Java and local emulator prerequisites):

    npm install --prefix tools/rules_tests
    firebase emulators:exec --only firestore --project demo-shopease-a3 --config firebase.emulator.json "node --test tools/rules_tests/rules.test.mjs"

The demo project and local port 8080 are enforced by the harness. Do not run
firebase deploy as part of this phase. No GitHub push, live Firebase changes,
provider account changes or real GPS acquisition were performed.
