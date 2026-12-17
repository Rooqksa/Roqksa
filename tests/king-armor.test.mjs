import assert from 'node:assert/strict';
import test from 'node:test';
import { convoyArmorRewardWrites, kingArmorAction } from '../cloudflare/king-armor.js';

const hour = 3600000;

function database() {
  const documents = new Map();
  return {
    read: async path => documents.get(path),
    write: (path, previous, fields) => ({ path, previous, fields }),
    async commit(writes) {
      for (const write of writes) {
        assert.equal(documents.get(write.path), write.previous);
        documents.set(write.path, { fields: write.fields });
      }
    },
  };
}

test('six materials per completed hour and only the selected armor group merges', async () => {
  const db = database();
  const run = (action, now, input) => kingArmorAction(db, 'king', action, input, now);
  await run('start-mine', 0);
  await assert.rejects(run('collect', hour - 1));
  assert.equal((await run('collect', hour * 5 + 1000)).crystals.mine, 30);
  const green = await run('merge', hour * 5, { group: 'chest' });
  assert.deepEqual(green.armor, { chest: 'green', headHands: 'white', legsFeet: 'white' });
  assert.equal(green.crystals.mine, 0);
  assert.equal((await run('collect', hour * 12)).crystals.mine, 42);
  const blue = await run('merge', hour * 12, { group: 'chest' });
  assert.equal(blue.armor.chest, 'blue');
  assert.equal(blue.crystals.mine, 2);
});

test('gold chest costs 200, pairs remain unpriced, red costs 500 per group', async () => {
  const db = database();
  await kingArmorAction(db, 'owner', 'configure', { rewardGold: 200, rewardRed: 500 }, 0, true);
  await db.commit(await convoyArmorRewardWrites(db, 'king'));
  const run = (action, now, input) => kingArmorAction(db, 'king', action, input, now);
  await run('start-mine', 0);
  await run('collect', hour * 24);
  for (const group of ['chest', 'headHands']) {
    await run('merge', hour * 24, { group });
    await run('merge', hour * 24, { group });
  }
  await assert.rejects(run('merge', hour * 24, { group: 'headHands' }));
  const gold = await run('merge', hour * 24, { group: 'chest' });
  assert.equal(gold.crystals.gold, 0);
  const red = await run('merge', hour * 24, { group: 'chest' });
  assert.equal(red.armor.chest, 'red');
  assert.equal(red.armor.headHands, 'blue');
  assert.equal(red.crystals.red, 0);
  assert.equal(red.costs.red.red, 500);
});
