import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test, after, beforeEach } from 'node:test';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  arrayRemove, arrayUnion, collection, deleteDoc, deleteField, doc, getDoc, getDocs,
  orderBy, query, startAfter, Timestamp,
  serverTimestamp, setDoc, setLogLevel, updateDoc, writeBatch,
} from 'firebase/firestore';

setLogLevel('silent');
const env = await initializeTestEnvironment({
  projectId: 'demo-kuchnia',
  firestore: {
    host: '127.0.0.1', port: 8787,
    rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8'),
  },
});
after(() => env.cleanup());
beforeEach(() => env.clearFirestore());

const a = env.authenticatedContext('ala').firestore();
const b = env.authenticatedContext('basia').firestore();
const c = env.authenticatedContext('celina').firestore();
const code = 'abcdefgXYZ0123456789';
const house = 'households/dom';
const milk = house + '/shopping_items/milk';
const rice = house + '/pantry_items/rice';
const invitation = 'invitations/' + code;

function product(overrides = {}) {
  return {
    productName: 'Ryż', category: 'Produkty suche', quantity: 1, unit: 'kg',
    storageLocation: 'Szafka', expirationDate: null,
    createdBy: 'ala', createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    source: 'manual', status: 'active', ...overrides,
  };
}

function shoppingItem(overrides = {}) {
  return {
    name: 'Mleko', category: 'Nabiał', bought: false,
    createdBy: 'ala', createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
    ...overrides,
  };
}

function create(db, uid, id) {
  const batch = writeBatch(db);
  batch.set(doc(db, 'households/' + id), {
    ownerId:uid, name:'Dom', memberIds:[uid], memberNames:{[uid]:uid}, createdAt:serverTimestamp(),
  });
  batch.set(doc(db, 'users/' + uid), {householdId:id, displayName:uid, shoppingReadAt:serverTimestamp()});
  return batch.commit();
}

function invite() {
  const batch = writeBatch(a);
  batch.set(doc(a, invitation), {householdId:'dom', createdAt:serverTimestamp()});
  batch.update(doc(a, house), {inviteCode:code, inviteAt:serverTimestamp()});
  return batch.commit();
}

function join(db, uid, personalHome = null) {
  const batch = writeBatch(db);
  batch.update(doc(db, house), {
    memberIds:arrayUnion(uid), ['memberNames.' + uid]:uid, inviteCode:null, inviteAt:null,
  });
  batch.set(doc(db, 'users/' + uid), {householdId:'dom', joinedWith:code, displayName:uid,
    shoppingReadAt:serverTimestamp(), personalHome}, {merge:true});
  if (personalHome) batch.update(doc(db, 'households/' + personalHome), {paused:true, inviteAt:null, inviteCode:null});
  batch.delete(doc(db, invitation));
  return batch.commit();
}

function leave(db, target) {
  const batch = writeBatch(db);
  batch.update(doc(db, house), {memberIds:arrayRemove(target), ['memberNames.'+target]:deleteField()});
  batch.update(doc(db, 'users/' + target), {householdId:null});
  return batch.commit();
}

test('membership and one-use invitation', async () => {
  await assertSucceeds(create(a, 'ala', 'dom'));
  await assertSucceeds(setDoc(doc(a, rice), product()));
  await assertSucceeds(invite());
  await assertFails(getDocs(collection(b, 'invitations')));
  await assertSucceeds(getDoc(doc(b, invitation)));
  await assertFails(getDoc(doc(b, rice)));
  await assertSucceeds(join(b, 'basia'));
  await assertFails(join(c, 'celina'));
  await assertSucceeds(getDoc(doc(b, rice)));
  await assertSucceeds(updateDoc(doc(b, rice), {quantity:2, updatedAt:serverTimestamp()}));
  await assertSucceeds(updateDoc(doc(b, 'users/basia'), {
    'preferences.days.Nabiał':[3,1], 'preferences.muted':arrayUnion('Owoce'),
  }));
  await assertSucceeds(updateDoc(doc(b,house), {'memberNames.basia':'Basia'}));
  await assertFails(getDoc(doc(a, 'users/basia')));
  await assertFails(updateDoc(doc(b, house), {name:'Nowa nazwa'}));
  await assertSucceeds(updateDoc(doc(a, house), {ownerId:'basia', inviteCode:null, inviteAt:null}));
  await assertSucceeds(leave(b, 'ala'));
  await assertFails(getDoc(doc(a, rice)));
});

test('solo pantry can be restored after leaving', async () => {
  await create(a,'ala','dom');
  await create(b,'basia','original');
  await invite();
  await assertSucceeds(join(b,'basia','original'));
  await assertSucceeds(leave(b,'basia'));
  const restore = writeBatch(b);
  restore.update(doc(b,'users/basia'), {personalHome:null, householdId:'original', shoppingReadAt:serverTimestamp()});
  restore.update(doc(b,'households/original'), {paused:false});
  await assertSucceeds(restore.commit());
});

test('purchases and re-adding by another member', async () => {
  await create(a,'ala','dom');
  await invite();
  await join(b,'basia');
  await assertSucceeds(setDoc(doc(a,milk), shoppingItem({
    lastAddedBy:'ala', lastAddedAt:serverTimestamp(),
  })));
  await assertSucceeds(updateDoc(doc(b,milk), {
    bought:true, lastAddedBy:deleteField(), lastAddedAt:deleteField(), updatedAt:serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(b,milk), {
    bought:false, lastAddedBy:'basia', lastAddedAt:serverTimestamp(), updatedAt:serverTimestamp(),
  }));
  const items = await getDocs(query(collection(a, house+'/shopping_items'),
    orderBy('lastAddedAt'), startAfter(Timestamp.fromMillis(0))));
  assert.equal(items.size, 1);
  assert.equal(items.docs[0].data().createdBy, 'ala');
  assert.equal(items.docs[0].data().lastAddedBy, 'basia');
});

test('expired invitation and old household without memberNames', async () => {
  await env.withSecurityRulesDisabled(async context => {
    const db = context.firestore();
    await setDoc(doc(db, house), {memberIds:['ala'], ownerId:'ala', name:'Dom', inviteCode:code});
    await setDoc(doc(db, 'users/ala'), {householdId:'dom'});
    await setDoc(doc(db, invitation), {householdId:'dom',createdAt:new Date(0)});
  });
  await assertFails(getDoc(doc(b, invitation)));
  await assertFails(join(b, 'basia'));
  await assertSucceeds(updateDoc(doc(a,house), {'memberNames.ala':'Ala'}));
});

test('owner revokes invitation and the same user can join a different home after leaving', async () => {
  await create(a,'ala','dom');
  await invite();
  const cancel = writeBatch(a);
  cancel.update(doc(a,house), {inviteCode:null,inviteAt:null});
  cancel.delete(doc(a,invitation));
  await assertSucceeds(cancel.commit());
  await assertFails(join(b,'basia'));
  await invite();
  await assertSucceeds(join(b,'basia'));
  await assertSucceeds(leave(b,'basia'));
  await assertSucceeds(create(b,'basia','nowy'));
});

test('existing home, old shopping item and new preferences work without migration', async () => {
  const batch = writeBatch(a);
  batch.set(doc(a, house), {name:'Dom', memberIds:['ala'], ownerId:'ala', createdAt:serverTimestamp()});
  batch.set(doc(a, 'users/ala'), {email:'ala@example.org', displayName:'', householdId:'dom'});
  await assertSucceeds(batch.commit());
  await assertSucceeds(setDoc(doc(a, milk), shoppingItem({quantity:'2 szt.'})));
  await assertSucceeds(updateDoc(doc(a, milk), {
    bought:true, updatedAt:serverTimestamp(), lastAddedBy:deleteField(), lastAddedAt:deleteField(),
  }));
  await assertSucceeds(updateDoc(doc(a,'users/ala'), {
    'preferences.days.Mięso i ryby':[7,3,1], 'preferences.reminders':true,
    'preferences.minutes':540, 'preferences.theme':'dark', 'preferences.shopping':true,
    shoppingReadAt:serverTimestamp(),
  }));
  await assertSucceeds(invite());
  await assertSucceeds(join(b,'basia'));
  await assertSucceeds(updateDoc(doc(b,milk), {
    bought:false, lastAddedBy:'basia', lastAddedAt:serverTimestamp(), updatedAt:serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(a,milk), {
    quantity:deleteField(), name:'Mleko 2%', category:'Nabiał', updatedAt:serverTimestamp(),
  }));
  await assertSucceeds(deleteDoc(doc(a,milk)));
});

test('pantry accepts valid packaging, nullable dates and Open Food Facts images', async () => {
  await create(a,'ala','dom');
  const item = doc(a, rice);
  await assertSucceeds(setDoc(item, product({
    quantity:1000, unit:'g', packageSize:250, packageCount:4,
    imageSource:'open_food_facts',
    imageUrl:'https://images.openfoodfacts.org/images/products/123/456/789/0000/front.jpg',
    imageSourceUrl:'https://world.openfoodfacts.org/product/1234567890000',
  })));
  await assertSucceeds(updateDoc(item, {
    quantity:500, packageCount:2, expirationDate:new Date(2030,0,1), updatedAt:serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(item, {expirationDate:null, updatedAt:serverTimestamp()}));
  await assertFails(updateDoc(item, {quantity:123, updatedAt:serverTimestamp()}));
  await assertFails(updateDoc(item, {
    packageSize:deleteField(), packageCount:deleteField(), updatedAt:serverTimestamp(),
  }));
  await assertFails(updateDoc(item, {status:'archived', updatedAt:serverTimestamp()}));
  await assertSucceeds(deleteDoc(item));
});

test('pantry keeps the previous field and value constraints', async () => {
  await create(a,'ala','dom');
  for (const invalid of [
    {productName:''}, {productName:'a'.repeat(121)}, {category:'Nieznana'},
    {unit:'km'}, {quantity:0}, {quantity:1000001}, {storageLocation:'Biurko'},
    {expirationDate:'2028-01-01'}, {packageCount:3}, {packageCount:0.5, packageSize:2},
    {imageSource:'open_food_facts'}, {source:'other'}, {status:'inactive'},
    {createdAt:new Date(0)}, {updatedAt:new Date(0)}, {unknown:true},
    {imageSource:'open_food_facts', imageUrl:'https://example.org/photo.jpg',
     imageSourceUrl:'https://world.openfoodfacts.org/product/12345678'},
  ]) {
    await assertFails(setDoc(doc(a,rice),product(invalid)));
  }
});

test('shopping validates fields and preserves original authorship', async () => {
  await create(a,'ala','dom');
  const item = doc(a,milk);
  for (const invalid of [
    {name:''}, {category:'Nieznana'}, {quantity:'a'.repeat(31)}, {quantity:3}, {bought:1},
    {createdAt:new Date(0)}, {updatedAt:new Date(0)}, {unknown:true},
    {lastAddedBy:'ala'}, {lastAddedAt:serverTimestamp()},
  ]) {
    await assertFails(setDoc(item,shoppingItem(invalid)));
  }
  await assertSucceeds(setDoc(item,shoppingItem()));
  await assertFails(updateDoc(item,{createdBy:'basia', updatedAt:serverTimestamp()}));
  await assertFails(updateDoc(item,{createdAt:new Date(0), updatedAt:serverTimestamp()}));
  await assertFails(updateDoc(item,{name:'Mleko 3%'}));
  await assertSucceeds(updateDoc(item,{bought:true, updatedAt:serverTimestamp()}));
  await assertSucceeds(updateDoc(item,{bought:false, updatedAt:serverTimestamp()}));
  assert.equal((await getDoc(item)).data().lastAddedAt, undefined);
});
