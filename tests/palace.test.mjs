import assert from 'node:assert/strict';
import test from 'node:test';
import {handlePalace, settlePalaceSite} from '../cloudflare/palace.js';

const int = n => ({integerValue: String(n)});
const str = n => ({stringValue: n});
const map = fields => ({mapValue: {fields}});
const now = Date.parse('2026-12-11T12:00:00Z');
const day = 86400000;

function fixture() {
  const docs = new Map();
  for (const [uid, id, troops] of [['ali', 'red', 30], ['fahad', 'gold', 50], ['nora', 'gold', 0]]) {
    docs.set('tribeMemberships/' + uid, {fields: {tribeId: str(id)}});
    if (!troops) continue;
    docs.set('tribes/' + id, {fields: {
      name: str(id), leaderUid: str(uid),
      memberUids: {arrayValue: {values: (id === 'gold' ? [uid, 'nora'] : [uid]).map(str)}},
    }});
    docs.set('tribes/' + id + '/game/city', {fields: {
      units: map({infantry: int(troops)}),
      levels: map({warehouse: int(1)}),
      stock: map({food: int(700), wood: int(20), stone: int(0)}),
    }});
  }
  const db = {
    read: async path => docs.get(path),
    write: (path, prior, fields) => ({path, prior, fields}),
    increment: (path, gains) => ({path, gains}),
    commit: async writes => {
      for (const write of writes) {
        if (!write.gains) assert.equal(docs.get(write.path) ?? null, write.prior ?? null);
      }
      for (const write of writes) {
        const fields = {...docs.get(write.path)?.fields, ...write.fields};
        for (const [key, value] of Object.entries(write.gains ?? {})) {
          fields[key] = int(Number(fields[key]?.integerValue ?? 0) + value);
        }
        docs.set(write.path, {fields});
      }
    },
  };
  const run = (action, uid, input = {}, time = now) =>
    handlePalace(action, uid, input, db, uid === 'owner', time);
  const state = site => JSON.parse(docs.get('palaceObjectives/' + site).fields.state.stringValue);
  return {run, state, db, docs};
}
const gifts = {coins: 50, food: 100, wood: 0, stone: 0, medal: true};

test('only the owner can configure and only leaders can attack while enabled', async () => {
  const {run, db} = fixture();
  await assert.rejects(run('attack', 'ali', {site: 'palace'}), {status: 403});
  await assert.rejects(run('control', 'ali', {enabled: true}), {status: 403});
  await assert.rejects(run('gifts', 'ali', {gifts}), {status: 403});
  await run('control', 'owner', {enabled: true});
  await assert.rejects(run('attack', 'nora', {site: 'palace'}), {status: 403});
  await run('attack', 'ali', {site: 'palace'});
  await run('control', 'owner', {enabled: false});
  assert.equal(await settlePalaceSite('palace', db, now + day), false);
  await assert.rejects(run('attack', 'ali', {site: 'north'}), {status: 403});
});

test('strongest force wins the palace for three days and receives configured prizes once', async () => {
  const {run, state, db, docs} = fixture();
  await run('gifts', 'owner', {gifts});
  await run('control', 'owner', {enabled: true});
  await run('attack', 'ali', {site: 'palace'});
  await run('attack', 'fahad', {site: 'palace'}, now + 1000);
  const {closesAt} = state('palace');
  assert.equal(await settlePalaceSite('palace', db, now + 90000), false);
  assert.equal(await settlePalaceSite('palace', db, closesAt), true);
  assert.equal(state('palace').owner, 'gold');
  assert.equal(state('palace').heldUntil, closesAt + 3 * day);
  await assert.rejects(run('attack', 'ali', {site: 'palace'}, closesAt + day), {status: 409});
  assert.equal(await settlePalaceSite('palace', db, closesAt + 1), false);
  assert.equal(docs.get('wallets/fahad').fields.spaceCoinDelta.integerValue, '50');
  assert.equal(docs.get('wallets/nora').fields.spaceCoinDelta.integerValue, '50');
  assert.equal(docs.has('wallets/ali'), false);
  assert.equal(docs.get('palaceHonors/nora').fields.medals.integerValue, '1');
  await run('claim', 'fahad', {}, closesAt + 5);
  assert.equal(docs.get('tribes/gold/game/city').fields.stock.mapValue.fields.food.integerValue, '750');
  assert.equal(docs.get('palacePrizeStock/gold').fields.food.integerValue, '50');
  await run('attack', 'ali', {site: 'palace'}, closesAt + 3 * day);
  assert.equal(state('palace').leading.id, 'red');
});

test('each tower is independent, remains occupied for a day and does not award palace gifts', async () => {
  const {run, state, db, docs} = fixture();
  await run('gifts', 'owner', {gifts});
  await run('control', 'owner', {enabled: true});
  await run('attack', 'ali', {site: 'north'});
  await run('attack', 'fahad', {site: 'east'});
  const {closesAt} = state('north');
  await settlePalaceSite('north', db, closesAt);
  await settlePalaceSite('east', db, closesAt);
  assert.deepEqual([state('north').owner, state('east').owner], ['red', 'gold']);
  assert.equal(state('north').heldUntil, closesAt + day);
  assert.equal(docs.has('wallets/ali'), false);
});
