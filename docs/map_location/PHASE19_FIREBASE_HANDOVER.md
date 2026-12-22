# Phase 19 — Firebase review, migration and rollback

**No deployment is part of this ZIP, local build helper, offline tests or
handover.** The normal firebase.json is unchanged and intentionally contains
no Firestore rules deploy section. The firebase.emulator.json is for isolated
localhost Rules verification only. Do not run any deployment command from
this project as part of testing. Do not change billing, users, databases or
provider settings without explicit owner authorization.

## Existing Firebase project

Project: shopease-20cd4. Android namespace and application ID:
com.example.assignment1. The original Firebase client configuration
android/app/google-services.json and lib/firebase_options.dart remain in
the private source bundle. These are client configuration, not service
account credentials; maintain Firebase rules and appropriate key restrictions.
Never put an Admin service account JSON, unrestricted private server key,
password, signing key or credential into the app/source bundle.

With the project owner's authorization, confirm the Android registration,
Email/Password sign-in, database initialization and existing rule permissions
in Firebase Console. Use two dedicated test accounts (do not use real
customers). Do not enable open/test-mode security. If there is no catalogue,
review the dry-run data/products_seed.json with the owner; the seed helper
does not write unless separately given its explicit administrator apply flag.
Do not run apply just to verify this release.

## Data contract (no migration of existing documents required)

| Path | Existing fields retained | Optional addition |
|---|---|---|
| users/{uid} | name, email, createdAt, phone, city, address | deliveryLocation with confirmed pin and addressBinding |
| users/{uid}/cart/{productId} | productId, quantity, updatedAt | None |
| users/{uid}/orders/{orderId} | delivery (name, phone, city, address), items, totalPaisa, itemCount, status, createdAt | delivery.deliveryLocation confirmed immutable snapshot |
| products/{productId} | name, description, price, imageUrl | None |

Illustrative profile pin only (synthetic values; not a command):

```json
{
  "latitude": 30.25,
  "longitude": 70.25,
  "source": "manualPin",
  "addressBinding": {"city": "Demo City", "address": "Example street 1"}
}
```

Device pins can include accuracyMeters; manual pins must omit it. Coordinates
are numeric, finite and geographically bounded; client also requires raster
renderability. For a new order, remove the profile-only addressBinding:
its order delivery text is the binding. Text-only records omit
deliveryLocation. Never insert null, history, raw provider metadata or a
GPS accuracy for manually selected pins. Legacy missing/malformed optional
pins are suppressed without changing historical delivery text. Existing
profile metadata and legacy records remain readable under the reviewed
owner access model. Older clients may change text leaving a stale profile
binding; newer clients ignore that pin until reconfirmed/removed.

## Isolated rule verification

Install compatible Node.js/npm, Java (the emulator may require a newer
compatible JDK than the Android target) and Firebase CLI using official
emulator setup. No project service-account credentials are needed. Run in
a separate clean source extraction with port 8080 free:

```powershell
npm install --prefix tools/rules_tests
firebase emulators:exec --only firestore --project demo-shopease-a3 --config firebase.emulator.json "node --test tools/rules_tests/rules.test.mjs"
```

The harness hardcodes a demo project, requires
FIRESTORE_EMULATOR_HOST=127.0.0.1:8080 (or localhost:8080), and clears only the
demo emulator dataset. It will not test a live Firebase project; do not
replace the project ID with the real one. Treat all 19 cases as runnable
tests, not passed until actually executed. They cover owner/non-owner,
anonymous, unchanged metadata, profile optional binding, numeric/range/type
validation, order immutability, legacy read compatibility and invalid
batches. The Flutter app itself uses its original project options and does
NOT automatically connect to this emulator; do not run the app against
live data assuming this command isolates its traffic.

## Proposed rules adoption — separate approval required

1. Retain a secure backup of the original application and current published
   Firestore rule text, project ID, database selection and prior release
   identifier/time; take an authorized database backup/export if available
   and appropriate. Do not export real customer coordinates into a shared
   assignment ZIP. Record any relevant indexes/other clients and policies.
2. Compare the currently deployed rules with the reference firestore.rules
   in this archive. Check all unrelated collections, staff/admin workflows,
   existing document shape, client rules and intended owner-only access;
   overlapping Firestore allow matches are OR-combined, so a broad rule
   cannot be repaired by simply adding a narrower match.
3. Merge only the intended changes in a controlled copy for an isolated
   emulator or a separately authorized nonproduction project. Run the 19
   included regression cases and add any existing application's policy
   cases. Test old client text-only signup/profile/cart/checkout/history
   as well as v3.1 pin reads/writes/removal, malformed inputs, immutable
   orders and cross-account requests. Verify actual results.
4. Owner reviews the full diff, backups, rollback plan, tests and provider
   privacy arrangements. Only with separate authorization should the owner
   publish the reviewed rules to the intended database in Firebase Console.
   Wait for propagation, verify test accounts, monitor permission errors
   and check no existing path was inadvertently blocked or opened.
5. No change by Phase 19 itself. If the previous rules reject new optional
   fields, continue text-only checkout until the reviewed rollout; do not
   bypass authentication or remove validation.

## Rollback

If other clients fail, a cross-account access defect appears, or a rule rollout
causes an unexpected security/availability issue, pause new pin writes and
escalate to the owner. Restore the prior reviewed rules from the saved
text/revision only after ensuring that it does not re-open an unsafe path;
test compatibility locally first if feasible. A pre-map rule set may reject
a subsequent write to a record containing a new optional pin. Do not
blindly delete these pins or user documents. Preserve immutable order
snapshots; retain data for the owner's approved remediation. Roll back app
source to the prior complete ZIP if needed: a local older APK has lower
version code, and Android may reject a downgrade or a signing mismatch.
Use an owner-approved test install/rebuild and backup local state; do not
force device downgrades or uninstall without checking synchronized writes.
Never delete live orders just to retry. Audit both rules and client after
restoration and record what was restored, time, permissions, tests.

## Security limits

Rules enforce ownership, field shape, bounded numeric data and immutable
client orders. They do not independently attest each item's catalogue price,
validate payment, guarantee atomic cart semantics for malicious clients or
confirm a real address. Existing legitimate checkout transaction checks
pricing/quantity and creates order and clears purchased cart rows atomically.
A real commerce rollout needs server-authoritative pricing/payment/order
fulfilment, appropriate privacy terms, actual monitored provider and
rules verification. App-level cancellation, cache and backup protection do
not constitute server revocation, secure erasure or third-party privacy
guarantees.

Official references:
- https://firebase.google.com/docs/emulator-suite/install_and_configure
- https://firebase.google.com/docs/rules/unit-tests
- https://firebase.google.com/docs/rules/manage-deploy
- https://firebase.google.com/docs/firestore/manage-data/enable-offline
