import assert from 'node:assert/strict';
import {test} from 'node:test';
import {handleAlliance} from '../cloudflare/alliances.js';

const str = (stringValue) => ({stringValue});
const integer = (value) => ({integerValue: String(value)});

test('alliance challenge visibility, delegation, private channels and full army result', async () => {
  const documents = new Map();
  function set(path, fields) {
    documents.set(path, {fields});
  }
  for (const [id, leader, members, archers] of [
    ['one', 'leaderA', ['leaderA', 'memberA'], 2_000_000_000],
    ['two', 'leaderB', ['leaderB'], 500],
  ]) {
    set('tribes/' + id, {
      name: str(id),
      leaderUid: str(leader),
      memberUids: {arrayValue: {values: members.map(str)}},
    });
    for (const uid of members) {
      set('tribeMemberships/' + uid, {tribeId: str(id)});
    }
    set('tribes/' + id + '/game/city', {
      units: {mapValue: {fields: {archers: integer(archers), infantry: integer(100)}}},
    });
  }
  const store = {
    async read(path) {return documents.get(path) ?? null;},
    write(path, before, fields) {return {path, before, fields};},
    async commit(writes) {
      for (const write of writes) {
        assert.equal(documents.get(write.path) ?? null, write.before);
      }
      for (const write of writes) set(write.path, write.fields);
    },
  };
  const call = (action, sub, body = {}, owner = false) =>
    handleAlliance(action, {sub}, body, store, owner);
  const challenge = async (action, sub, body) => (await call(action, sub, body)).challenge;

  assert.equal((await call('visibility', 'leaderA')).enabled, false);
  await assert.rejects(call('set-visibility', 'leaderA', {enabled: true}), {status: 403});
  await call('set-visibility', 'owner', {enabled: true}, true);
  await assert.rejects(call('invite', 'memberA', {target: 'two'}), {status: 403});
  const {id} = await challenge('invite', 'leaderA', {target: 'two'});
  assert.equal((await challenge('status', 'leaderB')).incoming, true);
  const sideB = await challenge('accept', 'leaderB', {id});
  const sideA = await challenge('status', 'memberA');
  assert.equal(sideA.side.army.archers, 2_000_000_000);
  assert.notEqual(sideA.channel, sideB.channel);
  await assert.rejects(call('voice', 'leaderB', {
    id, channelName: sideA.channel, role: 'listener',
  }), {status: 403});
  await assert.rejects(call('voice', 'memberA', {
    id, channelName: sideA.channel, role: 'speaker',
  }), {status: 403});
  const rotated = (await challenge('delegate', 'leaderA', {id, uid: 'memberA'})).channel;
  assert.notEqual(rotated, sideA.channel);
  assert.equal((await call('voice', 'memberA', {
    id, channelName: rotated, role: 'speaker',
  })).channel, rotated);
  await assert.rejects(call('full', 'leaderA', {id}), {status: 403});
  await assert.rejects(call('advance', 'leaderA', {id, unit: 'archers'}), {status: 409});
  await call('order', 'memberA', {id, unit: 'archers'});
  assert.deepEqual((await challenge('advance', 'leaderA', {id, unit: 'archers'})).side.sent,
    ['archers']);
  await assert.rejects(call('advance', 'leaderA', {id, unit: 'archers'}), {status: 409});
  await call('set-visibility', 'owner', {enabled: false}, true);
  await assert.rejects(call('full', 'memberA', {id}), {status: 403});
  await call('set-visibility', 'owner', {enabled: true}, true);
  assert.notEqual((await challenge('status', 'memberA')).channel, rotated);
  await call('full', 'memberA', {id});
  assert.equal((await challenge('full', 'leaderB', {id})).outcome, 'loss');
  assert.equal((await challenge('status', 'leaderA')).outcome, 'win');
  assert.equal(documents.get('tribes/one/game/city').fields.units.mapValue.fields.archers.integerValue,
    '2000000000');
  assert.equal(documents.get('tribes/two/game/city').fields.units.mapValue.fields.archers.integerValue,
    '500');
});
