import assert from 'node:assert/strict';
import test from 'node:test';
import defaults from '../assets/tribes/castle-market-defaults.json' with { type: 'json' };
import { handleCastleMarketPack } from '../cloudflare/castle-market-packs.js';

const string = stringValue => ({stringValue});
const buyer = 'buyer';
const uid = 'tribe';
const catalog = 'appConfig/castleMarketPacks';
const receipt = 'tribes/tribe/castlePackReceipts/request-1';

test('only owner prices are accepted and a retried purchase credits one castle receipt', async () => {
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
