// Isolated emulator only. No credentials or live project access.
import { after, before, beforeEach, test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp, writeBatch } from 'firebase/firestore';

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
