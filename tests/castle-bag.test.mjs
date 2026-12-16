import assert from 'node:assert/strict';
import test from 'node:test';
import {handleCastleBag} from '../cloudflare/castle-bag.js';

const tribeId = 'tribe';
const city = 'tribes/tribe/game/city';
const bag = 'tribes/tribe/castleBags/city';
const int = value => ({integerValue: String(value)});
const str = value => ({stringValue: value});
const map = fields => ({mapValue: {fields}});

function setup() {
  const docs = new Map([
    ['tribes/tribe', {fields: {leaderUid: str('leader')}}],
    ['tribeMemberships/leader', {fields: {tribeId: str(tribeId)}}],
    ['tribeMemberships/member', {fields: {tribeId: str(tribeId)}}],
    [city, {fields: {
      stock: map({food: int(500), wood: int(700), stone: int(0)}),
      levels: map({warehouse: int(1)}),
    }}],
  ]);
  const db = {
    read: async path => docs.get(path) ?? null,
    write: (path, before, fields) => ({path, before, fields}),
    freeCoinCredits: async () => 1000,
    async commit(writes) {
      for (const write of writes) assert.equal(docs.get(write.path) ?? null, write.before);
      for (const {path, before, fields} of writes) {
        docs.set(path, {fields: {...before?.fields, ...fields}});
      }
    },
  };
  const call = (action, fields = {}, uid = 'leader', owner = false) =>
    handleCastleBag(action, uid, {tribeId, secondary: false, ...fields}, db, owner);
  return {call, docs};
}

test('castle resources use the shared wallet and are credited only once on retry', async () => {
  const {call, docs} = setup();
  const order = {id: 'wood_10k', price: 40, revision: 0, requestId: 'order'};
  await assert.rejects(call('state', {}, 'visitor'), {status: 403});
  await assert.rejects(call('buy', order, 'member'), {status: 403});
  await assert.rejects(call('buy', {...order, price: 1}), {status: 409});
  await assert.rejects(call('buy', {...order, id: 'war_horn'}), {status: 409});
  await call('buy', order);
  await call('buy', order);
  assert.equal(docs.get('wallets/leader').fields.spaceCoinDelta.integerValue, '-40');
  assert.deepEqual(JSON.parse(docs.get(bag).fields.owned.stringValue), {wood_10k: 10000});

  const use = {id: 'wood_10k', requestId: 'use'};
  assert.deepEqual(await call('use', use), {ok: true, used: 50});
  assert.deepEqual(await call('use', use), {ok: true, used: 50});
  assert.equal(docs.get(city).fields.stock.mapValue.fields.wood.integerValue, '750');
  assert.deepEqual((await call('state')).owned, {wood_10k: 9950});
  await assert.rejects(call('use', {...use, requestId: 'full'}), {status: 409});
  assert.deepEqual((await call('state')).owned, {wood_10k: 9950});
});

test('owner visibility changes preserve previously bought items', async () => {
  const {call} = setup();
  const order = {id: 'wood_10k', price: 40, revision: 0, requestId: 'order'};
  await call('buy', order);
  const settings = {wood_10k: {price: 50, hidden: true}};
  await assert.rejects(call('configure', {revision: 0, settings}), {status: 403});
  await call('configure', {revision: 0, settings}, 'owner', true);
  const state = await call('state');
  assert.equal(state.catalog.find(item => item.id === order.id).hidden, true);
  assert.equal(state.owned[order.id], 10000);
  assert.equal(state.revision, 1);
  await assert.rejects(call('buy', {...order, revision: 1, price: 50, requestId: 'hidden'}), {status: 409});
  assert.deepEqual(await call('use', {id: order.id, requestId: 'use'}), {ok: true, used: 50});
});
