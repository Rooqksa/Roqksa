import assert from 'node:assert/strict';
import test from 'node:test';
import { advanceDuel, applyDuelInput, createDuel, duelSnapshot, joinAmbush } from '../cloudflare/convoy-duel.js';

function simulate(duel, start, duration) {
  for (let elapsed = 50; elapsed <= duration; elapsed += 50) {
    advanceDuel(duel, start + elapsed, 50);
  }
}

test('ten landed arrows dismount a king who can then move on foot', () => {
  const duel = createDuel(0);
  duel.fighters[1].x = 430;
  for (let shot = 0; shot < 10; shot++) {
    const now = shot * 500;
    applyDuelInput(duel, 0, { kind: 'arrow' }, now);
    simulate(duel, now, 500);
    assert.equal(duel.fighters[1].arrowHits, shot + 1);
    assert.equal(duel.fighters[1].mounted, shot < 9);
  }
  assert.equal(duel.fighters[1].hp, 100);
  applyDuelInput(duel, 1, { kind: 'move', x: 1, y: 0 }, 6000);
  advanceDuel(duel, 6100, 100);
  assert.equal(duel.fighters[1].x, 447.5);
});

test('a king can sidestep a chain before it travels to his position', () => {
  const duel = createDuel(0);
  applyDuelInput(duel, 0, { kind: 'chain' }, 0);
  applyDuelInput(duel, 1, { kind: 'move', x: 0, y: 1 }, 300);
  simulate(duel, 0, 1500);
  assert.equal(duel.fighters[1].hp, 100);
  assert.equal(duel.escort, null);
});

test('a chain starts an escort and a captive cannot steer', () => {
  const duel = createDuel(0);
  duel.fighters[1].x = 425;
  applyDuelInput(duel, 0, { kind: 'chain' }, 0);
  simulate(duel, 0, 500);
  assert.equal(duel.escort.captive, 1);
  assert.equal(duel.result, null);
  applyDuelInput(duel, 1, { kind: 'move', x: 1, y: 0 }, 500);
  assert.equal(duel.fighters[1].dx, 0);
  duel.fighters[0].x = 900;
  duel.fighters[1].x = 850;
  advanceDuel(duel, 550, 50);
  assert.deepEqual(duel.result, { winner: 0, reason: 'capture' });
});

test('a successful ambush frees the captive and reverses the escort', () => {
  const duel = createDuel(0);
  duel.fighters[1].x = 425;
  applyDuelInput(duel, 0, { kind: 'chain' }, 0);
  simulate(duel, 0, 500);
  const rescuer = joinAmbush(duel, 500);
  assert.equal(rescuer, 2);
  assert.equal(joinAmbush(duel, 500), null);
  applyDuelInput(duel, rescuer, { kind: 'chain' }, 500);
  simulate(duel, 500, 500);
  const { escort } = duelSnapshot(duel, 1000);
  assert.deepEqual(escort, { captor: 2, captive: 0, rescuer: null, reversed: true });
  assert.equal(duel.result, null);
  duel.fighters[2].x = 100;
  duel.fighters[0].x = 150;
  advanceDuel(duel, 1050, 50);
  assert.deepEqual(duel.result, { winner: 2, reason: 'capture' });
});

test('a guarded horse does not count a blocked arrow', () => {
  const duel = createDuel(0);
  duel.fighters[1].x = 430;
  applyDuelInput(duel, 1, { kind: 'shield' }, 0);
  applyDuelInput(duel, 0, { kind: 'arrow' }, 0);
  simulate(duel, 0, 500);
  assert.equal(duel.fighters[1].arrowHits, 0);
});
