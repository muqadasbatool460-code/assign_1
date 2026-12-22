# Phase 01A — Catalogue and details

## Scope

Starting archive: ShopEase_Assignment3_Phase00.zip. The supplied Assignment 3 manual assumes Assignment 2 already has a product grid and details (pages 7–8). Appendix B (page 20) authorizes Flutter. The original app only had a placeholder product screen; this prerequisite phase establishes that functionality in Flutter without changing frameworks or backend project.

### Implemented source

- `Product`: canonical Firestore document ID, name, description, PKR price, image reference. Integer paisa representation supports later cart totals without floating point rounding errors. Required name/price validated; invalid optional fields fall back safely.
- `FirestoreProductRepository`: authenticated catalogue server reads, deterministic sorting, document-ID detail lookup, malformed row handling and an explicit skipped-record notice. No remote data writes for catalogue loading.
- `ProductCatalogue`: reusable two-column grid (one column for extremely narrow viewports or large text), loading, empty, error/retry, refresh, details navigation, preserved state on returning from details. Ready for Home integration in Phase 03.
- `ProductDetailScreen`: reload by canonical ID, price, description, image, missing/error states, add-to-cart operation, guarded asynchronous UI and duplicate-tap suppression.
- `CartService`: minimal owner-scoped transactional add, with a quantity increment and server timestamp. It intentionally does not include a cart screen, quantity editing or checkout yet.
- Image widget supports bundled demo illustrations and network images, with loading/error placeholders. Demo art and descriptions are illustrative, not verified retail listings.
- Existing greeting remains linked to the user profile stream; logout is now in the top-right menu to align with Assignment 3. Existing splash/login/signup/reset code, Firebase identity, Android configuration, theme, dependency lockfile and validators are byte-identical to Phase 00.

## Data contract (proposed because Assignment 2 source/manual was not supplied)

| Path | Fields |
| --- | --- |
| products/{productId} | name: string; price: numeric PKR, nonnegative, up to two decimal places; description: optional string; imageUrl: optional string |
| users/{uid} | Existing Phase 00 name/email/createdAt |
| users/{uid}/cart/{productId} | productId: string matching document ID; quantity: positive integer; updatedAt: server timestamp |

Cart items reference the authoritative product rather than copying a price into a mutable cart document. Existing catalogues with different field names require mapping or migration after inspection. Reference rules require authenticated reads, existing products, user-scoped cart access, exact cart fields and a server timestamp. They are not deployed or linked to firebase.json. No actual Firebase data, security rules or GitHub repositories were changed.

## Manual alignment and deferred work

This phase is a prerequisite, not the official Assignment 3 Home navigation step. It creates catalogue content before introducing two tabs. Phase 01B will build the cart UI and quantity/removal/totals; Phase 01C will implement checkout and orders. Official navigation, Home migration, Profile, Settings and Notifications follow later, along with optional bonus features. The five GitHub commits and submission are explicitly deferred at user request.

## Validation

See TEST_REPORT.md for executed offline checks and unexecuted Flutter/device/Firebase tests. The inherited Gradle wrapper omission is documented in README. The installed environment lacks Flutter, Dart, Gradle, adb and an Android SDK; compilation and actual device rendering remain unverified. No new packages were added.
