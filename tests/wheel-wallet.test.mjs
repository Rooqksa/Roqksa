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
    id: 9, winner: 2, name: null, bet: 1000000, won: 4500000,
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
    id: 9, winner: 2, name: 'loser', bet: 500, won: 0,
    leaders: [
      { name: 'first', photo: '', won: 900 },
      { name: 'second', photo: '', won: 750 },
      { name: 'third', photo: '', won: 600 },
    ],
  });
});

test('the cow has weight 8, and payouts over the limit are excluded', async () => {
  const { cabinWeights, drawSpaceWheel } = await import('../cloudflare/space-wheel-draw.js');
  assert.equal(cabinWeights[2], 8);
  const empty = new Array(8).fill(0n);
  assert.equal(drawSpaceWheel(empty, 0n, weight => {
    assert.equal(weight, 110);
    return 24;
  }).winner, 2);
  assert.equal(drawSpaceWheel(empty, 0n, () => 31).winner, 2);
  assert.equal(drawSpaceWheel(empty, 0n, () => 32).winner, 3);
  const bets = [100n, 0n, 0n, 0n, 0n, 0n, 0n, 0n];
  assert.deepEqual(drawSpaceWheel(bets, 0n, () => 0), { winner: 1, reserve: 100n });
  assert.deepEqual(drawSpaceWheel(bets, 39150n, () => 0), { winner: 0, reserve: 35250n });
  assert.deepEqual(drawSpaceWheel(new Array(8).fill(100n), 0n, () => 0), { winner: 1, reserve: 300n });
  assert.deepEqual(drawSpaceWheel([100n, 100n, 100n, 100n, 100n, 100n, 100n, 10000n], 0n, () => 1),
    { winner: 0, reserve: 6700n });
  assert.deepEqual(drawSpaceWheel([21n, 168n, 56n, 168n, 34n, 168n, 84n, 120n], 0n, () => {
    assert.fail('a round over the limit must choose the lowest payout directly');
  }), { winner: 0, reserve: -21n });
});

test('round close seals the exact totals including a concurrently confirmed selection', async () => {
  const { poolStakeWrite, sealSpaceWheelPool } = await import('../cloudflare/space-wheel-pool.js');
  let doc;
  let competingWrite;
  const db = {
    read: async () => doc,
    write: (_path, previous, fields) => ({ previous, fields }),
    async commit([{ previous, fields }]) {
      if (competingWrite) {
        const staged = competingWrite;
        competingWrite = undefined;
        await this.commit([staged]);
      }
      if (previous !== doc) throw Object.assign(new Error('conflict'), { status: 409 });
      doc = { fields: { ...doc?.fields, ...fields } };
    },
  };
  const round = { id: 2, closesAt: 500 };
  await db.commit([await poolStakeWrite(db, round, [['2', 10]])]);
  competingWrite = await poolStakeWrite(db, round, [['2', 15], ['7', 6]]);
  assert.deepEqual(await sealSpaceWheelPool(db, 2, 500, () => 500), ['0', '0', '25', '0', '0', '0', '0', '6']);
  assert.deepEqual(await sealSpaceWheelPool(db, 2, 500, () => 510), ['0', '0', '25', '0', '0', '0', '0', '6']);
  await assert.rejects(poolStakeWrite(db, round, [['2', 10]]), { status: 409 });
});

test('concurrent round completion draws once and carries the reserve forward', async () => {
  const { DatabaseSync } = await import('node:sqlite');
  const { SpaceWheel } = await import('../cloudflare/space-wheel.js');
  const sqlite = new DatabaseSync(':memory:');
  const sql = { exec: (query, ...args) => ({ toArray: () => sqlite.prepare(query).all(...args) }) };
  const storage = { sql: { exec(query, ...args) {
    const statement = sqlite.prepare(query);
    if (statement.columns().length) return { toArray: () => statement.all(...args) };
    statement.run(...args);
    return { toArray: () => [] };
  } }, transactionSync: fn => fn() };
  let calls = 0;
  const wheel = new SpaceWheel({ storage }, { SPACE_WHEEL_POOL: { async seal(id, until) {
    calls++;
    assert.equal(id, 1);
    assert.equal(until, 13000);
    return ['100', '0', '0', '0', '0', '0', '0', '0'];
  } } });
  assert.deepEqual(wheel.settings(), { autoConfirm: false, reserve: '0' });
  assert.deepEqual(wheel.settings({ autoConfirm: true, reserve: '50' }),
    { autoConfirm: true, reserve: '50' });
  await wheel.advance(0);
  const results = await Promise.all([wheel.advance(13000), wheel.advance(13001)]);
  assert.equal(calls, 1);
  assert.equal(results[0].id, 2);
  assert.equal(results[1].winner, results[0].winner);
  assert.notEqual(results[0].winner, 0);
  const next = results[0];
  const sent = [];
  const socket = { deserializeAttachment: () => 'player', send: data => sent.push(JSON.parse(data)) };
  assert.deepEqual(wheel.preview(next.id, next.opens_at - 1), { id: next.id, winner: next.winner });
  assert.equal(wheel.preview(next.id, next.opens_at), null);
  assert.equal(wheel.preview(next.id - 1, next.opens_at - 1), null);
  wheel.send(socket, next, undefined, undefined, next.opens_at - 1);
  wheel.send(socket, next, undefined, undefined, next.opens_at);
  assert.equal(sent[0].winner, null);
  assert.deepEqual(sent[0].history, []);
  assert.equal(sent[1].winner, next.winner);
  assert.deepEqual(sent[1].history, [next.winner]);
  assert.equal(sql.exec('SELECT balance FROM wheel_reserve').toArray()[0].balance, '150');
  assert.deepEqual(wheel.settings({ autoConfirm: false }), { autoConfirm: false, reserve: '150' });
  assert.deepEqual(wheel.settings({ autoConfirm: false, reserve: '0' }),
    { autoConfirm: false, reserve: '0' });
  sqlite.close();
});
