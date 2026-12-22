# ShopEase — Phase 15 profile delivery location

Full Phase 14 source extended; version remains 3.0.0+3.
Read [implementation](docs/map_location/PHASE15_IMPLEMENTATION.md) and
[test report](docs/map_location/PHASE15_TEST_REPORT.md).

## How to use

1. Sign in → Profile. Enter your name, phone, city and street address.
2. Delivery location is optional. With an approved configured map, select
   **Select on map or use GPS**, then agree to open the map.
3. Tap a map point or request **Use current location**. GPS is never required for
   a manual pin. Review the accuracy and move the pin if necessary.
4. Open **Review or suggest address** / **Edit address**. Fill both city and
   street (including house/apartment/landmark). Use any optional geocoding
   suggestion only after reviewing it.
5. Choose **Use reviewed address** then **Confirm pin**. The reviewed text and
   pin appear in your profile draft. Cancellation leaves them unchanged.
6. Press **Save profile**. Only this explicit action writes your confirmed pin
   and address together. The saved pin appears again on profile reload.
7. To change it, choose **Edit delivery pin**. **Remove pin** clears the draft,
   and Save profile deletes the stored pin but keeps normal address text. Direct
   edits to city or street clear any selected pin; reselect/review or save
   without a pin. No location is required for using the existing checkout.

With disabled or classroom maps, real pin selection is unavailable. Existing saved
pins can be seen or removed, and normal manual profile edits still work. The
Settings map/location demos remain isolated and never save profile data.

## Setup and verification

Use the extracted ShopEase_Assignment3 folder (the one containing pubspec.yaml).
Keep your local Android SDK, Flutter SDK, Gradle local.properties and signing files.

    flutter pub get
    flutter analyze
    flutter test
    flutter build apk --debug

No new dependency or permission changes in Phase 15. The inherited lockfile must
still be resolved by your Flutter installation for the earlier map/GPS packages.

For actual private delivery locations, use the approved configured-provider
build flags in [Phase 14](MAP_LOCATION_PHASE14.md). The default disabled map and
public-landmark classroom map cannot be used to select a real delivery location.
Native reverse geocoding is separately opt-in; manual address review works without
it. No provider credentials or entitlement are provisioned by this ZIP.

IMPORTANT: the included firestore.rules is a reference update only. Before
writing new profile pin fields in your live Firebase project, review actual
existing live rules, run the isolated emulator tests below, and explicitly
approve the additive rule change. Older reference rules do not permit creating,
changing or deleting this field. If rules reject the write, the app retains the
draft and reports a save failure. Do not replace unknown production rules wholesale.

Local-only rules test steps (Firebase CLI and Java emulator prerequisites):

    npm install --prefix tools/rules_tests
    firebase emulators:exec --only firestore --project demo-shopease-a3 --config firebase.emulator.json "node --test tools/rules_tests/rules.test.mjs"

These commands use the isolated demo project ID and local port 8080.
Do not run firebase deploy as part of this phase.

Checkout pin autofill/one-off selection and immutable order snapshots remain
Phase 16 work. Nothing was pushed to GitHub or deployed to Firebase.
