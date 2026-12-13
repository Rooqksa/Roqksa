import test from 'node:test';
import assert from 'node:assert/strict';

import { handlePremiumIdStore } from '../cloudflare/premium-id-store.js';

const string = stringValue => ({ stringValue });
const int = n => ({ integerValue: String(n) });

function store(credits = 100) {
  const docs = new Map([
    ['publicProfiles/buyer', {name: 'publicProfiles/buyer', fields: {}}],
  ]);
  let commits = 0;
  return {
    docs,
    get commits() { return commits; },
    read: async path => docs.get(path),
    freeCoinCredits: async () => credits,
    write: (name, previous, fields) => ({name, previous, fields}),
    remove: doc => ({name: doc.name, previous: doc, delete: true}),
    async commit(writes) {
      for (const write of writes) {
        assert.equal(docs.get(write.name), write.previous ?? undefined);
      }
      for (const write of writes) {
        if (write.delete) docs.delete(write.name);
        else docs.set(write.name, { name: write.name, fields: {...write.previous?.fields, ...write.fields} });
      }
      commits++;
    },
  };
}

test('only the owner can set, change and remove listing prices', async () => {
  const db = store();
  const item = {premiumId: 'Hams', price: 45};
  await assert.rejects(handlePremiumIdStore('list', 'buyer', item, db, false), {status: 403});
  await assert.rejects(handlePremiumIdStore('list', 'owner', {...item, price: -1}, db, true), {status: 400});
  await assert.rejects(handlePremiumIdStore('list', 'owner', {...item, premiumId: '01234567'}, db, true), {status: 400});
  await handlePremiumIdStore('list', 'owner', item, db, true);
  await handlePremiumIdStore('list', 'owner', {...item, price: 52}, db, true);
  assert.equal(db.docs.get('premiumIdListings/hams').fields.price.integerValue, '52');
  await assert.rejects(handlePremiumIdStore('unlist', 'buyer', item, db, false), {status: 403});
  await handlePremiumIdStore('unlist', 'owner', item, db, true);
  assert.equal(db.docs.has('premiumIdListings/hams'), false);
});

test('purchase charges once, records its origin and activates the alias', async () => {
  const db = store();
  const item = {premiumId: 'Hams', price: 60};
  db.docs.set('wallets/buyer', { name: 'wallets/buyer', fields: {spaceCoinDelta: int(-10)} });
  await handlePremiumIdStore('list', 'owner', item, db, true);
  await assert.rejects(handlePremiumIdStore('purchase', 'buyer', {...item, price: 30}, db, false), {status: 409});
  assert.equal(db.commits, 1);
  for (let retry = 0; retry < 2; retry++) {
    assert.deepEqual(await handlePremiumIdStore('purchase', 'buyer', item, db, false), {ok: true, displayId: 'Hams'});
  }
  assert.equal(db.commits, 2);
  assert.equal(db.docs.get('wallets/buyer').fields.spaceCoinDelta.integerValue, '-70');
  assert.equal(db.docs.get('memberAliases/buyer').fields.displayId.stringValue, 'Hams');
  assert.equal(db.docs.get('premiumMemberIds/hams').fields.ownerUid.stringValue, 'buyer');
  assert.equal(db.docs.get('premiumAssets/hams').fields.acquisition.stringValue, 'storePurchase');
  assert.equal(db.docs.get('walletLedger/premium-id-hams').fields.coins.integerValue, '60');
  assert.equal(db.docs.has('premiumIdListings/hams'), false);
  await assert.rejects(handlePremiumIdStore('list', 'owner', item, db, true), {status: 409});
});

test('an existing gift or insufficient funds prevents spending and claiming', async () => {
  const db = store(25);
  const item = {premiumId: 'الهمس', price: 30};
  await handlePremiumIdStore('list', 'owner', item, db, true);
  await assert.rejects(handlePremiumIdStore('purchase', 'buyer', item, db, false), {status: 409});
  assert.equal(db.docs.has('wallets/buyer'), false);
  db.docs.set('memberAliases/buyer', {
    name: 'memberAliases/buyer',
    fields: {normalizedId: string('gift')},
  });
  await assert.rejects(handlePremiumIdStore('purchase', 'buyer', item, db, false), {status: 409});
  assert.equal(db.commits, 1);
  assert.equal(db.docs.has('premiumAssets/' + item.premiumId), false);
});

test('a free listing can be claimed without touching the wallet', async () => {
  const db = store(0);
  const item = {premiumId: 'Free', price: 0};
  await handlePremiumIdStore('list', 'owner', item, db, true);
  assert.deepEqual(await handlePremiumIdStore('purchase', 'buyer', item, db, false), {ok: true, displayId: 'Free'});
  assert.equal(db.docs.has('wallets/buyer'), false);
});


test('Arabic IDs use the same document key when listed and claimed', async () => {
  const db = store();
  const item = {premiumId: 'همس٧', price: 5};
  await handlePremiumIdStore('list', 'owner', item, db, true);
  assert.equal(db.docs.has('premiumIdListings/همس7'), true);
  await handlePremiumIdStore('purchase', 'buyer', {...item, premiumId: 'همس7'}, db, false);
  assert.equal(db.docs.has('premiumMemberIds/همس7'), true);
  assert.equal(db.docs.get('memberAliases/buyer').fields.displayId.stringValue, 'همس7');
});

test('the listing color is controlled by the owner and follows the ID at purchase', async () => {
  const db = store();
  const item = {premiumId: 'Tone', price: 5};
  await assert.rejects(
    handlePremiumIdStore('list', 'owner', {...item, style: 'transparent'}, db, true),
    {status: 400},
  );
  await handlePremiumIdStore('list', 'owner', {...item, style: 'gold'}, db, true);
  await handlePremiumIdStore('list', 'owner', {...item, price: 7}, db, true);
  assert.equal(db.docs.get('premiumIdListings/tone').fields.style.stringValue, 'gold');
  await handlePremiumIdStore('purchase', 'buyer', {...item, price: 7, style: 'ruby'}, db, false);
  assert.equal(db.docs.get('memberAliases/buyer').fields.style.stringValue, 'gold');
});

test('only the owner recolors the expected active alias without changing the ID', async () => {
  const db = store();
  const path = 'memberAliases/buyer';
  db.docs.set(path, {name: path, fields: {displayId: string('Hams'), normalizedId: string('hams')}});
  const fields = {targetUid: 'buyer', premiumId: 'Hams', style: '#caff06'};
  await assert.rejects(handlePremiumIdStore('set-style', 'buyer', fields, db, false), {status: 403});
  await assert.rejects(handlePremiumIdStore('set-style', 'owner', {...fields, style: '#BAD'}, db, true), {status: 400});
  await assert.rejects(handlePremiumIdStore('set-style', 'owner', {...fields, premiumId: 'Old'}, db, true), {status: 409});
  await handlePremiumIdStore('set-style', 'owner', fields, db, true);
  assert.equal(db.docs.get(path).fields.style.stringValue, '#CAFF06');
  assert.equal(db.docs.get(path).fields.displayId.stringValue, 'Hams');
  assert.equal(db.docs.get(path).fields.normalizedId.stringValue, 'hams');
  assert.equal(db.commits, 1);
});
