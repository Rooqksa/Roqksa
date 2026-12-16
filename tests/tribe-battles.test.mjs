import assert from 'node:assert/strict';
import test from 'node:test';

import {attackTravelSeconds, resolveTribeBattle, troopGroups} from '../cloudflare/tribe-battles.js';

const txt = value => ({stringValue: value});
const ints = values => ({mapValue: {fields: Object.fromEntries(Object.entries(values)
  .map(([key, value]) => [key, {integerValue: String(value)}]))}});
const asStock = fields => Object.fromEntries(Object.entries(fields.stock.mapValue.fields)
  .map(([key, value]) => [key, Number(value.integerValue)]));
const now = Date.parse('2026-12-01T12:00:00Z');
const sentAt = now - 60000;
const attacker = 'tribes/home/game/city';
const defender = 'tribes/away/game/city';
const mission = 'tribes/home/game/mission';
const fire = 'castleFires/away';
const request = {origin: 'home', sentAt};
function setup(units, defense, stock = {food: 700, wood: 100, stone: 100}) {
  const docs = new Map();
  const set = (path, fields) => docs.set(path, {fields});
  let commits = 0;
  set('tribes/home', {leaderUid: txt('leader')});
  set('tribeMemberships/leader', {tribeId: txt('home')});
  set(attacker, {stock: ints(stock), units: ints(units), levels: ints({warehouse: 1})});
  set(defender, {stock: ints({food: 1000, wood: 1000, stone: 1000}), units: ints(defense), levels: ints({hall: 2})});
  set(mission, {
    mode: txt('attack'), target: txt('away'), state: txt('marching'), units: ints(units),
    sentAt: {timestampValue: new Date(sentAt).toISOString()},
  });
  const db = {
    read: async (path) => docs.get(path),
    write: (path, before, fields, timestamp) => ({path, before, fields, timestamp}),
    async commit(writes) {
      for (const w of writes) assert.equal(docs.get(w.path), w.before);
      for (const w of writes) set(w.path, {
        ...docs.get(w.path)?.fields, ...w.fields,
        ...w.timestamp && {[w.timestamp]: {timestampValue: new Date(now).toISOString()}},
      });
      commits++;
    },
  };
  return {db, docs, commits: () => commits};
}

test('fast cavalry changes travel time, and advanced units map into the existing groups', () => {
  assert.equal(attackTravelSeconds({cavalry: 40}), 40);
  assert.equal(attackTravelSeconds({heavyCavalry: 40}), 50);
  assert.equal(attackTravelSeconds({rams: 40}), 60);
  assert.deepEqual(troopGroups({spearmen: 4, eliteArchers: 5, warElephants: 6, rams: 7}),
    {infantry: 4, archers: 5, cavalry: 6, catapults: 7});
});

test('winning siege transfers the same capped resources once and creates a castle fire', async () => {
  const s = setup({rams: 70, crossbowmen: 25}, {infantry: 5});
  await assert.rejects(resolveTribeBattle('visitor', request, s.db, now), {status: 403});
  await assert.rejects(resolveTribeBattle('leader', request, s.db, now - 1), {status: 409});
  await resolveTribeBattle('leader', request, s.db, now);
  await resolveTribeBattle('leader', request, s.db, now);
  assert.equal(s.commits(), 1);
  assert.deepEqual(asStock(s.docs.get(attacker).fields), {food: 750, wood: 200, stone: 200});
  assert.deepEqual(asStock(s.docs.get(defender).fields), {food: 950, wood: 900, stone: 900});
  assert.equal(s.docs.get(mission).fields.victory.booleanValue, true);
  const fireFields = s.docs.get(fire).fields;
  assert.equal(fireFields.startedAt.timestampValue, new Date(now).toISOString());
  assert.equal(Date.parse(fireFields.visibleAt.timestampValue), now + 5000);
  assert.equal(Date.parse(fireFields.expiresAt.timestampValue), now + 5000 + 3 * 60 * 60 * 1000);
});

test('a successful spear defense against cavalry does not transfer or ignite anything', async () => {
  const s = setup({cavalry: 20}, {spearmen: 20});
  await resolveTribeBattle('leader', request, s.db, now);
  assert.equal(s.docs.get(mission).fields.victory.booleanValue, false);
  assert.equal(s.docs.has(fire), false);
  assert.deepEqual(asStock(s.docs.get(defender).fields), {food: 1000, wood: 1000, stone: 1000});
});


test('arrival uses the shortened march and a timed shield prevents loot and fire', async () => {
  const s = setup({rams: 70, crossbowmen: 25}, {infantry: 5});
  s.docs.get(mission).fields.speedupSeconds = {integerValue: '20'};
  s.docs.set('tribes/away/castleBags/city', {fields: {effects: {mapValue: {fields: {
    shield: ints({start: sentAt, end: now + 1000}),
  }}}}});
  await assert.rejects(resolveTribeBattle('leader', request, s.db, now - 20001), {status: 409});
  await resolveTribeBattle('leader', request, s.db, now - 20000);
  assert.equal(s.docs.get(mission).fields.shielded.booleanValue, true);
  assert.equal(s.docs.has(fire), false);
  assert.deepEqual(asStock(s.docs.get(defender).fields), {food: 1000, wood: 1000, stone: 1000});
});

test('a protected scouting report cannot reveal troops or resources', async () => {
  const s = setup({}, {infantry: 5});
  s.docs.get(mission).fields.mode = txt('scout');
  s.docs.set('tribes/away/castleBags/city', {fields: {effects: {mapValue: {fields: {
    antiScout: ints({start: sentAt, end: now + 1000}),
  }}}}});
  await resolveTribeBattle('leader', request, s.db, now);
  assert.deepEqual(s.docs.get(mission).fields.report.mapValue.fields, {blocked: {booleanValue: true}});
});
