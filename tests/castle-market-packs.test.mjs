import assert from 'node:assert/strict';
import test from 'node:test';
import defaults from '../assets/tribes/castle-market-defaults.json' with { type: 'json' };
import { handleCastleMarketPack } from '../cloudflare/castle-market-packs.js';

const string = stringValue => ({stringValue});
const buyer = 'buyer';
const uid = 'tribe';
const catalog = 'appConfig/castleMarketPacks';
const receipt = 'tribes/tribe/castlePackReceipts/request-1';

function fixture() {
  const docs = new Map([
    ['tribes/tribe', {fields: {leaderUid: string(buyer)}}],
    ['tribeMemberships/buyer', {fields: {tribeId: string(uid)}}],
    ['tribeMemberships/stranger', {fields: {tribeId: string(uid)}}],
    ['tribes/tribe/game/city', {fields: {}}],
  ]);
  const db = {
    read: async path => docs.get(path),
    write: (path, previous, fields) => ({path, fields}),
    freeCoinCredits: async () => 100,
    async commit(writes) {
      for (const {path, fields} of writes) docs.set(path, {fields});
    },
  };
  return {docs, db};
}

test('only owner prices are accepted and a retried purchase credits one castle receipt', async () => {
  const {docs, db} = fixture();
  const order = {id: defaults[0].id, tribeId: uid, secondary: false, requestId: 'request-1', price: 825, revision: 0};
  await assert.rejects(handleCastleMarketPack('buy', buyer, order, db, false), {status: 409});
  const pack = {...defaults[0], currency: 'coins', price: 60};
  const input = {packs: [pack], revision: 0};
  await assert.rejects(handleCastleMarketPack('configure', buyer, input, db, false), {status: 403});
  await assert.rejects(handleCastleMarketPack('configure', buyer, {
    packs: [{...pack, food: -1}], revision: 0,
  }, db, true), {status: 400});
  await handleCastleMarketPack('configure', buyer, input, db, true);
  assert.equal(docs.get(catalog).fields.revision.integerValue, '1');
  await assert.rejects(handleCastleMarketPack('configure', buyer, input, db, true), {status: 409});

  await assert.rejects(handleCastleMarketPack('buy', buyer, {...order, price: 60}, db, false), {status: 409});
  const quote = {...order, price: 60, revision: 1};
  await assert.rejects(handleCastleMarketPack('buy', 'stranger', quote, db, false), {status: 403});
  await assert.rejects(handleCastleMarketPack('buy', buyer, {...quote, secondary: true}, db, false), {status: 403});
  await handleCastleMarketPack('buy', buyer, quote, db, false);
  await handleCastleMarketPack('buy', buyer, quote, db, false);
  assert.deepEqual(JSON.parse(docs.get(receipt).fields.payload.stringValue), pack);
  assert.equal(docs.get('wallets/buyer').fields.spaceCoinDelta.integerValue, '-60');
  assert.equal([...docs.keys()].filter(path => path.startsWith('walletLedger/')).length, 1);
  await assert.rejects(handleCastleMarketPack('buy', buyer, {
    ...quote, requestId: 'request-2',
  }, db, false), {status: 409});
  assert.equal(docs.has('tribes/tribe/castlePackReceipts/request-2'), false);
});


test('owner offers begin on save, preserve the end when edited, and expire before checkout', async () => {
  const {docs, db} = fixture();
  const now = 1_800_000_000_000;
  const endsAt = now + 60_000;
  const pack = {...defaults[0], currency: 'coins', price: 60};
  const offer = {percent: 50, durationMinutes: 1};
  const configure = (pack, revision, time, isOwner = true) =>
    handleCastleMarketPack('configure', buyer, {packs: [pack], revision}, db, isOwner, time);
  await assert.rejects(configure({...pack, offer}, 0, now, false), {status: 403});
  await assert.rejects(configure({...pack, offer: {...offer, percent: 100}}, 0, now), {status: 400});
  await assert.rejects(configure({...pack, offer: {percent: 50, endsAt}}, 0, now), {status: 400});
  await configure({...pack, offer}, 0, now);
  const [stored] = JSON.parse(docs.get(catalog).fields.payload.stringValue);
  assert.deepEqual(stored.offer, {percent: 50, endsAt});
  await configure({...stored, title: 'باقة معدلة'}, 1, now + 1000);
  assert.equal(JSON.parse(docs.get(catalog).fields.payload.stringValue)[0].offer.endsAt, endsAt);

  const quote = {id: pack.id, tribeId: uid, secondary: false, requestId: 'request-1', price: 30, revision: 2};
  const buy = (order, time) => handleCastleMarketPack('buy', buyer, order, db, false, time);
  await buy(quote, endsAt - 1);
  await buy(quote, endsAt);
  assert.equal(docs.get('wallets/buyer').fields.spaceCoinDelta.integerValue, '-30');
  await assert.rejects(buy({...quote, requestId: 'request-2'}, endsAt), {status: 409});
  await buy({...quote, requestId: 'request-2', price: 60}, endsAt);
  assert.equal(docs.get('wallets/buyer').fields.spaceCoinDelta.integerValue, '-90');
  assert.deepEqual([...docs.entries()]
    .filter(([path]) => path.startsWith('walletLedger/'))
    .map(([, doc]) => doc.fields.coins.integerValue), ['30', '60']);
});
