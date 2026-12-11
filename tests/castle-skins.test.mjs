import assert from 'node:assert/strict';
import test from 'node:test';
import {handleCastleSkin} from '../cloudflare/castle-skins.js';

const listing = 'castleSkinListings/3';
const purchase = 'castleSkinPurchases/leader/skins/3';
const wallet = 'wallets/leader';
const castle = 'worldCastles/tribe';
const int = value => ({integerValue: String(value)});
const string = value => ({stringValue: value});

function setup() {
  const docs = new Map(Object.entries({
    'tribeMemberships/leader': {fields: {tribeId: string('tribe')}},
    'tribeMemberships/member': {fields: {tribeId: string('tribe')}},
    'tribes/tribe': {fields: {leaderUid: string('leader')}},
    [castle]: {fields: {castle: int(1), hallLevel: int(20)}},
  }));
  const db = {
    read: async path => docs.get(path),
    freeCoinCredits: async () => 100,
    write: (path, prior, fields) => ({path, prior, fields}),
    async commit(writes) {
      for (const {path, prior} of writes) {
        assert.equal(docs.get(path) ?? null, prior ?? null);
      }
      for (const {path, fields} of writes) {
        docs.set(path, {fields: {...docs.get(path)?.fields, ...fields}});
      }
    },
  };
  return {docs, db};
}

test('only the owner sets store visibility and a buyer is charged only once', async () => {
  const {docs, db} = setup();
  const configure = (visible, price, isOwner = true) =>
    handleCastleSkin('configure', 'owner', {id: 3, visible, price}, db, isOwner);
  const buy = price => handleCastleSkin('purchase', 'leader', {id: 3, price}, db);
  await assert.rejects(configure(true, 50, false), {status: 403});
  await assert.rejects(buy(50), {status: 409});
  await configure(true, 110);
  await assert.rejects(buy(110), {status: 409});
  await configure(true, 50);
  await assert.rejects(buy(1), {status: 409});
  await buy(50);
  await configure(false, 60);
  await buy(50);
  assert.deepEqual(docs.get(purchase).fields.price, int(50));
  assert.deepEqual(docs.get(wallet).fields.spaceCoinDelta, int(-50));
  assert.equal([...docs.keys()].filter(path => path.startsWith('walletLedger/')).length, 1);
  assert.equal(docs.get(listing).fields.visible.booleanValue, false);
  await assert.rejects(
    handleCastleSkin('purchase', 'leader', {id: 8, price: 0}, db),
    {status: 400},
  );
});

test('owned hidden skins can still be equipped and only the leader changes castle art', async () => {
  const {docs, db} = setup();
  const input = {id: 3, tribeId: 'tribe'};
  await assert.rejects(handleCastleSkin('equip', 'leader', input, db), {status: 403});
  await handleCastleSkin('configure', 'owner', {id: 3, visible: true, price: 0}, db, true);
  for (const uid of ['leader', 'member']) {
    await handleCastleSkin('purchase', uid, {id: 3, price: 0}, db);
  }
  assert.equal(docs.has(wallet), false);
  await assert.rejects(handleCastleSkin('equip', 'member', input, db), {status: 403});
  await handleCastleSkin('configure', 'owner', {id: 3, visible: false, price: 0}, db, true);
  await handleCastleSkin('equip', 'leader', input, db);
  assert.deepEqual(docs.get(castle).fields, {castle: int(1), hallLevel: int(20), skin: int(3)});
  await handleCastleSkin('unequip', 'leader', input, db);
  assert.deepEqual(docs.get(castle).fields.skin, int(0));
});
