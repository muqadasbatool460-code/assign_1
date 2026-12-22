# Phase 15 — Profile delivery location and persistence

## Scope and provenance

Input: ShopEase_Map_Location_Phase14.zip
SHA-256: 650307b8a65b251fe6a696f2b39acc4c1c3aaad8099b655259cf6e066b4176a7
226 input files. Extracted into a fresh directory; original archive retained.
See phase15_input_sha256.json and ../phase15_intentional_changes.json.

Approved contract: phase10_contract.json and PHASE10_ARCHITECTURE_SECURITY.md.
Version, packages, theme, app identity, platform declarations, provider approval
and Android build files unchanged. Only Profile storage and entry to the existing
picker are now enabled. Checkout, orders, cart, notifications, Home and theme
retain prior behavior. No fourth tab, external map sharing, background location,
new backend, provider account, deployment or GitHub action.

## Location persistence model

Firestore owner document users/{uid} contains normal profile fields and an
optional deliveryLocation map. Synthetic example (not a real customer):

    {
      "city": "Demo City",
      "address": "Example street 1",
      "deliveryLocation": {
        "latitude": 30.25,
        "longitude": 70.25,
        "source": "device",
        "accuracyMeters": 25,
        "addressBinding": {
          "city": "Demo City",
          "address": "Example street 1"
        }
      }
    }

Core keys: latitude, longitude, source; accuracyMeters is optional and allowed
only on a device-derived pin. AddressBinding is required on the profile map
only; not part of the reusable DeliveryLocation or future order core. Address
must be nonempty, exactly trimmed and bounded (120 city / 500 street). The
helper verifies exact stored text equality before parsing the core. Coordinates
and accuracy use the strict Phase 14 parser. Geographic range in the rules is
[-90,90] / [-180,180] as approved; the raster client additionally rejects
non-renderable polar coordinates (abs(latitude) > 85.05112878). Such a location
is unavailable to the UI even if a geographic-rule-valid record exists.

UserProfile.fromMap is backward compatible: absent pin means text-only;
malformed or stale pins are hidden, not replaced by a fabricated default, and
a generic warning tells the owner they will be cleared on a subsequent Save.
Reads never migrate or mutate Firestore. AddressBinding is necessary for older
clients, whose ordinary merge can alter profile city/street without touching
the optional map. New readers ignore the old pin if the strings differ.
Map serialization makes a fresh map and preserves no provider metadata.
No raw GPS sample, timestamp, lookup result, permission history or UID in the
map. The binding duplicates only the existing reviewed address.

## UI and session behavior

- The main authenticated host creates and retains a LocationSession per UID,
  passing it to ProfileScreen. Existing keyed tabs and auth redirect stay.
- The screen holds a local draft with pin/source/accuracy/coordinates, a preview,
  edit/remove controls and unsaved-state feedback. It uses the existing theme
  and scrollable width-constrained form. No map or GPS request on profile load.
- For private selection, the configuration must be approved and non-demo, with
  a currently authenticated session. Passing the last saved/current draft pin
  centers the picker after the existing map-consent gate; no tiles are sent
  before consent. The reusable picker gets the unreviewed city/street draft.
- New opt-in requireReviewedAddress flag requires city and street reviewed for
  this exact candidate. Moving the candidate invalidates its previous review.
  The Phase 12–14 preview retains its optional-address behavior. The address
  review route still permits manual correction, failed geocoding, cancellation.
- A verified structured result changes only the form draft, not storage. A
  classroom, pin-only, incomplete, null or stale result is rejected or ignored.
- Remove and direct address edits immediately invalidate the draft; edits to
  unrelated fields retain it. Once invalidated, even changing text back does
  not silently restore the pin. Reconfirm it or Save with text only.
- Save validates all fields, freezes current draft, blocks duplicate in-flight
  submissions, and calls ProfileRepository. Error leaves the draft and retry;
  success restores the saved preview. Server-only reads retain loading/error
  retry handling. No local disk storage of drafts.
- Pending picker/load/save completions are checked against mounted/generation/
  original session. Session invalidation clears pin/address/name/phone and
  suppresses the old form. Host auth changes remove old protected routes.
  Already submitted authenticated Firestore transactions cannot be retroactively
  cancelled; owner rules and fixed document UID prevent cross-account writes.

## Firestore write and rule behavior

Existing document: transaction read, verify session, update only editable fields;
the top-level location map is replaced as a whole with addressBinding (not nested
set merge). If no usable confirmed pin, omit it in the model and use FieldValue.delete
only when the field exists. This removes prior accuracy or malformed keys, not
the profile's street/city. Missing document: create valid fields with authenticated
email and server createdAt, no null/deletion sentinel. Existing unrelated
metadata/email/createdAt preserved. Like the existing full-profile editor, the
latest successful full-form save wins if two devices edit concurrently; there is
no remote multi-editor conflict-resolution UX in this phase.

Reference rules:
- Existing owner-only read/create/update restrictions and metadata protections;
  no new grants for nested documents or unauthenticated/cross-account access.
- New or changed location requires allowed keys and numeric bounds, recognized
  source, positive finite device accuracy if present, and exact valid binding.
  Delete is allowed. A newly written null or malformed location is denied.
- An unchanged legacy map is allowed during otherwise-valid old-client field
  merges, including after city/street changes. New clients suppress stale maps
  and clean them up on explicit save. This is backward compatibility, not
  server-side proof of the delivery address or the location source.
- Order rules remain unchanged. No order location field writes until Phase 16.
  Cart, product and immutable order rules retain exact original behavior.
- Firestore reference rules remain disconnected from the live firebase.json;
  local firebase.emulator.json is the only rules harness config.

Official reference APIs reviewed for implementation:
https://firebase.google.com/docs/firestore/security/rules-fields
https://firebase.google.com/docs/reference/rules/rules.MapDiff
https://firebase.google.com/docs/reference/rules/rules.String
https://pub.dev/documentation/cloud_firestore/latest/cloud_firestore/Transaction-class.html
https://pub.dev/documentation/cloud_firestore/latest/cloud_firestore/FieldValue-class.html

## Rollout and rollback

Review and back up the actual deployed rules outside this project. Test the
additive profile-only changes with the isolated demo emulator and existing
legitimate profile/cart/order flows. Only with owner approval, deploy the tested
change before allowing updated clients to write new pins. Do not deploy the
reference file blindly. New location writes fail safely if the rules are not
compatible. Older clients still work with existing text-only profiles and
unchanged optional fields. Roll back the client/disable real selection before
changing live rules; preserve any previously saved fields and historical orders.
No live rules deployment, user migration, real account changes or provider
configuration were performed during this phase.
