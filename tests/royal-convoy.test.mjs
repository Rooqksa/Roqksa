import assert from 'node:assert/strict';
import test from 'node:test';
import {
  acceptRoyalSupport, joinRider, newRoyalRaid, royalAction, royalPhase,
  royalPosition, royalSettings, royalStep,
} from '../cloudflare/royal-convoy.js';
import { awardRoyalConvoy } from '../cloudflare/royal-prizes.js';

const start = 17000;
const settings = {name: 'الملك روق', holdSeconds: 15, prizes: [{kind: 'red', quantity: 50}]};

function world() {
  const raid = newRoyalRaid(settings, start);
  const riders = new Map();
  for (const [uid, tribe] of [['red-1', 'red'], ['blue-1','blue'], ['green-1','green']]) {
    riders.set(uid, joinRider({uid, tribe, name: tribe, leader: true}, start));
    raid.captains[tribe] = uid;
  }
  return { raid, riders, escorts: new Map() };
}

test('validates owner-selected title, hold duration and customizable prize', () => {
  assert.deepEqual(royalSettings({...settings, prizes: [{kind:'custom', quantity: 2, label:'وِسام'}]}).prizes,
    [{kind:'custom', quantity:2, label:'وِسام'}]);
  assert.throws(() => royalSettings({...settings, name: '  '}));
  assert.throws(() => royalSettings({...settings, prizes:[{kind:'coins',quantity:-10}]}));
});

test('a shared moving caravan is protected for 2 minutes and expires 20 minutes from launch', () => {
  const w = world(), r = w.raid;
  assert.equal(royalPhase(r, start + 119999), 'protected');
  assert.equal(royalPhase(r, start + 120000), 'open');
  assert.notDeepEqual(royalPosition(r, start), royalPosition(r, start + 120000));
  royalStep(w, start + 1200000, 0);
  assert.equal(r.status, 'expired');
  assert.equal(r.winner, null);
});

test('no combat during protection, defeat lasts three minutes, then rider respawns', () => {
  const w = world();
  const a = w.riders.get('red-1'), b = w.riders.get('blue-1');
  const strike = {kind: 'strike', target: b.id};
  const at = w.raid.unlockAt;
  royalAction(w, a, strike, at - 1);
  assert.equal(b.hp, 100);
  for (let n = 0; n < 5; n++) royalAction(w, a, strike, at + n * 600);
  assert.equal(b.hp, 0);
  assert.equal(b.respawnAt, at + 2400 + 180000);
  royalStep(w, b.respawnAt - 1, 1);
  assert.equal(b.hp, 0);
  royalStep(w, b.respawnAt, 1);
  assert.equal(b.hp, 100);
});

test('contested capture resets; accepted allied support counts as one team', () => {
  const w = world(), r = w.raid, open = r.unlockAt;
  const [red, blue, green] = [...w.riders.values()];
  acceptRoyalSupport(r, green, 'red', 'support', open - 10);
  acceptRoyalSupport(r, red, 'green', 'accept', open - 10);
  Object.assign(red, royalPosition(r, open));
  Object.assign(green, {x:red.x,y:red.y});
  royalStep(w, open, 0);
  assert.equal(r.hold.tribe, 'red');
  Object.assign(blue, royalPosition(r, open + 1000));
  royalStep(w, open + 1000, 0);
  assert.equal(r.hold, null);
  Object.assign(blue, {x: 900, y: 900});
  Object.assign(green, royalPosition(r, open + 2000));
  royalStep(w, open + 2000, 0);
  Object.assign(red, royalPosition(r, open + 17000));
  royalStep(w, open + 17000, 0);
  assert.deepEqual(r.winner, {tribe:'red',uid:'red-1'});
});

test('free-roam combat can capture a weakened enemy after the event', () => {
  const w = world(), [red, blue] = [...w.riders.values()];
  const at = w.raid.endsAt + 1;
  royalStep(w, at, 0);
  for (let n = 0; n < 4; n++) royalAction(w, red, {kind:'strike',target:blue.id}, at + 600 * n);
  royalAction(w, red, {kind: 'capture', target: blue.id}, at + 2400);
  assert.equal(blue.held, true);
  assert.equal(w.escorts.get(red.uid).captive, blue.uid);
});

test('prizes credit tribe stock and leader crystals once and record custom prizes', async () => {
  const docs = new Map([
    ['tribes/red', {fields:{leaderUid:{stringValue:'captain'}}}],
    ['tribes/red/game/city',{fields:{stock:{mapValue:{fields:{food:{integerValue:'12'}}}}}}],
  ]);
  const db = {
    read: async key => docs.get(key),
    write: (path, old, fields) => ({path, old, fields}),
    async commit(writes) {
      for (const write of writes) assert.equal(docs.get(write.path), write.old ?? undefined);
      for (const {path,fields} of writes) docs.set(path,{fields});
    },
  };
  const raid = {...newRoyalRaid(settings, start), winner: {tribe:'red',uid:'fighter'}};
  raid.prizes.push({kind:'food',quantity:100}, {kind:'custom',label:'كأس',quantity:1});
  await awardRoyalConvoy(db, raid);
  await awardRoyalConvoy(db, raid);
  assert.equal(docs.get('tribes/red/game/city').fields.stock.mapValue.fields.food.integerValue, '112');
  assert.equal(JSON.parse(docs.get('kingArmor/captain').fields.payload.stringValue).crystals.red, 50);
  assert.equal(JSON.parse(docs.get('royalConvoyAwards/' + raid.id).fields.custom.stringValue)[0].label, 'كأس');
});
