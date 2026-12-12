import assert from 'node:assert/strict';
import test from 'node:test';
import { handleVoiceWave } from '../cloudflare/voice-wave-store.js';

const uid = 'member';
const owned = 'voiceWavePurchases/member/waves/201';
const selection = 'equippedVoiceWaves/member';
const wallet = 'wallets/member';
const int = value => ({ integerValue: String(value) });

function setup(price, balance = 100, visible = true) {
  const docs = new Map([
    ['voiceWaveListings/201', {fields: {price: int(price), visible: {booleanValue: visible}}}],
  ]);
  const db = {
    read: async path => docs.get(path),
    freeCoinCredits: async () => balance,
    write: (path, prior, fields) => ({path, prior, fields}),
    remove: doc => ({path: selection, prior: doc}),
    async commit(writes) {
      for (const {path, prior} of writes) {
        assert.equal(docs.get(path) ?? null, prior ?? null);
      }
      for (const {path, fields} of writes) {
        if (fields) docs.set(path, {fields});
        else docs.delete(path);
      }
    },
  };
  return {docs, db};
}

test('purchases debit only once and only owned waves can be equipped', async () => {
  const {docs, db} = setup(50);
  await assert.rejects(handleVoiceWave('equip', uid, {id: 201}, db), {status: 403});
  await handleVoiceWave('purchase', uid, {id: 201, price: 50}, db);
  await handleVoiceWave('purchase', uid, {id: 201, price: 50}, db);
  assert.equal(docs.get(wallet).fields.spaceCoinDelta.integerValue, '-50');
  assert.equal(docs.get(owned).fields.price.integerValue, '50');
  assert.equal([...docs.keys()].filter(path => path.startsWith('walletLedger/')).length, 1);
  await handleVoiceWave('equip', uid, {id: 201}, db);
  assert.equal(docs.get(selection).fields.id.integerValue, '201');
  await handleVoiceWave('unequip', uid, {id: 201}, db);
  assert.equal(docs.has(selection), false);
});

test('server checks price, visibility and balance, and free waves skip debit', async () => {
  const {docs, db} = setup(150);
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, price: 0}, db), {status: 409});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, price: 150}, db), {status: 400});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, price: 0}, setup(0, 0, false).db), {status: 409});
  assert.equal(docs.has(owned), false);
  const free = setup(0, 0);
  await handleVoiceWave('purchase', uid, {id: 201, price: 0}, free.db);
  assert.equal(free.docs.get(owned).fields.price.integerValue, '0');
  assert.equal(free.docs.has(wallet), false);
});

test('animated waves use preset prices, allow owner overrides, and can be equipped', async () => {
  const {docs, db} = setup(50, 5000);
  docs.set('voiceWaveListings/201', {fields: {visible: {booleanValue: true}}});
  docs.set('voiceWaveListings/250', {fields: {price: int(0)}});
  docs.set('voiceWaveListings/202', {fields: {visible: {booleanValue: false}}});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 251, price: 0}, db), {status: 400});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 202, price: 10000}, db), {status: 409});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, price: 0}, db), {status: 409});
  await handleVoiceWave('purchase', uid, {id: 201, price: 5000}, db);
  assert.equal(docs.get(wallet).fields.spaceCoinDelta.integerValue, '-5000');
  await handleVoiceWave('purchase', uid, {id: 250, price: 0}, db);
  await handleVoiceWave('equip', uid, {id: 250}, db);
  assert.equal(docs.get(selection).fields.id.integerValue, '250');
  await handleVoiceWave('unequip', uid, {id: 250}, db);
  assert.equal(docs.has(selection), false);
});

test('retired waves cannot be purchased but previous owners can still equip them', async () => {
  const {docs, db} = setup(0);
  const legacyPurchase = 'voiceWavePurchases/member/waves/1';
  docs.set('voiceWaveListings/1', {fields: {price: int(0)}});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 1, price: 0}, db), {status: 409});
  assert.equal(docs.has(legacyPurchase), false);
  docs.set(legacyPurchase, {fields: {price: int(0)}});
  await handleVoiceWave('equip', uid, {id: 1}, db);
  assert.equal(docs.get(selection).fields.id.integerValue, '1');
  await handleVoiceWave('unequip', uid, {id: 1}, db);
  assert.equal(docs.has(selection), false);
  assert.equal(docs.has(wallet), false);
});
