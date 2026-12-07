import assert from 'node:assert/strict';
import test from 'node:test';
import { handleCoinGift } from '../cloudflare/coin-gifts.js';

const owner = 'owner';
const member = 'member001';
const id = '1'.repeat(20);
const another = '2'.repeat(20);
const members = Array.from({ length: 51 }, (_, i) => 'member' + String(i).padStart(3, '0'));

function store() {
  const prefix = 'projects/test/databases/(default)/documents/';
  const records = new Map(members.map(uid => ['users/' + uid, {}]));
  let version = 0;
  return {
    records,
    read: async path => records.get(path),
    memberPage: async (cursor, limit) => members.map(uid => prefix + 'users/' + uid)
      .filter(name => !cursor || name > cursor).slice(0, limit),
    write: (path, before, fields) => ({ path, before, fields }),
    async commit(writes) {
      for (const {path, before} of writes) {
        if ((records.get(path) ?? null) !== (before ?? null)) throw Object.assign(new Error('conflict'), { status: 409 });
      }
      for (const {path, fields} of writes) {
        records.set(path, {
          fields: { ...records.get(path)?.fields, ...fields },
          updateTime: ++version,
        });
      }
    },
  };
}

test('member gift uses the verified ID and is credited only once across retries', async () => {
  const db = store();
  const resolve = async () => member;
  const input = { id, targetUid: member, memberId: '12345678', amount: 1300000 };
  await assert.rejects(handleCoinGift('member', owner, { ...input, targetUid: 'different' }, db, resolve),
    { status: 422 });
  assert.equal((await handleCoinGift('member', owner, input, db, resolve)).delivered, 1);
  assert.equal((await handleCoinGift('member', owner, input, db, resolve)).delivered, 1);
  const credit = db.records.get('coinTopUpOrders/gift_' + id + '_' + member);
  assert.equal(credit.fields.coins.integerValue, '1300000');
  assert.equal(credit.fields.purchaseMode.stringValue, 'ownerGift');
  assert.equal(credit.fields.priceHalalas.integerValue, '0');
  await assert.rejects(handleCoinGift('member', owner, { ...input, amount: 1 }, db, resolve),
    { status: 409 });
});

test('bulk gifting resumes after a page and concurrent calls do not duplicate credits', async () => {
  const db = store();
  const input = { id, amount: 500 };
  await handleCoinGift('all', owner, input, db);
  await assert.rejects(handleCoinGift('all', owner, { id: another, amount: 42 }, db),
    { status: 409 });
  const results = await Promise.all([
    handleCoinGift('continue', owner, { id }, db),
    handleCoinGift('continue', owner, { id }, db),
  ]);
  assert.deepEqual(results.map(result => result.bulk.delivered), [50, 50]);
  const status = await handleCoinGift('status', owner, {}, db);
  assert.deepEqual(status.bulk, { id, amount: 500, delivered: 50, done: false });
  const completed = await handleCoinGift('continue', owner, { id }, db);
  assert.deepEqual(completed.bulk, { id, amount: 500, delivered: 51, done: true });
  assert.equal((await handleCoinGift('continue', owner, { id }, db)).bulk.delivered, 51);
  assert.equal([...db.records.keys()].filter(key => key.startsWith('coinTopUpOrders/')).length, 51);
});
