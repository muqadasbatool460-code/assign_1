// Isolated emulator only. No credentials or live project access.
import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, collection, getDoc, getDocs, setDoc, updateDoc, deleteDoc, deleteField, serverTimestamp, writeBatch } from 'firebase/firestore';

const projectId = 'demo-shopease-a3';
const emulator = process.env.FIRESTORE_EMULATOR_HOST;
if (!['127.0.0.1:8080', 'localhost:8080'].includes(emulator)) {
  throw new Error('Run only through the documented local emulator command.');
}
let env;
const user = (uid = 'alice') => env.authenticatedContext(uid, {email: `${uid}@example.test`}).firestore();
const anonymous = () => env.unauthenticatedContext().firestore();
const profile = () => ({name: 'Alice', email: 'alice@example.test', createdAt: serverTimestamp()});
const cart = (quantity = 1) => ({productId: 'demo', quantity, updatedAt: serverTimestamp()});
const orderId = 'abcdefghijklmnopqrst';
const order = () => ({delivery: {name: 'Alice', phone: '03001234567', city: 'Faisalabad', address: 'Demo street'}, items: [{productId: 'demo', name: 'Demo', quantity: 1, unitPricePaisa: 10000, lineTotalPaisa: 10000}], totalPaisa: 10000, itemCount: 1, status: 'placed', createdAt: serverTimestamp()});
before(async () => {
  env = await initializeTestEnvironment({projectId, firestore: {host: '127.0.0.1', port: 8080, rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8')}});
});
after(async () => { if (env) await env.cleanup(); });
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), 'products/demo'), {name: 'Demo', price: 100});
  });
});
test('catalogue authentication and administrative-only writes', async () => {
  await assertFails(getDoc(doc(anonymous(), 'products/demo')));
  await assertSucceeds(getDoc(doc(user(), 'products/demo')));
  await assertFails(setDoc(doc(user(), 'products/other'), {name: 'No'}));
});
test('profile create, merge and immutable registration metadata', async () => {
  const ref = doc(user(), 'users/alice');
  await assertFails(setDoc(ref, {...profile(), email: 'other@example.test'}));
  await assertSucceeds(setDoc(ref, profile()));
  const before = (await getDoc(ref)).data();
  await assertSucceeds(setDoc(ref, {name: 'Alice Updated', phone: '03001234567', city: 'Faisalabad', address: 'Demo'}, {merge: true}));
  const after = (await getDoc(ref)).data();
  assert.equal(after.email, before.email);
  assert.ok(after.createdAt.isEqual(before.createdAt));
  await assertFails(updateDoc(ref, {email: 'other@example.test'}));
  await assertFails(updateDoc(ref, {phone: '123'}));
  await assertFails(getDoc(doc(user('bob'), 'users/alice')));
  await assertFails(getDoc(doc(anonymous(), 'users/alice')));
});
test('cart bounds, product identity and owner isolation', async () => {
  const ref = doc(user(), 'users/alice/cart/demo');
  await assertSucceeds(setDoc(ref, cart()));
  await assertSucceeds(setDoc(ref, cart(500)));
  await assertFails(setDoc(ref, cart(0)));
  await assertFails(setDoc(ref, cart(501)));
  await assertFails(setDoc(ref, {...cart(), productId: 'wrong'}));
  await assertFails(setDoc(doc(user(), 'users/alice/cart/missing'), {...cart(), productId: 'missing'}));
  await assertFails(getDoc(doc(user('bob'), 'users/alice/cart/demo')));
  await assertFails(deleteDoc(doc(user('bob'), 'users/alice/cart/demo')));
  await env.withSecurityRulesDisabled(async context => deleteDoc(doc(context.firestore(), 'products/demo')));
  await assertSucceeds(deleteDoc(ref));
});
test('confirmed order owner read, immutable order and atomic cart clearing', async () => {
  const db = user();
  const cartRef = doc(db, 'users/alice/cart/demo');
  const orderRef = doc(db, `users/alice/orders/${orderId}`);
  await assertSucceeds(setDoc(cartRef, cart()));
  const failed = writeBatch(db);
  failed.set(orderRef, {...order(), status: 'invalid'});
  failed.delete(cartRef);
  await assertFails(failed.commit());
  assert.ok((await getDoc(cartRef)).exists());
  assert.ok(!(await getDoc(orderRef)).exists());
  const batch = writeBatch(db);
  batch.set(orderRef, order());
  batch.delete(cartRef);
  await assertSucceeds(batch.commit());
  assert.ok(!(await getDoc(cartRef)).exists());
  assert.equal((await getDoc(orderRef)).data().totalPaisa, 10000);
  await assertFails(getDoc(doc(user('bob'), `users/alice/orders/${orderId}`)));
  await assertFails(getDoc(doc(anonymous(), `users/alice/orders/${orderId}`)));
  await assertFails(updateDoc(orderRef, {totalPaisa: 1}));
  await assertFails(deleteDoc(orderRef));
});


// Phase 15: owner profile pin lifecycle, compatibility and negative cases.
const street = {city: 'Demo City', address: 'Example street 1'};
const boundPin = (overrides = {}) => ({
  latitude: 30.25, longitude: 70.25, source: 'manualPin',
  addressBinding: {...street}, ...overrides,
});
const profileWithPin = (pin = boundPin()) => ({
  ...profile(), ...street, phone: '03001234567', deliveryLocation: pin,
});
test('profile with device pin creates, reloads, replaces whole map and deletes pin', async () => {
  const ref = doc(user(), 'users/alice');
  await assertSucceeds(setDoc(ref, profileWithPin(boundPin({source: 'device', accuracyMeters: 15}))));
  const original = (await getDoc(ref)).data();
  assert.equal(original.deliveryLocation.accuracyMeters, 15);
  await assertSucceeds(updateDoc(ref, {deliveryLocation: boundPin()}));
  const replaced = (await getDoc(ref)).data();
  assert.deepEqual(replaced.deliveryLocation, boundPin());
  assert.equal(replaced.email, original.email);
  assert.ok(replaced.createdAt.isEqual(original.createdAt));
  await assertSucceeds(updateDoc(ref, {deliveryLocation: deleteField()}));
  const removed = (await getDoc(ref)).data();
  assert.equal('deliveryLocation' in removed, false);
  assert.equal(removed.address, street.address);
});
test('legacy address edit preserves unchanged pin; reconfirm updates binding or deletes', async () => {
  const ref = doc(user(), 'users/alice');
  await assertSucceeds(setDoc(ref, profileWithPin()));
  await assertSucceeds(setDoc(ref, {address: 'Legacy street'}, {merge: true}));
  const stale = (await getDoc(ref)).data();
  assert.notEqual(stale.address, stale.deliveryLocation.addressBinding.address);
  await assertFails(updateDoc(ref, {deliveryLocation: boundPin({latitude: 31})}));
  await assertSucceeds(updateDoc(ref, {deliveryLocation: boundPin({latitude: 31,
    addressBinding: {...street, address: 'Legacy street'}})}));
  assert.equal((await getDoc(ref)).data().deliveryLocation.latitude, 31);
  await assertSucceeds(updateDoc(ref, {deliveryLocation: deleteField(), city: 'Different city'}));
});
test('new or changed malformed pins, wrong types, invalid range and extra fields denied', async () => {
  const ref = doc(user(), 'users/alice');
  const invalid = [
    null, false, [], {}, '30,70',
    boundPin({latitude: '30'}), boundPin({latitude: true}), boundPin({latitude: 90.01}),
    boundPin({longitude: -180.01}), boundPin({latitude: NaN}), boundPin({longitude: Infinity}),
    boundPin({source: 'gps'}), boundPin({source: null}), boundPin({accuracyMeters: 25}),
    boundPin({source: 'device', accuracyMeters: 0}), boundPin({source: 'device', accuracyMeters: -1}),
    boundPin({source: 'device', accuracyMeters: Infinity}), boundPin({source: 'device', accuracyMeters: NaN}),
    boundPin({source: 'device', accuracyMeters: '25'}), boundPin({source: 'device', accuracyMeters: 20100001}),
    boundPin({uid: 'bob'}), boundPin({rawGeocoder: {label: 'No'}}),
    {latitude: 30, longitude: 70, source: 'manualPin'},
    boundPin({addressBinding: null}), boundPin({addressBinding: {city: street.city}}),
    boundPin({addressBinding: {...street, extra: true}}),
    boundPin({addressBinding: {...street, address: 'Different street'}}),
  ];
  for (const pin of invalid) await assertFails(setDoc(ref, profileWithPin(pin)));
  await assertSucceeds(setDoc(ref, profileWithPin()));
  for (const pin of invalid) await assertFails(updateDoc(ref, {deliveryLocation: pin}));
  assert.deepEqual((await getDoc(ref)).data().deliveryLocation, boundPin());
});
test('binding insists on nonblank bounded exact trimmed city and street', async () => {
  const ref = doc(user(), 'users/alice');
  for (const [city, address] of [['', 'Street'], [' ', 'Street'], [' City ', 'Street'],
    ['City', ''], ['City', '  '], ['City', 'Street '], ['X'.repeat(121), 'Street'],
    ['City', 'X'.repeat(501)]]) {
    await assertFails(setDoc(ref, {...profile(), city, address,
      deliveryLocation: boundPin({addressBinding: {city, address}})}));
  }
  await assertSucceeds(setDoc(ref, profileWithPin(boundPin({latitude: 0, longitude: 0}))));
});
test('cross-account and unauthenticated reads or writes denied; metadata immutable', async () => {
  const ref = doc(user(), 'users/alice');
  await assertSucceeds(setDoc(ref, profileWithPin()));
  for (const db of [user('bob'), anonymous()]) {
    const target = doc(db, 'users/alice');
    await assertFails(getDoc(target));
    await assertFails(updateDoc(target, {deliveryLocation: boundPin({latitude: 31})}));
    await assertFails(updateDoc(target, {deliveryLocation: deleteField()}));
  }
  await assertFails(updateDoc(ref, {email: 'changed@example.test', deliveryLocation: boundPin()}));
  await assertFails(updateDoc(ref, {createdAt: serverTimestamp(), deliveryLocation: boundPin({latitude: 31})}));
});
test('unchanged malformed legacy location cannot block ordinary owner edits or deletion', async () => {
  const ref = doc(user(), 'users/alice');
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), 'users/alice'), {...profile(), ...street,
      deliveryLocation: {latitude: 'invalid'}});
  });
  await assertSucceeds(updateDoc(ref, {name: 'Edited', city: 'Other City'}));
  await assertFails(updateDoc(ref, {deliveryLocation: {latitude: 'another invalid'}}));
  await assertSucceeds(updateDoc(ref, {deliveryLocation: deleteField()}));
});
// Phase 16: old orders still valid, now optional strict core delivery pin.
const orderPin = (overrides = {}) => ({latitude: 30.25, longitude: 70.25,
  source: 'manualPin', ...overrides});
const orderWithPin = (pin = orderPin()) => {
  const payload = order();
  payload.delivery.deliveryLocation = pin;
  return payload;
};
test('text-only order remains supported and manual/device snapshots are accepted', async () => {
  const db = user();
  const refs = ['abcdefghijklmnopqrst', 'abcdefghijklmnopqrsu', 'abcdefghijklmnopqrsv']
    .map(id => doc(db, `users/alice/orders/${id}`));
  await assertSucceeds(setDoc(refs[0], order()));
  await assertSucceeds(setDoc(refs[1], orderWithPin()));
  await assertSucceeds(setDoc(refs[2], orderWithPin(orderPin({source: 'device', accuracyMeters: 25}))));
  assert.equal('deliveryLocation' in (await getDoc(refs[0])).data().delivery, false);
  assert.deepEqual((await getDoc(refs[1])).data().delivery.deliveryLocation, orderPin());
  assert.equal((await getDoc(refs[2])).data().delivery.deliveryLocation.accuracyMeters, 25);
});
test('order snapshot and cart clearing commit together without modifying saved profile', async () => {
  const db = user();
  const profileRef = doc(db, 'users/alice');
  const cartRef = doc(db, 'users/alice/cart/demo');
  const orderRef = doc(db, `users/alice/orders/${orderId}`);
  await assertSucceeds(setDoc(profileRef, profileWithPin()));
  const original = (await getDoc(profileRef)).data();
  await assertSucceeds(setDoc(cartRef, cart()));
  const payload = orderWithPin(orderPin({latitude: 31, longitude: 73}));
  const batch = writeBatch(db);
  batch.set(orderRef, payload);
  batch.delete(cartRef);
  await assertSucceeds(batch.commit());
  assert.equal((await getDoc(cartRef)).exists(), false);
  assert.deepEqual((await getDoc(profileRef)).data(), original);
  assert.deepEqual((await getDoc(orderRef)).data().delivery, payload.delivery);
  await assertSucceeds(updateDoc(profileRef, {address: 'Later street', deliveryLocation: deleteField()}));
  assert.deepEqual((await getDoc(orderRef)).data().delivery, payload.delivery);
});
test('invalid order pin rejects the entire batch and keeps the cart intact', async () => {
  const db = user();
  const cartRef = doc(db, 'users/alice/cart/demo');
  const orderRef = doc(db, `users/alice/orders/${orderId}`);
  await assertSucceeds(setDoc(cartRef, cart()));
  const invalid = [
    null, false, [], {}, '30,70', orderPin({latitude: '30'}),
    orderPin({latitude: true}), orderPin({latitude: 90.01}), orderPin({longitude: -180.01}),
    orderPin({latitude: NaN}), orderPin({longitude: Infinity}),
    orderPin({source: 'gps'}), orderPin({source: null}), orderPin({accuracyMeters: 25}),
    orderPin({source: 'device', accuracyMeters: 0}), orderPin({source: 'device', accuracyMeters: -1}),
    orderPin({source: 'device', accuracyMeters: Infinity}), orderPin({source: 'device', accuracyMeters: NaN}),
    orderPin({source: 'device', accuracyMeters: '25'}), orderPin({source: 'device', accuracyMeters: 20100001}),
    boundPin(), orderPin({rawGeocoder: {label: 'No'}}), orderPin({uid: 'bob'}),
    {latitude: 30, longitude: 70},
  ];
  for (const pin of invalid) {
    const batch = writeBatch(db);
    batch.set(orderRef, orderWithPin(pin));
    batch.delete(cartRef);
    await assertFails(batch.commit());
    assert.equal((await getDoc(cartRef)).exists(), true);
    assert.equal((await getDoc(orderRef)).exists(), false);
  }
});
test('order snapshot is immutable, owner-only, and same ID cannot be overwritten', async () => {
  const ref = doc(user(), `users/alice/orders/${orderId}`);
  await assertSucceeds(setDoc(ref, orderWithPin()));
  for (const db of [user('bob'), anonymous()]) {
    const target = doc(db, `users/alice/orders/${orderId}`);
    await assertFails(getDoc(target));
    await assertFails(setDoc(target, orderWithPin(orderPin({latitude: 31}))));
    await assertFails(updateDoc(target, {'delivery.deliveryLocation.latitude': 31}));
    await assertFails(setDoc(doc(db, 'users/alice/orders/abcdefghijklmnopqrsu'), orderWithPin()));
  }
  await assertFails(updateDoc(ref, {'delivery.deliveryLocation.latitude': 31}));
  await assertFails(updateDoc(ref, {'delivery.deliveryLocation': deleteField()}));
  await assertFails(updateDoc(ref, {'delivery.address': 'Other street'}));
  await assertFails(setDoc(ref, orderWithPin(orderPin({latitude: 31}))));
  await assertFails(deleteDoc(ref));
  assert.deepEqual((await getDoc(ref)).data().delivery.deliveryLocation, orderPin());
});
test('device pin may omit accuracy; profile binding and unknown keys cannot enter order', async () => {
  const ref = doc(user(), `users/alice/orders/${orderId}`);
  await assertFails(setDoc(ref, orderWithPin(boundPin({source: 'device'}))));
  await assertFails(setDoc(ref, orderWithPin(orderPin({source: 'device', timestamp: 123}))));
  await assertSucceeds(setDoc(ref, orderWithPin(orderPin({source: 'device', latitude: 0, longitude: 0}))));
});

// Phase 18: query isolation, exact optional shape, and nonblank delivery text.
test('owner can list own historical orders; other accounts cannot query the collection', async () => {
  const db = user();
  await assertSucceeds(setDoc(doc(db, `users/alice/orders/${orderId}`), orderWithPin()));
  const own = await assertSucceeds(getDocs(collection(db, 'users/alice/orders')));
  assert.equal(own.size, 1);
  for (const other of [user('bob'), anonymous()]) {
    await assertFails(getDocs(collection(other, 'users/alice/orders')));
    await assertFails(getDocs(collection(other, 'users/alice/cart')));
  }
  await assertFails(getDocs(collection(db, 'users')));
});
test('new order delivery name city and street must contain nonblank text', async () => {
  const ref = doc(user(), `users/alice/orders/${orderId}`);
  for (const key of ['name', 'city', 'address']) {
    for (const invalid of ['', '   ', null, 123]) {
      const payload = orderWithPin();
      payload.delivery[key] = invalid;
      await assertFails(setDoc(ref, payload));
    }
  }
  assert.equal((await getDoc(ref)).exists(), false);
  await assertSucceeds(setDoc(ref, order()));
});
test('owner can read old malformed optional pin but cannot rewrite history', async () => {
  const ref = doc(user(), `users/alice/orders/${orderId}`);
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(doc(context.firestore(), `users/alice/orders/${orderId}`),
      orderWithPin({latitude: 'legacy-bad', longitude: 72, source: 'manualPin'}));
  });
  const saved = await assertSucceeds(getDoc(ref));
  assert.equal(saved.data().delivery.deliveryLocation.latitude, 'legacy-bad');
  await assertFails(updateDoc(ref, {'delivery.deliveryLocation': orderPin()}));
  await assertFails(getDoc(doc(user('bob'), `users/alice/orders/${orderId}`)));
});
test('nonfinite accuracy and invalid coordinate types fail while geographic boundaries remain valid', async () => {
  const db = user();
  const ref = doc(db, `users/alice/orders/${orderId}`);
  for (const pin of [
    orderPin({latitude: -90.1}), orderPin({longitude: 180.1}),
    orderPin({latitude: -Infinity}), orderPin({source: 'device', accuracyMeters: -Infinity}),
    orderPin({latitude: {value: 31}}), orderPin({longitude: [72]}),
  ]) await assertFails(setDoc(ref, orderWithPin(pin)));
  await assertSucceeds(setDoc(ref, orderWithPin(orderPin({latitude: 85.05112878,
    longitude: -180}))));
});
