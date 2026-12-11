import assert from 'node:assert/strict';
import test from 'node:test';
import { handleTribeMarket } from '../cloudflare/tribe-markets.js';

const int = amount => ({integerValue: String(amount)});
const str = text => ({stringValue: text});
const map = fields => ({mapValue: {fields}});
const stock = food => map({food: int(food), wood: int(20), stone: int(30)});
const now = Date.parse('2026-12-10T10:00:00Z');

function fixture(credits = 100, buyerStock = 30) {
  const docs = new Map();
  const seed = (path, fields) => docs.set(path, {fields});
  for (const [uid, tribe] of [['seller', 'east'], ['buyer', 'west'], ['ally', 'east']]) {
    seed('tribeMemberships/' + uid, {tribeId: str(tribe)});
  }
  seed('tribes/east', {leaderUid: str('seller')});
  seed('worldCastles/east', {});
  seed('tribes/east/game/city', {stock: stock(150)});
  seed('tribes/west/game/city', {
    stock: stock(buyerStock), levels: map({warehouse: int(1)}), action: str('harvest'),
  });
  const db = {
    read: async path => docs.get(path),
    countActiveTribeMarkets: async (time, limit) => Math.min(limit,
      [...docs].filter(([path, doc]) => path.startsWith('tribeMarkets/') &&
        Date.parse(doc.fields.endsAt.timestampValue) > time).length),

    freeCoinCredits: async uid => uid === 'buyer' ? credits : 300,
    write: (path, prior, fields) => ({path, prior, fields}),
    async commit(writes) {
      for (const {path, prior} of writes) assert.equal(docs.get(path) ?? null, prior ?? null);
      for (const {path, prior, fields} of writes) seed(path, {...prior?.fields, ...fields});
    },
  };
  const run = (action, uid, fields, time = now) =>
    handleTribeMarket(action, uid, {id: 'east', ...fields}, db, uid === 'owner', time);
  return {run, docs};
}

async function prepare(run) {
  await run('configure', 'owner', {enabled: true, price: 50, days: 30});
  await run('rent', 'seller', {price: 50, days: 30});
}

test('owner enables rentals and only the castle leader can rent', async () => {
  const {run, docs} = fixture();
  await assert.rejects(run('rent', 'seller', {price: 50, days: 30}), {status: 409});
  await assert.rejects(run('configure', 'seller', {enabled: true, price: 50, days: 30}), {status: 403});
  await run('configure', 'owner', {enabled: true, price: 50, days: 7});
  await assert.rejects(run('rent', 'seller', {price: 50, days: 7}), {status: 409});
  await run('rent', 'seller', {price: 50, days: 30});
  assert.equal(docs.get('tribeMarkets/east').fields.endsAt.timestampValue,
    new Date(now + 30 * 86400000).toISOString());
  await assert.rejects(run('rent', 'ally', {price: 50, days: 30}), {status: 403});
  await run('rent', 'seller', {price: 50, days: 30});
  assert.equal(docs.get('wallets/seller').fields.spaceCoinDelta.integerValue, '-50');
  assert.equal(docs.get('tribeMarkets/east').fields.stock.mapValue.fields.food.integerValue, '0');
});

async function stocked(f) {
  const {run, docs} = f;
  await prepare(run);
  const leaseId = docs.get('tribeMarkets/east').fields.leaseId.stringValue;
  const grant = {leaseId, requestId: 'grant1', values: {food: 15, wood: 0, stone: 0}};
  await assert.rejects(run('grant', 'seller', grant), {status: 403});
  await run('grant', 'owner', grant);
  await run('grant', 'owner', grant);
  await assert.rejects(run('prices', 'buyer', {leaseId, values: grant.values}), {status: 403});
  await run('prices', 'seller', {leaseId, values: {food: 4, wood: 0, stone: 0}});
  return {leaseId, resource: 'food', quantity: 10, unitPrice: 4, requestId: 'sale1'};
}

test('sale is atomic and retries do not duplicate coins or resources', async () => {
  const f = fixture();
  const order = await stocked(f);
  const {run, docs} = f;
  await assert.rejects(run('buy', 'ally', order), {status: 403});
  await assert.rejects(run('buy', 'buyer', {...order, unitPrice: 1}), {status: 409});
  await run('buy', 'buyer', order);
  await run('buy', 'buyer', order);
  await assert.rejects(run('buy', 'buyer', {...order, quantity: 11}), {status: 409});
  assert.equal(docs.get('wallets/buyer').fields.spaceCoinDelta.integerValue, '-40');
  assert.equal(docs.get('wallets/seller').fields.spaceCoinDelta.integerValue, '-10');
  const city = docs.get('tribes/west/game/city').fields;
  assert.equal(city.stock.mapValue.fields.food.integerValue, '40');
  assert.equal(city.action.stringValue, 'harvest');
  assert.equal(docs.get('tribeMarkets/east').fields.stock.mapValue.fields.food.integerValue, '5');
});

test('unaffordable, expired and over-capacity sales leave the wallet untouched', async () => {
  for (const [credits, stock, time] of [[30, 30, now], [100, 748, now], [100, 30, now + 31 * 86400000]]) {
    const f = fixture(credits, stock);
    const order = await stocked(f);
    await assert.rejects(f.run('buy', 'buyer', order, time), {status: 409});
    assert.equal(f.docs.has('wallets/buyer'), false);
  }
});


test('five existing leases fill capacity and an expired contract frees a place', async () => {
  const {run, docs} = fixture();
  await run('configure', 'owner', {enabled: true, price: 50, days: 30});
  for (let i = 1; i <= 5; i++) {
    docs.set('tribeMarkets/leased' + i, {fields: {
      endsAt: {timestampValue: new Date(now + 86400000).toISOString()},
    }});
  }
  await assert.rejects(run('rent', 'seller', {price: 50, days: 30}), {status: 409});
  assert.equal(docs.has('wallets/seller'), false);
  await run('rent', 'seller', {price: 50, days: 30}, now + 86400000);
  assert.equal(docs.get('wallets/seller').fields.spaceCoinDelta.integerValue, '-50');
});

test('the owner can raise capacity while older settings clients preserve it', async () => {
  const {run, docs} = fixture();
  const terms = {enabled: true, price: 50, days: 30};
  for (let i = 1; i <= 5; i++) {
    docs.set('tribeMarkets/leased' + i, {fields: {
      endsAt: {timestampValue: new Date(now + 86400000).toISOString()},
    }});
  }
  await assert.rejects(run('configure', 'owner', {...terms, maxMarkets: 0}), {status: 400});
  await run('configure', 'owner', {...terms, maxMarkets: 6});
  await run('configure', 'owner', terms);
  assert.equal(docs.get('appConfig/tribeMarkets').fields.maxMarkets.integerValue, '6');
  await run('rent', 'seller', {price: 50, days: 30});
});

test('two simultaneous rental attempts cannot claim the final available place', async () => {
  const {run, docs} = fixture();
  await run('configure', 'owner', {enabled: true, price: 50, days: 30});
  for (let i = 1; i <= 4; i++) {
    docs.set('tribeMarkets/leased' + i, {fields: {
      endsAt: {timestampValue: new Date(now + 86400000).toISOString()},
    }});
  }
  docs.set('tribes/west', {fields: {leaderUid: str('buyer')}});
  docs.set('worldCastles/west', {fields: {}});
  const requests = await Promise.allSettled([
    run('rent', 'seller', {price: 50, days: 30}),
    run('rent', 'buyer', {id: 'west', price: 50, days: 30}),
  ]);
  assert.equal(requests.filter(result => result.status === 'fulfilled').length, 1);
  assert.equal([...docs.keys()].filter(path => path.startsWith('tribeMarkets/')).length, 5);
  assert.equal([...docs.keys()].filter(path => path.startsWith('wallets/')).length, 1);
});
