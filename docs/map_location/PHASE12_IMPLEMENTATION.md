# Phase 12 — Manual delivery location picker

## Baseline and scope

Input: ShopEase_Map_Location_Phase11.zip (SHA-256 b5a58dbf2715c26cc130232a51195bf04c5d9f5bb41559c15a8ff354dd007b6c, 181 files).
All previous functionality and the Phase 10/11 provider decisions are retained.
No new dependencies, app permissions, Firebase schema/rule changes, platform or theme changes.
Three previous files are intentionally modified, using SHA-256 change chain in docs/phase12_intentional_changes.json.
App version and Android identity are unchanged.

## Components and ownership

| Component | Responsibility |
|---|---|
| DeliveryCoordinate | Immutable, numeric and finite geographic coordinates. Rejects malformed data instead of clamping or rounding; latitude +/-90, longitude +/-180. Separately checks Web Mercator latitude +/-85.05112878. |
| DeliveryLocation | Confirmed manual domain value; Phase 10 core serialization uses latitude, longitude, source=manualPin. No measured accuracy field. Strict parsing rejects extra/invalid keys. |
| ManualPinDraft / ManualPinSelection | Isolated edit transaction, no implicit pin from camera. One result on confirmation; cancel/clear, readiness gating, and classroom/delivery scopes. |
| MapSurfaceSpec / RasterMapSurface | Optional tap callback and centered selected-pin marker; adapter translates the SDK coordinate to validated domain coordinate. No selection in original map preview. |
| DeliveryMap | Preserves consent, attribution, controls and generation-safe loading/retry; provides tap and explicit center selection, plus readiness callback. |
| ManualLocationPickerScreen | Owns draft, presents map and accessible preview, returns immutable confirmed result or null. |
| LocationPinPreview | Reusable compact coordinate presentation with theme colors and live region; six decimals visually only. |
| pickDeliveryLocation | Typed reusable real-delivery-only route launcher, for later profile/checkout integrations. |
| LocationPickerPreviewScreen | Reachable from Settings; holds a route-local confirmed preview with edit and clear. Cancellation/back leave the previous confirmed preview unchanged. |

Manual placement is deliberate: a tap repositions the pin; moving the viewport alone does not.
The center crosshair is a visual aid; its separate button chooses the center.
Map readiness requires consent, controller attachment and at least one successful decoded tile
in the current attempt; failure/timeout disables selection and confirmation until recovery.
A retry preserves viewport and draft, and obsolete callbacks are ignored.
This Phase 11 readiness contract is not a per-tapped-tile completeness or address verification guarantee.
No automatic zoom threshold is enforced; users should visually inspect at an appropriate zoom.
After provider change, selection draft and consent reset. Android back and Cancel discard unconfirmed changes.

## Provider and privacy

The map provider remains disabled by default. Demo uses the Phase 11 public OpenStreetMap
tile endpoint **only for classroom public-landmark practice**. Confirmed demo pins cannot
be returned by the delivery API or seed a real delivery edit. For real use, the operator must
configure an approved raster tile provider and ensure its terms permit real delivery-location use.
Follow MAP_LOCATION_PHASE11.md and PHASE11_IMPLEMENTATION.md for the HTTPS template,
provider approval and attribution build flags. Consent is requested before tiles are instantiated.
Tile requests can disclose IP and viewed map regions to the selected provider.
No personal delivery information should be used in classroom mode; it is not a mechanism
that can geographically detect a private home. The preview stores state in memory only.
No address, coordinates, or raw provider errors are logged by the new picker; no GPS,
geocoding, profile or order persistence. Existing manually typed delivery addresses remain usable.
GPS and reverse lookup belong to Phases 13/14; profile and checkout storage belong to Phases 15/16.
The strict core manual parser will need extension when those phases add their own fields.

## Acceptance checklist

- Default mode: view the Settings entry, see maps unavailable, continue shopping.
- Demo: Open map only after consent; inspect attribution; use a known public location.
- Tap an identifiable landmark to show one marker and its coordinates; tap another to move it.
- Pan and zoom without changing pin, then explicitly select the center.
- Clear the pin; Confirm disables until another valid selection.
- With a selected pin, lose network and trigger a tile error; Confirm disables. Retry and reselect if necessary.
- Confirm, inspect preview, edit and cancel; initial confirmed preview remains unchanged.
- Use Android back mid-edit; same confirmation remains. Clear preview or leave route to discard it.
- With approved provider only, test a real selection returning DeliveryLocation with exact numeric values.
- Repeat in light/dark and compact portrait/landscape; verify scrollable lower panel and map gestures.
- Regression: sign in, catalogue, cart, checkout, profile, orders, notifications, original map preview, settings/logout.

No live provider, APK or UI runtime validation is claimed until local SDK and Android tests succeed.
