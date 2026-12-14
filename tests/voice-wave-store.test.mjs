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
    ['voiceWaveListings/201', {fields: {dailyPrice: int(price), visible: {booleanValue: visible}}}],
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
  await handleVoiceWave('purchase', uid, {id: 201, term: 'daily', price: 50}, db);
  await handleVoiceWave('purchase', uid, {id: 201, term: 'daily', price: 50}, db);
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
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, term: 'daily', price: 0}, db), {status: 409});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, term: 'daily', price: 150}, db), {status: 400});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, term: 'daily', price: 0}, setup(0, 0, false).db), {status: 409});
  assert.equal(docs.has(owned), false);
  const free = setup(0, 0);
  await handleVoiceWave('purchase', uid, {id: 201, term: 'daily', price: 0}, free.db);
  assert.equal(free.docs.get(owned).fields.price.integerValue, '0');
  assert.equal(free.docs.has(wallet), false);
});

test('daily, weekly and monthly purchases expire and can be bought again', async () => {
  const {docs, db} = setup(50, 1000);
  const now = Date.UTC(2026, 0, 1);
  const day = 86400000;
  docs.set('voiceWaveListings/255', {
    fields: {dailyPrice: int(15), weeklyPrice: int(50), monthlyPrice: int(120)},
  });
  let start = now;
  for (const [term, price, days] of [['daily', 15, 1], ['weekly', 50, 7], ['monthly', 120, 30]]) {
    await handleVoiceWave('purchase', uid, {id: 255, term, price}, db, start);
    await handleVoiceWave('equip', uid, {id: 255}, db, start);
    const expires = start + days * day;
    assert.equal(Date.parse(docs.get(selection).fields.expiresAt.timestampValue), expires);
    await assert.rejects(handleVoiceWave('equip', uid, {id: 255}, db, expires), {status: 403});
    start = expires;
  }
  assert.equal(docs.get(wallet).fields.spaceCoinDelta.integerValue, '-185');
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 256, term: 'daily', price: 0}, db), {status: 400});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, term: 'toString', price: 0}, db), {status: 400});
  await assert.rejects(handleVoiceWave('purchase', uid, {id: 201, term: 'weekly', price: 0}, db), {status: 409});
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
