# Phase 19 — Maps, GPS and delivery address guide

## Choose the build mode

| Mode | What is enabled |
|---|---|
| disabled (default) | Existing catalogue, text-only checkout, profile, settings and orders; saved pin details if available, separate external Maps confirmation, device-location diagnostic; no in-app tile requests |
| demo | Public landmark map in Profile > Settings > Map preview and Delivery location picker; manual practice selection; no private pin saving, GPS-assisted map/lookup or historical private map on the demo provider |
| configured | Full real delivery map/picker and GPS-assisted positioning in profile and checkout; read-only stored order destination; optional separately enabled address suggestions |

The separate Profile > Settings > Device location diagnostic is a foreground
permission/GPS test independent of the tile provider; do not use personal
locations for classroom demos. Confirm the screen's actual behavior on Android.
Nothing requests GPS on app startup or uses background tracking.

To build the classroom variant:

```powershell
flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=demo
```

Use the public tiles only for modest interactive public landmark practice,
with attribution visible. No personal data, bulk fetching, offline tile
downloads, scraping, or prefetching. Public OSM servers have policy and
capacity limits, not a guaranteed SLA. The app's demo cache is bounded;
check provider policy and real cache behavior; do not claim unrestricted use.

## Full configured mode

Obtain an operator-approved HTTPS XYZ raster tile service for real private
delivery use (self-hosted or contracted service). There is no account,
provider subscription or hosting preconfigured here. Review terms, allowed
usage/caching (private mode has built-in disk cache disabled), attribution,
licence, cost/quota, IP and viewport disclosure, retention and deletion.
No server credentials or billable unrestricted keys belong in the APK.

The config accepts a fixed HTTPS URL on port 443 with one occurrence each of
{z}, {x}, {y} in the path and no query, fragment, user-info or arbitrary
placeholder. It rejects public openstreetmap.org tile hosts in configured
mode. Use an approved endpoint that fits the format; do not circumvent
provider policy by aliasing the community tile server. Provide a genuine
HTTPS attribution/legal URL with no query/fragment and a concise label.
Below are placeholders; replace them before building:

```powershell
flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=configured --dart-define=SHOPEASE_TILE_PROVIDER_APPROVED=true "--dart-define=SHOPEASE_TILE_URL_TEMPLATE=https://YOUR-APPROVED-TILE-HOST/{z}/{x}/{y}.png" "--dart-define=SHOPEASE_TILE_ATTRIBUTION=Your provider attribution" "--dart-define=SHOPEASE_TILE_ATTRIBUTION_URL=https://YOUR-APPROVED-TILE-HOST/license"
```

When authorized, append `--dart-define=SHOPEASE_GEOCODER_APPROVED=true` to
enable native Android reverse address suggestions. Without it, manual
review/edit still works. Change --debug to --release for the local
assignment release build. Support email can be configured separately:
`--dart-define=SUPPORT_EMAIL=your-approved-email@example.com`. Replace it
with the actual authorized address (not fictional). Do not enter real keys
or personal addresses in build commands, provider templates or commit
history. Build only after approval; the consent flag is not itself evidence
of approval. If configuration is incomplete, text checkout remains available.

## User workflow

1. Log in. Home loads products, tap a card to view details; add items to cart.
2. Open Profile, complete full name, phone, city and street address. Tap
   **Select on map or use GPS** (or Edit delivery pin) when configured.
3. Read the provider disclosure and tap **Open map**. Pan/zoom or tap the
   map to position the marker. Initial map center is a public region, not a
   measured personal location; a selection requires deliberate confirmation.
4. If desired, choose **Use current location**. Allow foreground location
   only if comfortable. Android may offer approximate or precise location.
   A displayed device estimate is not proof of exact delivery position.
   If permissions are denied, permanently denied, location service disabled
   or the sample times out, use the manual pin or text address. App/location
   settings can be opened as appropriate; no second automatic permission
   prompt or background sample. GPS/suggestions are never required for checkout.
5. Review or suggest address; edit city/street, including apartment,
   landmark, floor and other delivery details. Native geocoder only suggests
   when explicitly requested and approved. If the lookup fails, correct
   the address yourself; it does not silently replace typed address.
6. Confirm reviewed address and pin; the confirmed profile draft is not
   persisted until tapping the profile Save button. To change a stored
   pin, repeat selection. Remove pin or change city/street independently to
   clear the old binding when saving. Cancelling restores the previous draft.
7. From cart, open checkout. Saved profile details and a valid corresponding
   pin may prefill fields; edits are not overwritten. Choose a new reviewed
   pin for this order only, or remove it and use text. Checkout does not
   automatically save the changes back to Profile.
8. Confirm delivery fields and place order. An uncertain response offers
   retry of the same attempt while checkout remains open. If the process
   was killed, check Orders and the refreshed cart before attempting again.
   A confirmed order is shown and local notification may appear if allowed.
9. Orders > select order. Read its original delivery snapshot. If it has a
   valid stored pin, view its read-only map when configured. Later profile
   edits do not change earlier orders. Old/no-pin/malformed-pin orders show
   the original text. External **Open in Maps** has separate confirmation
   and sends the destination alone to the external service. Cancel if unwanted.
10. Backgrounding a loaded map stops the surface; on return tap Open map
    again. Offline/retry does not fabricate a pin or address. Light and dark
    themes remain app-wide; map imagery follows provider styling.

## Privacy notes

Only user-confirmed address and optional final pin (source and device estimate
if available) are stored, not a continuous location trace. Private tiles are
memory-only within the app's selected cache implementation; third-party
providers and SDKs may retain data separately. Firestore persistent caching is
off, so reconnect after restarting offline. Sync old local writes before
choosing to clear/reinstall; existing caches/backups are not securely erased
by this version. Android backup exclusions reduce future data transfer.
Do not share APK logs, account credentials, screenshots with private addresses,
or real customer data with a classroom audience.

Official public-service policy:
- https://operations.osmfoundation.org/policies/tiles/
- https://operations.osmfoundation.org/policies/nominatim/
- https://developer.android.com/develop/sensors-and-location/location/permissions
