# Phase 10 — Map/Location architecture, data contract and security

Design only. The original app and active/reference Firestore rules are unchanged; this document, JSON contract and offline checks are specifications for subsequent phases, not a security enforcement layer. Use Phase 11 for map UI, 12 picker, 13 GPS adapter, 14 geocoding, 15 profile, 16 checkout and 17 historical maps.

## 1. Feature boundaries and dependency direction

Separate mutable UI/async workflow from immutable data and external providers.

    Profile / Checkout (protected by authenticated session)
            -> DeliveryLocationPicker route (returns selection or null)
                   -> PickerController (one interaction generation, status)
                   -> MapSurface / MapControllerPort -> configured flutter_map adapter
                   -> LocationService -> geolocator adapter (Phase 13)
                   -> AddressGeocoder -> native geocoding adapter (Phase 14)
            -> user-reviewed delivery address + optional pin
            -> ProfileRepository / OrderRepository (existing UID checks and transaction)
    Orders -> SavedOrder snapshot -> read-only MapSurface (never LocationService)

Proposed files, not created as Dart in this phase:

| File / API | Responsibility |
|---|---|
| lib/models/delivery_location.dart | Immutable provider-neutral coordinate and optional measured accuracy; factory validation, serialization/deserialization, value equality. No plugin types. |
| lib/services/map_provider.dart, lib/widgets/delivery_map.dart | Config validation, map surface/controller abstraction, error states; one map surface on active route only. Fake surface for widget tests. Renderer translates domain data to LatLng only at boundary. |
| lib/screens/delivery_location_picker.dart | Local candidate + confirmed pin, explicit confirm/cancel, manual selection, accessible controls, address preview. Constructor receives optional initial selection and provider ports; route returns immutable selection or null. |
| lib/services/location_service.dart | status()/check permission, request while-in-use, currentPosition(timeout), openAppSettings, openLocationSettings; explicit typed results, no Firestore calls or persistent location stream. |
| lib/services/address_geocoder.dart | reverseLookup(confirmedCandidate, locale); bounded optional suggestion(s), no automatic write. No public Nominatim fallback. |
| lib/models/user_profile.dart, lib/services/profile_service.dart | Existing model/repository extended only Phase 15; user-owned address pin binding; transaction merge/delete, preserve metadata. |
| lib/models/order.dart, lib/services/order_service.dart | Existing immutable order draft, optional location payload, deep receipt comparison; keep transaction and notifier contract Phase 16. |
| lib/models/order_history.dart, lib/screens/order_detail_screen.dart | Phase 17 tolerant optional pin parsing and read-only preview; text still available. |

Map and location service state are independent: map-disabled/no internet does not mean permission refused and permission refused does not mean map unusable. Map preview only shows explicitly confirmed usable pin. Native location acquisition is not necessary to manually pan/tap.

### Picker state contract

- States: idle/unselected, candidate, locating, permission denied, settings required, service disabled, location failed/timeout, reverse-looking-up, address-suggestion available/unavailable, confirmed, dismissed. Map rendering status separate: disabled/loading/ready/error. A no-pin initial center cannot become confirmed merely by camera movement.
- User tap or explicitly chosen fixed-center drag establishes a candidate. Camera panning alone cannot persist anything. Identify pin as pending; render one pin; confirm only valid candidate. Cancel/back returns null and leaves caller unchanged. A confirm is local selection, not a Firestore write; only explicit profile save or Place order commits.
- For device sample, use supplied position time transiently to reject stale fixes (default design max age 60 seconds; make testable). Accuracy is estimate not address proof. Offer approximate/low-accuracy (design threshold >100 m) messaging and manual refinement; allow a customer-reviewed pin with low accuracy but never silently treat it as precise. A new manual pin after a GPS result becomes manualPin and drops measured accuracy. A pan without selection does not alter confirmed source.
- Explicit reverse lookup after user chooses a candidate or taps "Suggest address" and accepts applicable notice; no geocoding on every pan. Native backend may use Internet; do not send phone, account ID, raw profile address or auth token. Suggest city/street separately, review user edits and never fabricate house number/landmark. Reject empty/quota/error; keep original text. In demo mode only synthetic data may be sent to public demo map (never current real user coords).
- Use generation ID, route lifetime, mounted/disposed check, and active UID/session epoch after each async boundary. Increment/invalidate on new selection, retry, cancel, logout, external auth change, route dismissal; cancel cancellable subscriptions/HTTP requests, ignore late results from noncancellable calls. Do not apply results if input revision changed. Debounce taps, one acquisition/lookup at a time; location request 15 seconds, reverse lookup 8 seconds (design defaults), explicit retry only. Do not start new work on app resume. Closing a route cancels or ignores results; if a native OS request cannot cancel immediately, do not claim it stopped until complete; no background delivery.
- Keep top-level auth route clearing, host key, theme, app session and existing notification permission separate from location. Restore UI after rotation/resume without automatic prompt; recheck permission after return from settings, do not auto-acquire. For process restart (e.g. precise-to-approximate downgrade) load only committed profile; never restore unsaved private draft in shared prefs.
- Only the configured provider may render personal location. Disabled or demo-only provider must not silently send real GPS or saved personal pin viewport to community tiles. Text-only address is always supported; if location capture without map is offered, require explicit user-reviewed confirmation, no false map preview.

## 2. Android foreground permission design

Declare in Phase 13 main manifest (not now):

    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />

The app benefits from a user-requested more accurate delivery pin; offer approximate and manual mode. On Android 12+ request coarse and fine together through the adapter; detect actual permission/accuracy. Do not request background location, continuous foreground-service location or persistent notification. Review merged manifest for the selected plugin: no new location service/permission beyond this one-shot foreground use. If transitive plugin requires an extra declaration for optional streams, verify one-shot behavior works without that permission and remove any unnecessary merged declaration after compatibility validation; do not break the pre-existing Orders notification. Do not initialize new permissions on splash, launch, navigation, login or profile load.

| State | Action / UX | Verification |
|---|---|---|
| Manual map selection | Does not query permissions; text fallback | Fake service zero calls |
| User taps Use current location | Show rationale explaining map pin and confirmation; only continue if explicit | One request; no location saved |
| Service off | Clear location service message, open device settings only on tap, manual selection | Fake service off, no acquisition |
| Permission never requested / denied | OS request from explicit tap; on denial explain manual option; no repeated prompt loop | Denial tests, retry requires gesture |
| Permanently denied | Offer app settings, manual option | No repeated request |
| Precise or approximate foreground grant | Recheck accuracy after grant; request one fix with timeout; distinguish reduced/unknown and estimate | Both grants and one-time grant tests |
| Permission revoked / restricted / unsupported | Stop/ignore current work, report state; return to text/manual editing | Revoke during request, resume |
| Timeout/no valid/fresh sample | No fallback to fake (0,0) or last-known without explicit review; retry and manual | Invalid NaN, stale, timeout and platform exception tests |
| Lookup unavailable/rate-limited | Address remains editable; pin selection can remain confirmed if address is user-reviewed | Error, empty, timeout, user-edited text tests |

References: Android https://developer.android.com/develop/sensors-and-location/location/permissions/runtime ; https://developer.android.com/develop/sensors-and-location/location/testing ; geolocator https://pub.dev/packages/geolocator/versions/14.1.2 ; native Geocoder https://developer.android.com/reference/android/location/Geocoder .

## 3. Firestore schema — additive and backward-compatible

Current profile `users/{uid}`: name/email/createdAt and optional phone/city/address.
Current order `users/{uid}/orders/{orderId}`: delivery {name, phone, city, address}, items, totalPaisa, itemCount, status, createdAt. Cart/products unchanged. No new collection, geo-query, index/backfill, location history or previous addresses. No public docs.

Core optional `deliveryLocation` map for a **confirmed** location:
- latitude: Firestore number (int or double), finite, [-90, 90], longitude finite [-180, 180]; no string, bool, null, NaN, infinity. 0,0 is valid only if explicitly selected, never a sentinel.
- source: one of manualPin/device. device only for unchanged user-confirmed actual device sample, not a claim of proof; manual reposition becomes manualPin.
- accuracyMeters: optional for device only; finite >0, <= 20,100,000 technical upper guard excludes infinity and meaningless >half-Earth scale. Omit when unknown; do not store an invented accuracy. Do not store device identifier/permission history/raw time. No raw geocoder response.
- All other keys rejected; optional field absent for text-only. Explicit remove via FieldValue.delete on existing profile doc, or omission on create. Null is not a writable value. Keep location optional even if user granted permission.

**Important refinement to the master plan:** profile pin also has required `addressBinding` (object with exact city and address strings copied from the persisted user-reviewed address). This is additional metadata, not new location history. It protects against an existing v3.0 profile client which merges changed city/address but leaves unknown deliveryLocation untouched. Without this, a newer client could silently autofill an old pin for a new address. Binding is local to profile only; order's immutable delivery snapshot already holds its own city/address, so order pin omits binding. Exact trimmed persisted string equality; no fuzzy matching. If either text field changes or is erased, mark pin unusable immediately, clear on an updated client save unless reconfirmed; old client can leave it untouched, new client must ignore stale binding. Both city and address required/nonblank to save a profile pin; the existing text-only profile may have blank optional city/address (existing behavior). The binding has no extra personal information beyond duplicate text and is kept in the same owner document.

Synthetic example data for design review only:

    users/demo-user (profile)
      city: "Demo City"
      address: "Example street 1"
      deliveryLocation:
        latitude: 30.25
        longitude: 70.25
        source: "manualPin"
        addressBinding: {city: "Demo City", address: "Example street 1"}

    users/demo-user/orders/<20-character-attempt-id> (delivery subsection)
      delivery:
        name: "Demo Customer"
        phone: "03000000000"
        city: "Demo City"
        address: "Example street 1"
        deliveryLocation: {latitude: 30.25, longitude: 70.25, source: "manualPin"}

Names/address/coords are illustrative; no actual customer data. For existing users without deliveryLocation, behavior remains identical. For malformed, null, stale or unknown location values, keep otherwise valid profile/order, treat pin as unavailable (text fallback, optional generic message, no sensitive logs). Do not catch an invalid *required* order field as though order were valid. Keep exact historical pin even if customer edits profile or old client changes text. Read-only order map never invokes geolocation permission.

### Profile write semantics

ProfileRepository remains UID-bound. New UI loads using existing generation checks; on save serializes address + confirmed pin together. Need distinguish preserve unchanged, replace, and remove sentinel to avoid merging sub-map and retaining old optional accuracy/binding keys. For existing document, transaction update uses exact top-level deliveryLocation map replacement or FieldValue.delete; ordinary fields merge. For nonexistent document create only valid fields plus existing auth-owned email/createdAt; omit location if none. No raw pin queued from unauthenticated/session-changed UI; after await check session. A stale pin is excluded from use immediately when address changed; subsequent explicit profile save clears it unless reconfirmed. Old clients using ordinary field merge keep existing pin object untouched; new client never treats mismatch as usable. Do not eagerly perform migrations or update location at read time.

### Checkout consistency

Treat city/address/pin as one group, including dirty tracking from user taps that select, cancel, clear or edit. If either city/address typed (even typed then erased) don't inject pin from late profile response. If one text field manually edited, preserve existing autofill behavior for other untouched text fields but keep pin off until explicit selection. An explicitly confirmed pin must bind to final reviewed city/address; any later text edit invalidates until renewed. One-off checkout location never alters profile; keep profile save a separate deliberate operation. Avoid implicit profile write when order creation succeeds. Freeze deep immutable delivery location, line items, price and attempt ID together; no map edit/location reload while ambiguous attempt exists. Forward order payload unchanged through transaction/notifier.

OrderDraft.matchesStored currently uses shallow sameMap; extend to recursive structure with exact key sets, list ordering and validated numbers (int/double equal numerically for coordinates; no strings/bools, no epsilon, no NaN). Missing optional field differs from any present location. A receipt of same order ID with different location must not be treated as success or clear cart; identical retry recovers existing receipt. Keep existing immutable orders/cart atomicity and notification duplicate protection.

## 4. Reference Firestore rule change design (not deployed or written as executable rules)

Existing rules owner(uid), auth token email and creation timestamp, metadata diff restrictions, product/catalog rules, cart bounds and order immutable constraints stay. Rule helper pseudocode to implement with Map.keys.hasAll/hasOnly, type predicates, explicit closed numeric range conditions and membership guards. See https://firebase.google.com/docs/firestore/security/rules-fields .

    coreLocation(pin, permittedKeys):
      require pin is map; all required keys latitude/longitude/source; only permitted keys
      require latitude/longitude is number and within finite closed ranges
      require source string == 'manualPin' or 'device'
      if accuracyMeters present: require source == device and numeric 0 < value <= 20100000
    profileLocation(profile):
      if deliveryLocation absent: allow
      else require coreLocation(pin, coreKeys + addressBinding)
           AND addressBinding is map with exactly city,address, both nonempty size-limited strings
           AND boundCity == profile.city AND boundAddress == profile.address
    profileCreate: keep baseline owner/email/time/fields checks, extend allowed keys by deliveryLocation,
                   require profileLocation(new)
    profileUpdate: keep owner/base field validation and existing field diff allowlist extended by deliveryLocation;
                   if location top-level field unchanged, allow ordinary valid profile updates
                   (legacy stale binding may remain; readers must suppress)
                   otherwise require profileLocation(new) [absence = removal].
    orderCreate: retain exact order top-level requirements and all field/cart checks;
                 delivery keys allow optional deliveryLocation only;
                 if present require coreLocation(pin, coreKeys)
    orderUpdate/orderDelete: remain denied to clients;
    read: authenticated document owner only; no public access; no broad rules/wildcard shortcuts.

Changed/new malformed pin, null, unknown fields, missing binding, source spoof outside enum, mismatched binding and manual accuracy rejected. If old doc contains malformed immutable/unrelated pin, unchanged pin still permits otherwise valid legacy ordinary field edits (reader hides pin); updated client clears on valid save. A malicious owner can send syntactically valid arbitrary coordinates; client/rules enforce format/ownership not physical GPS truth. As baseline already states, client-order price/payment authority isn't proven by reference rules; separately scoped backend hardening needed for commercial use. No changes to that behavior now.

Write test cases using *isolated* demo-shopease-a3 emulator, not live project:
- Owner old/new profile create, ordinary legacy write after pin added, stale pin suppressed in reader, explicit whole-map replace/delete, preserve metadata; signed-out/cross-account read/write fail.
- Reject invalid nested types, map extras, missing fields, null, bounds, manual accuracy, bad binding and write of auth metadata.
- Old order no location, new valid location with immutable snapshot, invalid nested location atomic batch reject without cart deletion, attempt mismatch, duplicate notification, update/delete rejection, order read cross-account fail. Old clients continue legacy orders unchanged.

Rule rollout: back up/export existing **reference** and authorized live rules externally, review actual existing live data and other clients; first use isolated rules suite. Only if owner explicitly approves, deploy backward-compatible additions (not a blanket replacement) before updated clients write new fields. Rollback order: stop new location writes (disable feature/rollback client) then decide compatible rules rollback; retain readable historical orders/legacy fields; never delete records solely for rollback. No deployment in this phase.

## 5. Privacy, security, UX and QA acceptance

- Collect one user-consented foreground fix only. No background permissions/foreground service stream, real-time tracking, external sharing without an explicit user action. Disclose third-party tile/geocoding lookup, approximate availability and retention; support manual entry, pin removal and profile edit. No upload of raw search text/private data to public Nominatim. External map action (Phase 17) explicitly opens only historical destination coords; never include user ID, order ID, phone, token or current GPS. Before opening external app, indicate provider receives destination. Do not create routes/ETAs.
- Keep delivery data owner-only; no SharedPreferences location, analytics events, debug logs, error dumps, notification payload containing coordinates/address. Tiles may imply viewport and IP; use configured approved provider, keep synthetic demo separate. Protect account switching memory; no persistent per-user location UI cache. Firestore underlying local cache must not be exposed to other accounts; use existing UID binding, clear in-memory state on logout and review cache policy for shared device; don't claim server deletion when location remains in immutable historical order under existing order retention. Include retention rationale in final privacy guide.
- Preserve navy/orange/light-blue, controls with labels/tooltips, contrast independent of pin color, focus / talkback / 48dp target, attribution visible, safe-area and keyboard, scroll-friendly address panel on small screens, both themes. Do not promise dark basemap if chosen tile provider only supplies light licensed tiles; chrome follows theme. Reuse theme scope; don't hold map active offscreen. Preview deliberately opened only; no expensive tile downloads on order list or hidden profile screen. Handle map missing provider, timeouts and no network separately from Firestore.
- Full regressions: auth and logout; catalogue/details; cart and totals; existing checkout validation/trusted transaction/retry; profile merge; persistent theme/share/contact; bottom tab and notification handling; paged UI/responsive, all old history and new snapshots. Unit tests using fakes, widget tests on small/large layout & dark/light; fake tile server/cache only; emulator negative rules tests; debug/release APK, Android foreground permission tests (API 31+ including approximate and Android 14+ service behavior); live provider and Firebase test account only under owner approval. Never claim physical device tests based on APK build.

## 6. Verification scope of the Python design checker

The JSON contract and Python offline checks cover field-shape constraints, stale binding, legacy update decisions and nested equality as reference vectors. They are not Flutter code, Firestore rules evaluation, or a substitute for SDK/Android/runtime tests. Port these vectors to Dart and isolated Firestore emulator tests in Phases 15/16/18. No runtime integration exists in Phase 10.
