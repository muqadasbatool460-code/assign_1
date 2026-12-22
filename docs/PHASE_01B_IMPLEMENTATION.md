# Phase 01B — Shopping cart

## Scope

Based on the verified Phase 01A ZIP. Existing authentication, product catalogue, product details, bundled images, Firebase configuration, dependency versions and Android package remain intact. Added shopping cart UI and service, cart model, and a read-only checkout route. No orders are created; Phase 01C implements delivery details and order placement.

## Behaviour

- App bar cart icon opens the authenticated user's persistent Firestore cart.
- Cart documents keep the Phase 01A format and use the document ID as the canonical product ID. `CartService` is scoped to the signed-in UID when created by the landing screen.
- Product names, images and prices are read from the authoritative `products` collection; the cart contains only the ID, quantity and update timestamp.
- Add increments the existing quantity atomically, after checking that the catalogue record exists and is valid. Quantity plus/minus is a transaction using the latest persisted quantity. Minus is disabled at one; Remove explicitly deletes the item. Remove does not require that a catalogue product still exists. All mutations are owner scoped and confirmed by Firestore; errors do not report success.
- The cart loads fresh server data on opening, refresh, and after attempted mutations. It reloads when returning from checkout. The UI blocks overlapping mutations, shows loading/error/empty states and handles disposal during asynchronous work. Cross-device changes appear on refresh or reopen, not through a live cart listener.
- Each line and subtotal use integer paisa. Unavailable or malformed records remain visible and removable; they are excluded from the subtotal and block checkout. Checkout is a read-only summary of the loaded cart; no final price is promised and there is no order write or cart clearing yet.
- Reference Firestore rules allow authenticated owner-only deletion in addition to the existing read/write conditions. They have not been deployed. No live database data or GitHub repository was modified.

## Files

New: `lib/models/cart_item.dart`, `lib/screens/cart_screen.dart`, `lib/screens/checkout_screen.dart`, `test/cart_item_test.dart`, `test/cart_screen_test.dart`, `tools/check_phase01b.py`, this document, `docs/phase01a_preserved_sha256.json`, and the archived Phase 01A test report. Changed: `lib/services/cart_service.dart`, `lib/screens/product_list_screen.dart`, `firestore.rules`, `README.md`, `docs/TEST_REPORT.md`. All other 60 files match the supplied Phase 01A ZIP byte-for-byte.

## Design decisions and limitations

- Keep quantity one as the minimum, with explicit Remove, rather than silently deleting with the minus button.
- Server-only reads and transactional writes intentionally require connectivity; there is no offline write queue or live cross-device streaming.
- No additional dependencies introduced. No cart badge, payment processing or bonus features added; they are not required for Phase 01B.
- The checkout route intentionally stops at a summary to maintain the approved phase boundary.
- Flutter, Dart, Android SDK, Gradle and the Firestore emulator are unavailable here. The implementation has not been compiled or tested on a device. Original Gradle wrapper omissions and SDK prerequisites remain documented in the README.
