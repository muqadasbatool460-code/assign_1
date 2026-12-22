# Phase 11 implementation, setup and handoff

## Source, implementation and decisions

Input: `ShopEase_Map_Location_Phase10.zip` (SHA-256 30d0b2ac981ec55e6f5aebd5bac3bbb3da36f0cb02c0f7288105637ad470d64d, 168 input files). Phase 10 architecture/provider decision retained. Phase 11 implements the renderer and access path, not location selection or GPS.

- `lib/services/map_provider.dart`: immutable provider configuration with disabled/demo/configured modes, HTTPS fixed tile template with each {z}/{x}/{y} required, no credentials/query/fragment/extra placeholders, approved flag and attribution required for configured mode, community OSM domain denied in configured mode. Public OSM demo only, exact fixed URL. No ability to enter arbitrary URL from application UI. Config is deployment-owner supplied, not a security boundary; approval flag is declaration, not verification of a provider contract. No server secrets in compiled app.
- `lib/widgets/map_surface.dart`: provider-neutral spec + controller port + renderer builder; actual flutter_map raster layer with LatLng adapter; native drag, pinch, double tap and wheel, bounded zoom 3–18, non-rotating camera, built-in bounded persistent cache (100 MiB soft size), explicit ShopEase User-Agent, no broad tile preload (panBuffer 0, modest retained margin), no HTTP error image decoding, obsolete request abortion when supported. Tile error strategy evicts failed images on disposal; tile observation reports decoded success rather than merely camera attachment. Successful tile + error = partial status; errors sticky until explicit retry. No coordinate is claimed to be user's position. Preserves camera on retry; reset returns to public overview. Map provider controls attribution URL.
- `lib/widgets/delivery_map.dart`: reusable consent-gated surface; disabled/invalid provider state; no tile creation before Open map; app themes for chrome/loading/controls/error/attribution; 15-second bounded visible initial load status, failure/partial/retry, no false success based on camera readiness, generation invalidation, cancels timer, drops old port and old callbacks on retry/dispose/provider change. Pan/zoom/reset controls and accessible status. Provider attribution remains visible below map, not hidden behind controls. Raster imagery is provider-owned (not artificially inverted); dark theme applies to surrounding UI.
- `lib/screens/map_preview_screen.dart`: map preview protected by the existing authenticated host route stack and reached from `lib/widgets/settings_section.dart` new Map preview row. No change to tabs, authentication repositories, cart, checkout, profile save, settings or notification behavior. Existing logout/auth change removes protected routes. No injected account or address; reopening starts a new ephemeral map session.
- `pubspec.yaml`: adds exact Flutter map 8.3.2 + latlong2 0.9.1 candidate pair approved in Phase 10. Direct dependency resolution against this project not run; no fake regenerated lock. Package metadata/API reviewed; public independent project's lock contains this exact pair, a corroboration not proof of compatibility with ShopEase. Keep original lock until `flutter pub get` on your SDK. Review resulting resolved lock, Flutter analyze, tests and debug build before further integration.
- Historical checks extended to recognize Phase 11's intentional dependency/route changes through explicit SHA-256 chain; four existing files changed only (pubspec, settings widget, two audit checks). All remaining input files preserved. The previous historical `docs/phase10_intentional_changes.json` still refers to runtime fix, untouched. New phase11 intentional change/file hashes record actual before/after bytes.
- Provider tests, fake surface widgets and synthetic memory-tile actual-renderer test are authored Dart tests; execute on actual Flutter SDK. Offline Python tests are source/checklist assertions, not a runtime test.

## Configuration

Default is `SHOPEASE_MAP_MODE=disabled`. No network or demo loading automatically at startup, sign-in, settings build, or map preview entry. Explicitly enable demo using:

    flutter run --dart-define=SHOPEASE_MAP_MODE=demo

Or build APK:

    flutter build apk --debug --dart-define=SHOPEASE_MAP_MODE=demo
    flutter build apk --release --dart-define=SHOPEASE_MAP_MODE=demo

Select Android target if running. On the app choose Profile > Settings > Map preview > Open map. View public landmarks/region for classroom demonstration; not a delivery picker, no user GPS, no saved pin. Standard `flutter run` or `flutter build apk --debug` yields disabled map preview and working regular shopping features. Mode is build-time; restart/rebuild with changed defines rather than hot reload.

For actual external configured provider (owner reviews usage/privacy, licensing and caching before enabling; example URLs are illustrative/nonfunctional, not live service):

    flutter run --dart-define=SHOPEASE_MAP_MODE=configured --dart-define=SHOPEASE_TILE_PROVIDER_APPROVED=true --dart-define=SHOPEASE_TILE_URL_TEMPLATE=https://tiles.example.org/raster/{z}/{x}/{y}.png "--dart-define=SHOPEASE_TILE_ATTRIBUTION=Example map contributors" --dart-define=SHOPEASE_TILE_ATTRIBUTION_URL=https://tiles.example.org/license

Replace with authorized HTTPS tile provider/attribution. Provider must support 256px raster XYZ tiles, zoom 3–18, this header/caching behavior and app usage, and require no secret URL tokens. It must not redirect to community-demo OSM tiles or unapproved service; provider approval is necessary and not established by URL validation. No provider credentials, real endpoints, paid accounts or billing configured here. Do not use community OSM for actual private delivery addresses; tile requests include viewport and IP. App takes no current device location in this phase. Do not run repeated automated requests against OSM. Verify real header and cache/revalidation on authorized local fixture/provider prior to deployment (not tested here).

## Acceptance and phase boundary

Map view has no saved/selected delivery destination; standard navigation, order, user and theme features preserved. Next Phase 12 adds explicit manual candidate and confirmation, pin state/return value using reusable map abstraction; Phase 13 GPS permission adapter; Phase 14 geocoding integration. If adding actual personal viewport, enforce configured approved mode and disclosure. Native SDK, dependency solver, map rendering, HTTP headers/cache behavior, gesture testing and actual network behavior remain to be independently validated with Flutter and Android.

API and policy references reviewed: https://pub.dev/packages/flutter_map/versions/8.3.2 ; https://pub.dev/documentation/flutter_map/latest/flutter_map/TileImage-class.html ; https://pub.dev/documentation/flutter_map/latest/flutter_map/TileLayer-class.html ; https://pub.dev/documentation/flutter_map/latest/flutter_map/NetworkTileProvider-class.html ; https://pub.dev/documentation/flutter_map/latest/flutter_map/CachedMapTileMetadata-class.html ; https://docs.fleaflet.dev/layers/raster-tile-layer/caching ; https://operations.osmfoundation.org/policies/tiles/ .
