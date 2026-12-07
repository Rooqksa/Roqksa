import test from 'node:test';
import assert from 'node:assert/strict';
import { activateProfilePhotoSubscription } from '../cloudflare/profile-photo-subscription.js';

function database({paid = true, expiresAt, credits = 120, delta = -10} = {}) {
  const commits = [];
  const docs = {
    'appConfig/profilePhotos': {fields: {
      mode: {stringValue: paid ? 'subscription' : 'free'},
      price: {integerValue: '100'},
    }},
    'wallets/alice': {fields: {spaceCoinDelta: {integerValue: String(delta)}}},
    ...(expiresAt && {'profilePhotoSubscriptions/alice': {
      fields: {expiresAt: {timestampValue: expiresAt}},
    }}),
  };
  return {
    commits,
    read: async (path) => docs[path] ?? null,
    freeCoinCredits: async () => credits,
    write: (path, previous, fields) => ({path, previous, fields}),
    commit: async (writes) => commits.push(writes),
  };
}

test('photo subscriptions debit the existing wallet and activate in the same commit', async () => {
  const db = database();
  const now = Date.UTC(2026, 11, 7);
  const result = await activateProfilePhotoSubscription('alice', {price: 100}, db, now);
  assert.equal(result.expiresAt, new Date(now + 30 * 86400000).toISOString());
  assert.equal(db.commits.length, 1);
  const [wallet, subscription, ledger] = db.commits[0];
  assert.equal(wallet.fields.spaceCoinDelta.integerValue, '-110');
  assert.equal(subscription.fields.expiresAt.timestampValue, result.expiresAt);
  assert.equal(ledger.fields.coins.integerValue, '100');
});

test('refuses stale prices, insufficient funds and free-mode charges', async () => {
  for (const [db, price, status] of [
    [database(), 1, 409],
    [database({credits: 99}), 100, 400],
    [database({paid: false}), 100, 409],
  ]) {
    await assert.rejects(activateProfilePhotoSubscription('alice', {price}, db), {status});
    assert.equal(db.commits.length, 0);
  }
});

test('an active subscription can be retried without a second charge', async () => {
  const expiresAt = '2027-01-06T00:00:00.000Z';
  const db = database({expiresAt, credits: 0});
  assert.deepEqual(await activateProfilePhotoSubscription(
    'alice', {price: 100}, db, Date.UTC(2026, 11, 7),
  ), {expiresAt});
  assert.equal(db.commits.length, 0);
});
