# Phase 01C — Checkout and order placement

Source: `ShopEase_Assignment3_Phase01B.zip`, unchanged Firebase project, Android package, dependencies and original theme. Phase 01C implements the shopping prerequisite for Assignment 3. New files are `lib/models/order.dart`, `lib/services/order_service.dart`, `test/order_test.dart`, `test/checkout_screen_test.dart`, and the offline check script. Existing checkout, cart route, main landing route and reference rules evolve. No GitHub, Firebase deployment, payment gateway, profile autofill, notification or official Assignment 3 navigation work is performed in this phase.

## Behavior

- Checkout shows all quoted items, quantities and line totals, plus subtotal in PKR. Validates nonempty trimmed name, city, street address, and 11-digit phone starting 03; lengths bounded at 120/120/500 characters.
- An immutable draft captures product names, IDs, quantities and integer-paisa prices. Maximum 100 distinct lines, each up to 500 units. The attempt ID is generated once per submission flow using a Firestore document reference (local ID generation only).
- `OrderService` is bound to the authenticated UID. Transaction first reads existing order, then reads every selected cart item and corresponding catalogue record before writing. It verifies quote quantity, product identity, current price and name. Any mismatch aborts. Otherwise the transaction creates an order and deletes the purchased cart documents atomically. Newly added distinct cart items remain. No cart-wide non-atomic clear.
- If an existing attempt receipt is found, its delivery, items, status and totals must match the immutable draft. No further deletes are made. Retry after an uncertain failure uses the same ID and same draft; form inputs remain frozen. Back navigation is blocked while submission is in flight. No process-death persistence of attempt IDs is implemented. Stale quotes require returning to cart, which reloads from server.
- Successful commit returns a receipt through Navigator, closes the cart and returns to the catalogue, displaying the ID and total. Failed operations do not show a success message. The next notification phase can hook into this confirmed receipt.
- Order data: `users/{uid}/orders/{orderId}` with `delivery`, `items`, `totalPaisa`, `itemCount`, `status`, `createdAt`. The document ID is canonical. Orders store immutable snapshots; no price field is copied from user-writable cart data.

## Security / limitations

Reference Firestore rules allow owner-only reads and create, validate order envelope and delivery shape, and do not grant client order updates/deletion. Firestore rules cannot generally iterate arbitrary order lines; these rules do not verify every product price or aggregate. A trusted server would be required for payment/fulfilment enforcement. Existing rules and data are not deployed/changed. Runtime behavior, actual transactions and security rules require emulator/device verification. See README and test report.
