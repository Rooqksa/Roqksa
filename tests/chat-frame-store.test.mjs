import assert from 'node:assert/strict';
import test from 'node:test';
import { purchaseChatFrame } from '../cloudflare/chat-frame-store.js';

const int = integerValue => ({ integerValue: String(integerValue) });
const listing = 'chatFrameListings/14';
const purchase = 'chatFramePurchases/alice/frames/14';
const wallet = 'wallets/alice';

function setup(price, balance) {
  const rows = new Map([[listing, {fields: {
    visible: {booleanValue: true}, placement: {stringValue: 'store'}, price: int(price),
  }}]]);
  const db = {
    read: async path => rows.get(path),
    freeCoinCredits: async () => balance,
    write: (path, before, fields) => ({path, before, fields}),
    async commit(writes) {
      for (const {path, before} of writes) {
        assert.equal(rows.get(path) ?? null, before ?? null);
      }
      for (const {path, fields} of writes) rows.set(path, {fields});
    },
  };
  return {rows, db};
}

test('paid purchase debits exactly once, including retries', async () => {
  const {rows, db} = setup(35, 40);
  await purchaseChatFrame('alice', {id: 14, price: 35}, db);
  await purchaseChatFrame('alice', {id: 14, price: 35}, db);
  assert.equal(rows.get(wallet).fields.spaceCoinDelta.integerValue, '-35');
  assert.equal(rows.get(purchase).fields.price.integerValue, '35');
  assert.equal([...rows.keys()].filter(path => path.startsWith('walletLedger/')).length, 1);
});

test('server enforces current price, funds, and visible store placement', async () => {
  const {rows, db} = setup(35, 34);
  await assert.rejects(purchaseChatFrame('alice', {id: 14, price: 0}, db), {status: 409});
  await assert.rejects(purchaseChatFrame('alice', {id: 14, price: 35}, db), {status: 400});
  rows.get(listing).fields.visible.booleanValue = false;
  await assert.rejects(purchaseChatFrame('alice', {id: 14, price: 35}, db), {status: 409});
  assert.equal(rows.has(purchase), false);
  assert.equal(rows.has(wallet), false);
});

test('free claim grants ownership without touching the wallet', async () => {
  const {rows, db} = setup(0, 0);
  await purchaseChatFrame('alice', {id: 14, price: 0}, db);
  assert.equal(rows.get(purchase).fields.price.integerValue, '0');
  assert.equal(rows.has(wallet), false);
});
