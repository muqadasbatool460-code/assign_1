# Phase 10 — Provider and dependency decision (ADR-ML-001)

Date reviewed: 21 December 2026. Decision: choose **flutter_map** as the in-app renderer, use a configurable HTTPS raster tile layer, select **public OpenStreetMap standard raster only for limited, non-sensitive classroom demonstrations**, and **geolocator** for user-requested single foreground device fixes. Address assistance: **geocoding** adapter to native Android geocoder, with explicit user-requested reverse lookup and text fallback. No paid account is required to implement the renderer, permission flow or classroom demos. Actual personal delivery-address viewing must use a configured provider whose privacy/usage terms permit that use, or a self-hosted tile source. Do not promise public tile uptime, production entitlement, or offline maps.

## Provider evaluation

| Option | Decision | Reason |
|---|---|---|
| flutter_map + configurable OSM-derived raster tiles | Selected | Pure-Flutter renderer; compatible API supports pan, zoom, markers and inspectable tile interactions; tile service replaceable. No mandatory Google Maps SDK key/billing. |
| Public OSM standard tiles | Selected for synthetic/demo use only, explicitly configured | Community server policy allows modest normal interactive use subject to identification, caching, attribution and privacy. Not unlimited, no service guarantee; no personal address or GPS data submission. |
| Approved hosted/self-hosted OSM-derived tiles | Live-ready configuration target, service not provisioned | User-approved terms and privacy, budget if applicable, appropriate licensing and quota. Keep source replaceable; no account or billing changes at Phase 10. |
| google_maps_flutter + Google Maps SDK | Alternative, not installed | Billing-enabled Google Cloud project and restricted key required; native integration and key provisioning introduce additional build/setup obligations. Choose only if separately requested/authorized. |
| Native Android geocoder | Selected for optional address suggestions | No app-owned billable geocoding API key. Backend availability/accuracy and usage terms vary; lookup may use network; get user confirmation first and keep manual fallback. |
| Public Nominatim | Not used | Not suitable for automatic private delivery-address lookup/autocomplete. Never pass home address/user identity or private location to it. |

## Phase-specific candidate pins — not installed yet

| Package | Candidate exact version | First owning phase | Published compatibility facts / follow-up |
|---|---|---|---|
| flutter_map | 8.3.2 | 11 | Pub.dev lists Dart 3.6 minimum and Android support. Mature v8.3 line with caching since 8.2. Verify Flutter constraint, transitive constraints and actual map/widget API via local solver. |
| latlong2 | 0.9.1 | 11 | Dart 3.0 minimum. Official map installation requires direct latlong2 if imported. **Candidate only**; full flutter_map 8.3.2 transitive version bounds were not retrievable from public metadata. If solver rejects 0.9.1, select the supported exact 0.10.x or other matching release after checking the package manifest, document the decision; do not force overrides. Validate coordinates independently (0.9.1 removes range asserts). |
| geolocator | 14.1.2 | 13 | Dart 3.5 minimum, documented AndroidX and compile SDK 35. 14.1.1 example migrated AGP/Kotlin close to our baseline. Actual Android platform implementation can resolve to newer compatible version; inspect SDK/manifest changes and pin lock. |
| geocoding | 5.0.1 | 14 | Dart 3.3 minimum listed; v5 API uses Geocoding class with constructor locale and 5.0.1 fixes locale handling. Native Android/iOS/macOS. 4.0 introduced compile SDK 35; confirm resolved Android platform implementation rather than assuming its requirements unchanged. |
| url_launcher | keep existing ^6.3.2 | 17 | Already used by settings. Reuse for explicit provider/external map action, no extra launcher package. |

Flutter 3.47.9/Dart 3.13.7 meets the published Dart minima. This is a **metadata-level review, not a resolved dependency graph, Android build or guarantee of compatibility.** Transitive Flutter, intl, http, path_provider, UUID and plugin platform constraints may interact with the retained Firebase/share/notification versions. Do not add packages in Phase 10. Keep old lock and source byte-identical. On the Windows project do the following per phase:

1. Run `flutter --version`, `flutter doctor -v`, `flutter pub get` and capture the locally regenerated lock before adding the new plugin group.
2. In Phase 11, add the exact candidate map and coordinate package versions; resolve, inspect `flutter pub deps --style=compact` and `flutter pub outdated`, check lock diff. If a candidate fails resolve, review official constraints, select supported compatible exact pins; never override or upgrade unrelated packages without documenting why. Keep existing direct dependencies and baseline AGP/Kotlin flags unless actual incompatibility is demonstrated.
3. Do `flutter analyze`, `flutter test`, `flutter build apk --debug`. Repeat in Phase 13 for geolocator and Phase 14 for geocoding. Confirm merged Android manifest has only required location permission declarations, not unintended background/foreground service capabilities. Keep generated lock once verified; do not manually edit it.
4. Local SDK is absent here; no install, dependency solve or APK result is being asserted. Buildable configuration is an explicit next-phase exit gate, not presumed.

## Tile configuration contract (Phase 11)

Use application-owned config passed to the renderer, not package constants scattered across widgets. Example development inputs (conceptual; no runtime defines added in Phase 10):
- `SHOPEASE_MAP_MODE=disabled|demo|configured` (safe absent default: disabled, with instructions; classroom test selects demo explicitly).
- `SHOPEASE_TILE_URL_TEMPLATE`: required for configured mode; use an approved HTTPS host and placeholders {z}, {x}, {y}. No user-supplied arbitrary URLs, cleartext, embedded account/session credentials, or UID/address/phone/pin query strings.
- `SHOPEASE_TILE_ATTRIBUTION`: required visible provider/license text and approved link. Configured provider must supply correct attribution; demo uses OpenStreetMap contributors link https://www.openstreetmap.org/copyright and optional map issue link https://www.openstreetmap.org/fixthemap.
- Demo: exact `https://tile.openstreetmap.org/{z}/{x}/{y}.png`; app identification `ShopEase/3.1 (com.example.assignment1)` or equivalent clearly identified native User-Agent. Verify actual emitted header on a local mock, not simply source inspection. Send no fake Referer, auth/token headers, GPS payload or address. Use non-sensitive synthetic locations for classroom verification. Never route actual user's personal delivery locations through public-demo mode. For real delivery require configured approved provider; the location service may still allow text-only delivery or user-reviewed location capture where provider disabled, without sending data to public tile source.
- Display attribution visibly and accessibly on map alongside controls. Use ordinary on-demand viewport tile requests, no broad prefetch/bulk/offline export/no-cache headers. Enable persistent built-in cache (v8.2+), respect HTTP Cache-Control/Expires/ETag, check real revalidation/304 behavior; if client cannot read cache headers enforce minimum seven-day freshness for public-demo tiles, with sufficient bounded cache capacity. Do not override explicit HTTP freshness by default. Cache never a promise of offline mode. Test repeat-view request counts against local synthetic tile responses, not load on community servers.
- Native raster map UI zoom 3–18 for demo, no shop/warehouse route assumed; initial synthetic city/region center is explicitly unselected; no fabricated location. Latitude/longitude validity independent of Web Mercator display limits (about 85.0511 degrees latitude); if a valid geo coordinate is not displayable, preserve text and show a map-unavailable notice instead of drawing a false pin. No implicit normalization of stored longitude.
- Delay network-backed map construction until map screen/preview is intentionally opened and authorized mode/disclosure accepted; absent or invalid config => disabled state and manual address. Do not initialize provider on app startup, catalogue or hidden IndexedStack children. No location acquisition in Phase 11.
- Provider requests reveal IP/viewport; disclose before a real customer uses configured network map and confirm provider data policy. Keep tile cache separate from user profile, no pin in URI or filenames beyond provider tile indices, clear memory/session state at logout; consider cache deletion on shared devices consistent with provider terms. No analytics recording viewed locations.
- Tests should use fake provider tiles/controllers; never live public tiles in automated tests. A single manual classroom session with synthetic coordinates may be used later after inspecting policy prerequisites. No keys needed for demo; production tokens if required must follow chosen provider's restricted client-token policy. An APK cannot hide a server secret; never package server/service-account keys.

## Official references reviewed

Publication/version pages as retrieved on review date; recheck exact APIs when implementing. These are links, not runtime dependencies.
- https://pub.dev/packages/flutter_map/versions — Dart minima
- https://pub.dev/packages/flutter_map/versions/8.3.2 — package metadata and direct dependencies
- https://docs.fleaflet.dev/getting-started/installation — renderer and coordinate dependency
- https://docs.fleaflet.dev/layers/raster-tile-layer/caching — built-in cache and header behavior
- https://pub.dev/packages/latlong2/versions and https://pub.dev/packages/latlong2/changelog
- https://pub.dev/packages/geolocator/versions/14.1.2 and https://pub.dev/packages/geolocator/versions/14.1.2/changelog
- https://pub.dev/packages/geocoding/versions/5.0.1 and https://pub.dev/packages/geocoding/versions/5.0.1/changelog
- https://operations.osmfoundation.org/policies/tiles/ — service limits, data policy, attribution, caching
- https://operations.osmfoundation.org/policies/nominatim/
- https://developers.google.com/maps/flutter-package/overview and https://developers.google.com/maps/flutter-package/config
- https://developer.android.com/reference/android/location/Geocoder — best-effort native geocoding, possible network/error
