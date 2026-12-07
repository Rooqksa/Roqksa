import assert from 'node:assert/strict';
import test from 'node:test';
import { handleWheelWallet } from '../cloudflare/wheel-wallet.js';

function makeWallet() {
  let now = 200;
  let wallet;
  let version = 0;
  const db = {
    freeCoinCredits: async () => 1000000,
    read: async () => wallet,
    write: (path, previous, fields) => ({ path, previous, fields }),
    async commit([{ path, previous, fields }]) {
      assert.equal(path, 'wallets/member');
      if (previous !== wallet) throw Object.assign(new Error('conflict'), { status: 409 });
      wallet = { fields: { ...wallet?.fields, ...fields }, updateTime: String(++version) };
    },
  };
  const round = async path => path === '/wallet-round'
    ? { id: 9, opensAt: 100, closesAt: 300 }
    : now >= 300 && path === '/wallet-result/9' ? { id: 9, winner: 2 } : null;
  return {
    call: (action, input) => handleWheelWallet(action, 'member', input, db, round, () => now),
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
  wallet.close();
  await assert.rejects(wallet.call('pick', input), { status: 409 });
  const settled = await Promise.all([wallet.call('state'), wallet.call('state'), wallet.call('state')]);
  for (const receipt of settled) {
    assert.equal(receipt.balance, 4500000);
    assert.equal(receipt.reserved, 0);
    assert.equal(receipt.settledRound, 9);
  }
});
