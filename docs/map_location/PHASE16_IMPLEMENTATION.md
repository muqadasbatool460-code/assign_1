# Phase 16 — Checkout location and immutable order snapshot

## Input and scope

Input ShopEase_Map_Location_Phase15.zip, SHA-256
b851cc4b8ae2851f9743f34dcfca870c9bc447c125d11c7486220bfa2eed5b36.
235 input files, clean extraction. The original archive is retained.
See phase16_input_sha256.json and ../phase16_intentional_changes.json.

Master Plan v1.0 Phase 16 and PHASE10_ARCHITECTURE_SECURITY.md checkout
consistency contract. No dependency, permission, package ID, version, theme,
profile persistence, product, cart pricing, notification or backend changes.
Phase 17 owns read-only map access and optional location deserialization in
SavedOrder; existing history simply retains its text delivery data this phase.

## Checkout draft and asynchronous safety

The authenticated host's account-bound LocationSession is forwarded through
CartScreen to CheckoutScreen. Checkout listens for session invalidation, clears
name/phone/city/street/pin/attempt from the visible UI, discards late operations,
and requires a fresh route if account, repositories or cart identity changes.
The original order repository remains UID-bound. Host auth redirects remain.
An already submitted valid transaction cannot be retroactively cancelled;
its receipt is not displayed in a departed session. Notification gating remains
the existing authenticated-session mechanism.

On profile response, existing per-field dirty tracking is retained:
untouched text fields fill only if empty. A pin is inserted only if both
address fields remain unedited, no location action has been taken, the string
pair exactly matches a valid bound saved profile address, and the current
screen/attempt permits it. Malformed/mismatched legacy pins are ignored, and
manual address fallback remains available.

Opening the location picker marks the complete address group as touched
before the first asynchronous operation, including if the user cancels.
Late profile responses may still fill untouched contact fields but cannot
change either address field or pin under the picker or after cancellation.
Choosing address-only suppresses late pin insertion, but untouched text
fields can still be filled. Direct city/street input (including type/erase or
type/restore) invalidates the pin immediately; the other untouched field may
still autofill. Contact edits leave the pin alone. The _boundPin getter checks
the current normalized text against the actual reviewed pin address again at
submission time. A deliberately confirmed one-off picker result updates both
text fields and its bound pin together, never the profile repository.

The existing reusable picker handles explicit map consent, gesture controls,
optional foreground GPS, accuracy display, address assistance, manual fallback
and cancellation. requireReviewedAddress=true prevents confirmation without
both city/street reviewed for that exact pin. A configured approved non-demo
provider and valid session are required to open it. No map is instantiated,
GPS prompted or geocoder used from checkout load, saved preview or order
submission itself. In disabled/demo mode a previously saved valid pin may be
reused locally, without sending it to classroom maps, or removed. Incomplete,
classroom, null or stale picker results cannot change the draft.

## Immutable order snapshot and receipt matching

DeliveryDetails optionally carries a validated immutable DeliveryLocation.
Source/accuracy/coordinates are validated by the existing core constructors
and parser; required contact and delivery text and cart are validated before
generating the attempt ID. The core coordinates serialize as numbers without
rounding. Example synthetic order delivery:

    {
      "name": "Demo User",
      "phone": "03001234567",
      "city": "Demo City",
      "address": "Example street 1",
      "deliveryLocation": {
        "latitude": 31.0,
        "longitude": 73.0,
        "source": "device",
        "accuracyMeters": 25.0
      }
    }

The optional field is absent, never null, for text-only orders. Profile-only
binding is not stored in orders: the order's own immutable city/street text
provides the association. No timestamps from GPS, raw geocoder data, device
identifiers, privacy-sensitive notification payloads or additional location
history. All exported maps are fresh; the draft uses immutable line and pin
objects. Editing/removing the profile afterward cannot modify a placed order.

OrderDraft.matchesStored compares the full payload recursively, ignoring only
createdAt (server-owned). Maps require the same keys and recursively equal
values, list order matters, string types must match. Monetary amounts and counts
remain integers. Expected doubles (coordinates/accuracy) accept finite int or
double representation iff exactly numerically equal. No epsilon, boolean
coercion, malformed/extra/null fields, unexpected top-level keys or absent vs
present pin equality. A changed pin, source, accuracy, destination text, item,
total or status cannot recover the attempt as successful.

The original OrderService transaction is byte-identical. It already forwards
draft.toMap() plus server-created timestamp, checks existing receipt before any
cart deletion, verifies authoritative product/cart snapshot and performs order
write plus purchased cart deletes atomically. A matching existing receipt
recovers without touching newly added cart items; a mismatched receipt fails.
NotifyingOrderRepository and persistent duplicate notification protection remain
unchanged. No location-specific service write path or second order request.

The UI locks fields, map/retry-profile actions and the pin once the draft/ID
exist; pending profile futures are invalidated at that boundary. Ambiguous
retry reuses the same in-memory attempt ID and draft. A stale cart remains
blocked until returning to cart. It does not persist attempts across process
death/explicit route abandonment, consistent with the original checkout;
after leaving an uncertain attempt, refresh cart before any new purchase. There
is no offline order queue, automatic profile update or separate save-to-profile
button in this phase. Existing Profile screen is the explicit save mechanism.

## Reference rules and local test harness

Only the order create delivery allowlist and optional location rule are added.
Reuse existing validated numeric core helper, explicitly exclude profile binding.
Geographic numeric bounds and device-only positive finite accuracy remain
the approved Phase 10 policy. Raster client additionally rejects
non-renderable polar selections; rule acceptance of a geographic pole does not
imply renderer availability. Profile update/create/read rules, product/cart
rules, order top-level restrictions, owner scope, immutable order update/delete
denial and cart bounds remain intact. These rules check shape/ownership, not
actual delivery accuracy or server-authoritative item prices/payment.

The isolated rule suite retains prior profile/cart/catalogue tests; the former
Phase 15 order-field-denial test becomes text/manual/device snapshot acceptance.
New cases cover atomic cart removal/profile nonmutation/historical snapshot,
malformed pin batch rejection, owner-only immutable order and exact allowed
fields. Firebase config remains disconnected from live rules deployment.

Official API references reviewed:
https://firebase.google.com/docs/firestore/security/rules-fields
https://firebase.google.com/docs/firestore/manage-data/transactions

## Rollout and rollback

Review current live rules and back them up, run the isolated local suite,
then separately obtain approval for additive order-location rules before
enabling real writes. Neither the demo harness nor this ZIP deploys rules.
Old clients and text-only orders remain compatible. Do not delete stored
order snapshots for rollback; stop new location writes and preserve existing
owner-visible history. No live provider or Firebase activity was performed.
