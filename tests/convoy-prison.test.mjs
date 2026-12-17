import assert from 'node:assert/strict';
import test from 'node:test';
import { convoyPrisonAction, recordConvoyCapture, settleConvoyCaptivity } from '../cloudflare/convoy-prison.js';

const now = 12345;
const victim = { uid: 'victim', tribe: 'blue' };
const captor = { uid: 'captor', tribe: 'red' };
const event = { id: '00000000-0000-4000-8000-000000000001', captive: victim, captor, capturedAt: now };
const stock = quantities => ({ stock: { mapValue: {
  fields: Object.fromEntries(Object.entries(quantities).map(([key, value]) => [key, { integerValue: String(value) }])),
} } });
const blueCity = 'tribes/blue/game/city';
const redCity = 'tribes/red/game/city';

function database(resources = { food: 50000, wood: 40000, stone: 31000 }) {
  const docs = new Map([
    [blueCity, { name: blueCity, fields: stock(resources) }],
    [redCity, { name: redCity, fields: stock({ food: 0, wood: 0, stone: 0 }) }],
  ]);
  return {
    read: async path => docs.get(path) ?? null,
    write: (path, previous, fields) => ({ path, previous, fields }),
    remove: doc => ({ path: doc.name, previous: doc, remove: true }),
    freeCoinCredits: async () => 6000,
    async commit(writes) {
      for (const write of writes) assert.equal(docs.get(write.path) ?? null, write.previous);
      for (const { path, previous, remove, fields } of writes) {
        if (remove) docs.delete(path);
        else docs.set(path, { name: path, fields: { ...previous?.fields, ...fields } });
      }
    },
    async resource(path, type) {
      return Number((await this.read(path)).fields.stock.mapValue.fields[type].integerValue);
    },
  };
}

test('gates open a four-hour custody case and lock the imprisoned king', async () => {
  const db = database();
  const state = await recordConvoyCapture(db, event);
  assert.equal(state.deadline, now + 4 * 60 * 60 * 1000);
  assert.equal(state.ransom, null);
  assert.deepEqual(await recordConvoyCapture(db, event), state);
  assert.ok(await db.read('convoyPrisonerLocks/victim'));
});

test('only the captor may set ransom within the three caps', async () => {
  const db = database();
  await recordConvoyCapture(db, event);
  const input = { id: event.id, food: 150000, wood: 30000, coins: 6000 };
  await assert.rejects(convoyPrisonAction(db, victim.uid, 'set-ransom', input, now), { status: 403 });
  await assert.rejects(convoyPrisonAction(db, captor.uid, 'set-ransom', { ...input, coins: 6001 }, now), { status: 400 });
  const state = await convoyPrisonAction(db, captor.uid, 'set-ransom', input, now);
  assert.deepEqual(state.ransom, { food: 150000, wood: 30000, coins: 6000 });
});

test('paying ransom settles actual castle stocks and coin wallets once', async () => {
  const db = database();
  await recordConvoyCapture(db, event);
  await convoyPrisonAction(db, captor.uid, 'set-ransom', { id: event.id, food: 100, wood: 20, coins: 6000 }, now);
  const paid = await convoyPrisonAction(db, victim.uid, 'pay', { id: event.id }, now);
  assert.equal(paid.status, 'ransom_paid');
  assert.equal(await db.resource(blueCity, 'food'), 49900);
  assert.equal(await db.resource(redCity, 'wood'), 20);
  assert.equal((await db.read('wallets/victim')).fields.spaceCoinDelta.integerValue, '-6000');
  assert.equal((await db.read('wallets/captor')).fields.spaceCoinDelta.integerValue, '6000');
  assert.equal(await db.read('convoyPrisonerLocks/victim'), null);
  await assert.rejects(convoyPrisonAction(db, victim.uid, 'pay', { id: event.id }, now), { status: 409 });
});

test('a missed deadline deducts 40k food, 30k wood and 30k stone exactly once', async () => {
  const db = database();
  const { deadline } = await recordConvoyCapture(db, event);
  assert.equal((await settleConvoyCaptivity(db, event.id, deadline - 1)).status, 'held');
  assert.equal((await settleConvoyCaptivity(db, event.id, deadline)).status, 'penalty_paid');
  await settleConvoyCaptivity(db, event.id, deadline + 60000);
  assert.deepEqual(await Promise.all(['food','wood','stone'].map(key => db.resource(blueCity, key))), [10000, 10000, 1000]);
});

test('shortages keep the case open without partial deductions', async () => {
  const db = database({ food: 50000, wood: 2000, stone: 30000 });
  const { deadline } = await recordConvoyCapture(db, event);
  const state = await settleConvoyCaptivity(db, event.id, deadline);
  assert.equal(state.status, 'awaiting_support');
  assert.deepEqual(state.missing, { wood: 28000 });
  assert.equal(await db.resource(blueCity, 'food'), 50000);
  assert.ok(await db.read('convoyPrisonerLocks/victim'));
  const city = await db.read(blueCity);
  await db.commit([db.write(blueCity, city, stock({ food: 50000, wood: 30000, stone: 30000 }))]);
  assert.equal((await settleConvoyCaptivity(db, event.id, deadline + 60000)).status, 'penalty_paid');
});

test('a friend can send a resource box, a retry never charges again', async () => {
  const db = database({ food: 50000, wood: 2000, stone: 30000 });
  const writes = [
    db.write('tribeMemberships/friend', null, { tribeId: { stringValue: 'green' } }),
    db.write('friendships/friend/friends/victim', null, { status: { stringValue: 'accepted' } }),
    db.write('tribes/green', null, { leaderUid: { stringValue: 'friend' } }),
    db.write('tribes/green/game/city', null, stock({ food: 0, wood: 28000, stone: 0 })),
  ];
  await db.commit(writes);
  const { deadline } = await recordConvoyCapture(db, event);
  const box = { id: event.id, requestId: '00000000-0000-4000-8000-000000000024', resource: 'wood', amount: 28000 };
  await assert.rejects(convoyPrisonAction(db, 'stranger', 'support', box, deadline), { status: 403 });
  assert.deepEqual(await convoyPrisonAction(db, 'friend', 'support', box, deadline), { sent: true });
  assert.deepEqual(await convoyPrisonAction(db, 'friend', 'support', box, deadline), { sent: true });
  assert.equal(await db.resource(blueCity, 'wood'), 30000);
  assert.equal((await settleConvoyCaptivity(db, event.id, deadline)).status, 'penalty_paid');
});
