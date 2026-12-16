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
    remove: doc => ({path: doc.name, before: doc, remove: true}),
    write: (path, before, fields) => ({path, before, fields}),
    freeCoinCredits: async () => 1000,
    async commit(writes) {
      for (const write of writes) assert.equal(docs.get(write.path) ?? null, write.before);
      for (const {path, before, fields, remove} of writes) {
        if (remove) docs.delete(path);
        else docs.set(path, {name: path, fields: {...before?.fields, ...fields}});
      }
    },
  };
  const call = (action, fields = {}, uid = 'leader', owner = false, now) =>
    handleCastleBag(action, uid, {tribeId, secondary: false, ...fields}, db, owner, now);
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


test('copper redemptions and shield activation are real effects and idempotent', async () => {
  const {call, docs} = setup();
  const now = Date.parse('2026-12-16T12:00:00Z');
  await call('buy', {id: 'copper_10', price: 100, revision: 0, requestId: 'buy-copper'});
  const copper = {id: 'copper_10', requestId: 'use-copper'};
  await call('use', copper);
  await call('use', copper);
  assert.equal((await call('state')).copper, 10);
  await call('buy', {id: 'shield_8h', price: 500, revision: 0, requestId: 'buy-shield'});
  const shield = {id: 'shield_8h', requestId: 'use-shield'};
  await call('use', shield, 'leader', false, now);
  assert.equal((await call('state', {}, 'leader', false, now)).effects.shield, now + 8 * 3600000);
  assert.deepEqual((await call('state', {}, 'leader', false, now + 8 * 3600000)).effects, {});
  assert.equal(docs.get('wallets/leader').fields.spaceCoinDelta.integerValue, '-600');
});

test('custom item copies have fixed effects and stay usable when hidden', async () => {
  const {call} = setup();
  const id = 'custom-wood';
  const settings = {[id]: {name: 'خشب خاص', template: 'wood_10k', price: 1, hidden: false}};
  await call('configure', {revision: 0, settings}, 'owner', true);
  await assert.rejects(call('configure', {
    revision: 1, settings: {[id]: {...settings[id], template: 'wheat_10k'}},
  }, 'owner', true), {status: 400});
  await call('buy', {id, price: 1, revision: 1, requestId: 'buy-custom'});
  await call('configure', {revision: 1, settings: {}}, 'owner', true);
  const state = await call('state');
  assert.equal(state.catalog.find(item => item.id === id).hidden, true);
  assert.equal(state.owned[id], 10000);
  assert.equal((await call('use', {id, requestId: 'use-custom'})).used, 50);
});

test('same-march speed changes and recall update the shared map', async () => {
  const {call, docs} = setup();
  const now = Date.parse('2026-12-16T12:00:05Z');
  const fields = {sentAt: {timestampValue: new Date(now - 5000).toISOString()},
    mode: str('attack'), target: str('remote'), state: str('marching'), units: map({infantry: int(1)})};
  docs.set('tribes/tribe/game/mission', {fields});
  docs.set('worldMarches/tribe', {name: 'worldMarches/tribe', fields});
  await call('buy', {id: 'march_speed', price: 600, revision: 0, requestId: 'buy-speed'});
  await call('buy', {id: 'adv_recall', price: 400, revision: 0, requestId: 'buy-recall'});
  await call('use', {id: 'march_speed', requestId: 'use-speed'}, 'leader', false, now);
  assert.equal(docs.get('worldMarches/tribe').fields.speedupSeconds.integerValue, '10');
  await call('use', {id: 'adv_recall', requestId: 'use-recall'}, 'leader', false, now + 1000);
  assert.equal(docs.get('tribes/tribe/game/mission').fields.recalled.booleanValue, true);
  assert.equal(docs.has('worldMarches/tribe'), false);
});
