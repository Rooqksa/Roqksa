import test from 'node:test';
import assert from 'node:assert/strict';
import { handleCoinAgency } from '../cloudflare/coin-agency.js';

const actor = 'agent1';
const owner = 'owner1';
const target = 'recipient1';
const id = n => String(n).padStart(20, '0');

function store() {
  const records = new Map([['users/' + actor, {}], ['users/' + target, {}]]);
  let timestamp = 0;
  return {
    records,
    read: async path => records.get(path) ?? null,
    auditQuery: async (path, query) => [...records.values()].filter(doc =>
      doc.name?.startsWith(path + '/operations/') &&
      (!query.where || doc.fields.status.stringValue === 'pending')),
    write: (path, previous, fields) => ({ path, previous, fields }),
    async commit(writes) {
      for (const { path, previous } of writes) {
        if ((records.get(path) ?? null) !== previous) {
          throw Object.assign(new Error('conflict'), { status: 409 });
        }
      }
      for (const { path, previous, fields } of writes) {
        records.set(path, {
          name: path,
          updateTime: String(++timestamp),
          fields: { ...previous?.fields, ...fields },
        });
      }
    },
  };
}

function endpoint(db) {
  return (action, actorUid, input = {}) => handleCoinAgency(
    action, actorUid, input, db, async () => target, actorUid === owner,
  );
}

test('only the owner grants an agency and credit operations are idempotent', async () => {
  const call = endpoint(store());
  const grant = { id: id(1), targetUid: actor, active: true, coins: 20 };
  await assert.rejects(call('owner-save', actor, grant), { status: 403 });
  assert.deepEqual(await call('status', actor), { active: false, balance: 0 });
  assert.deepEqual(await call('owner-save', owner, grant), { active: true, balance: 20 });
  assert.deepEqual(await call('owner-save', owner, grant), { active: true, balance: 20 });
  await assert.rejects(call('owner-save', owner, { ...grant, coins: 21 }), { status: 409 });
});

test('parallel transfers cannot overspend or double-credit a retry', async () => {
  const db = store();
  const call = endpoint(db);
  const transfer = { memberId: '12345678', coins: 18 };
  await assert.rejects(call('transfer', actor, { ...transfer, id: id(4) }), { status: 403 });
  await call('owner-save', owner, { id: id(1), targetUid: actor, active: true, coins: 20 });
  const requests = await Promise.allSettled([2, 3].map(n => call('transfer', actor, { ...transfer, id: id(n) })));
  assert.equal(requests.filter(request => request.status === 'fulfilled').length, 1);
  const successfulId = id(requests.findIndex(request => request.status === 'fulfilled') + 2);
  assert.deepEqual(await call('transfer', actor, { ...transfer, id: successfulId }), { balance: 2 });
  const orders = [...db.records].filter(([path]) => path.startsWith('coinTopUpOrders/'));
  assert.equal(orders.length, 1);
  assert.equal(orders[0][1].fields.uid.stringValue, target);
  assert.equal(orders[0][1].fields.purchaseMode.stringValue, 'agencyTransfer');
  await call('owner-save', owner, { id: id(5), targetUid: actor, active: false, coins: 0 });
  await assert.rejects(call('transfer', actor, { ...transfer, id: id(6) }), { status: 403 });
});

test('pack requests require owner approval and apply a recorded amount once', async () => {
  const call = endpoint(store());
  await call('owner-save', owner, { id: id(1), targetUid: actor, active: true, coins: 0 });
  await call('request-pack', actor, { id: id(2), pack: 'growth' });
  assert.equal((await call('status', actor)).balance, 0);
  const decision = { targetUid: actor, id: id(2), approve: true };
  await assert.rejects(call('owner-decide', 'anotherAgent', decision), { status: 403 });
  assert.equal((await call('owner-dashboard', owner, { targetUid: actor })).operations.length, 1);
  assert.deepEqual(await call('owner-decide', owner, decision), { balance: 500000 });
  assert.deepEqual(await call('owner-decide', owner, decision), { balance: 500000 });
  assert.equal((await call('owner-dashboard', owner, { targetUid: actor })).operations.length, 0);
});
