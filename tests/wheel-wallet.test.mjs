import assert from 'node:assert/strict';
import test from 'node:test';
import { handleWheelWallet } from '../cloudflare/wheel-wallet.js';

function makeWallet() {
  let now = 200;
  let version = 0;
  const wallets = new Map();
  const entries = new Map();
  const db = {
    freeCoinCredits: async () => 1000000,
    read: async path => wallets.get(path) ?? entries.get(path),
    readMany: async paths => new Map(paths.filter(path => !path.endsWith('/member'))
      .map(path => [path, { fields: { displayName: { stringValue: path.split('/').at(-1) } } }])),
    async auditQuery(parent, query) {
      assert.equal(parent, 'spaceWheelEntries/9');
      assert.equal(query.limit, 3);
      const field = query.orderBy[0].field.fieldPath;
      return [...entries.values()]
        .filter(entry => Number(entry.fields[field]?.integerValue) > 0)
        .sort((a, b) => Number(b.fields[field].integerValue) - Number(a.fields[field].integerValue))
        .slice(0, 3);
    },
    write: (path, previous, fields) => ({ path, previous, fields }),
    async commit([{ path, previous, fields }, entry]) {
      assert.match(path, /^wallets\//);
      if (previous !== wallets.get(path)) throw Object.assign(new Error('conflict'), { status: 409 });
      wallets.set(path, { fields: { ...previous?.fields, ...fields }, updateTime: String(++version) });
      if (entry) entries.set(entry.path, { name: entry.path, fields: entry.fields });
    },
  };
  const round = async path => path === '/wallet-round'
    ? { id: 9, opensAt: 100, closesAt: 300 }
    : now >= 300 && path === '/wallet-result/9' ? { id: 9, winner: 2 } : null;
  return {
    call: (action, input, uid = 'member') => handleWheelWallet(action, uid, input, db, round, () => now),
    close: () => { now = 300; },
  };
}

test('full free wallet balance can be split, debited once, and settled once', async () => {
  const wallet = makeWallet();
  const picks = { 0: 400000, 2: 300000, 4: 200000, 6: 100000 };
  const input = { id: 9, picks };
  assert.equal((await wallet.call('state')).balance, 1000000);
  await assert.rejects(wallet.call('pick', { id: 9, picks: { ...picks, 0: 400001 } }), { status: 400 });
  await assert.rejects(wallet.call('pick', { id: 9, picks: { ...picks, 1: 1 } }), { status: 400 });
  const result = await Promise.all([wallet.call('pick', input), wallet.call('pick', input)]);
  for (const receipt of result) assert.equal(receipt.balance, 0);
  await assert.rejects(wallet.call('result', { id: 9 }), { status: 404 });
  wallet.close();
  await assert.rejects(wallet.call('pick', input), { status: 409 });
  const settled = await Promise.all([wallet.call('state'), wallet.call('state'), wallet.call('state')]);
  for (const receipt of settled) {
    assert.equal(receipt.balance, 4500000);
    assert.equal(receipt.reserved, 0);
    assert.equal(receipt.settledRound, 9);
  }
  assert.deepEqual(await wallet.call('result', { id: 9 }), {
    id: 9, winner: 2, bet: 1000000, won: 4500000,
    leaders: [{ name: 'عضو', photo: '', won: 4500000 }],
  });
});

test('leaderboard returns the three actual winning stakes even before winners open their wallets', async () => {
  const wheel = makeWallet();
  const picks = [
    ['fourth', {2: 30}],
    ['second', {2: 50}],
    ['first', {2: 60}],
    ['third', {2: 40}],
    ['loser', {1: 500}],
  ];
  await Promise.all(picks.map(([uid, selections]) =>
    wheel.call('pick', { id: 9, picks: selections }, uid)));
  wheel.close();
  assert.deepEqual(await wheel.call('result', { id: 9 }, 'loser'), {
    id: 9, winner: 2, bet: 500, won: 0,
    leaders: [
      { name: 'first', photo: '', won: 900 },
      { name: 'second', photo: '', won: 750 },
      { name: 'third', photo: '', won: 600 },
    ],
  });
});
