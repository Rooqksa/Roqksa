import assert from 'node:assert/strict';
import {test} from 'node:test';
import {handleJackaroo, moveJackaroo} from '../cloudflare/jackaroo.js';

const empty = () => Array(16).fill(-1);
const card = rank => ({rank, suit: '♠'});
const now = 1000000;

function store() {
  const docs = new Map();
  return {
    docs,
    read: async path => docs.get(path),
    write: (path, previous, fields) => ({path, previous, fields}),
    async commit(writes) {
      for (const write of writes) assert.equal(docs.get(write.path), write.previous);
      for (const {path, fields} of writes) docs.set(path, {fields});
    },
    table: (path = 'jackarooTables/popular') => JSON.parse(docs.get(path).fields.state.stringValue),
  };
}

test('four unique seats deal private hands, with no deck or cards in the public table', async () => {
  const db = store();
  for (let seat = 0; seat < 4; seat++) {
    await handleJackaroo('join', 'p' + seat, {seat}, db, now);
  }
  const publicTable = db.table();
  assert.equal(publicTable.status, 'playing');
  assert.deepEqual(publicTable.players, ['p0', 'p1', 'p2', 'p3']);
  assert.equal(publicTable.deck, undefined);
  assert.equal(publicTable.hands, undefined);
  const cards = new Set();
  for (let seat = 0; seat < 4; seat++) {
    const fields = db.docs.get('jackarooTables/popular/hands/p' + seat).fields;
    const hand = JSON.parse(fields.cards.stringValue);
    assert.equal(fields.id.stringValue, publicTable.id);
    assert.equal(Number(fields.version.integerValue), publicTable.handVersions[seat]);
    assert.equal(hand.length, 4);
    for (const value of hand) cards.add(value.rank + value.suit);
  }
  assert.equal(cards.size, 16);
  const action = {id: publicTable.id, revision: publicTable.revision, card: 0, marble: 4};
  await assert.rejects(handleJackaroo('play', 'p1', action, db, now), {status: 409});
  await assert.rejects(handleJackaroo('leave', 'watcher', action, db, now), {status: 403});
  await assert.rejects(handleJackaroo('timeout', 'p1', action, db, now), {status: 409});
  await handleJackaroo('timeout', 'p1', action, db, publicTable.deadline);
  assert.equal(db.table().turn, 1);
  assert.deepEqual(db.table().handVersions, [2, 1, 1, 1]);
  await assert.rejects(handleJackaroo('timeout', 'p1', action, db, publicTable.deadline), {status: 409});
});

test('room tables require presence and membership for private rooms and deny kicked players', async () => {
  const db = store();
  const room = 'rooms/game-room';
  db.docs.set(room, {fields: {active: {booleanValue: true}, visibility: {stringValue: 'private'}, hostId: {stringValue: 'host'}}});
  db.docs.set(room + '/participants/host', {fields: {lastSeenAt: {timestampValue: new Date(now).toISOString()}}});
  await assert.rejects(handleJackaroo('join', 'outsider', {roomId: 'game-room', seat: 1}, db, now), {status: 403});
  await handleJackaroo('join', 'host', {roomId: 'game-room', seat: 0}, db, now);
  assert.equal(db.table(room + '/jackaroo/live').players[0], 'host');
  db.docs.set(room + '/moderation/host', {fields: {kicked: {booleanValue: true}}});
  await assert.rejects(handleJackaroo('join', 'host', {roomId: 'game-room', seat: 0}, db, now), {status: 403});
});

test('move validation covers entry, opposing captures, allies, safety, swap and split seven', () => {
  const board = empty();
  assert.equal(moveJackaroo(board, 0, card('Q'), {marble: 0}), null);
  assert.equal(moveJackaroo(board, 0, card('A'), {marble: 0})[0], 0);
  board[0] = 23; board[4] = 6;
  assert.equal(moveJackaroo(board, 0, card('2'), {marble: 0})[4], -1);
  board[4] = -1; board[8] = 63;
  assert.equal(moveJackaroo(board, 0, card('2'), {marble: 0}), null);
  board[8] = -1; board[0] = 75; board[1] = 76;
  assert.equal(moveJackaroo(board, 0, card('2'), {marble: 0}), null);
  board[1] = -1;
  assert.equal(moveJackaroo(board, 0, card('2'), {marble: 0})[0], 77);
  board[0] = 20; board[1] = 30; board[4] = 6;
  assert.equal(moveJackaroo(board, 0, card('J'), {marble: 0, other: 4})[0], 25);
  const split = moveJackaroo(board, 0, card('7'), {marble: 0, other: 1, split: 2});
  assert.deepEqual(split.slice(0, 2), [22, 35]);
  assert.equal(moveJackaroo(board, 0, card('7'), {marble: 0, other: 0, split: 2}), null);
});

test('a finished teammate can finish the team after the last marble reaches safety', async () => {
  const db = store();
  for (let seat = 0; seat < 4; seat++) await handleJackaroo('join', String(seat), {seat}, db, now);
  const path = 'jackarooSecrets/popular';
  const secret = db.docs.get(path);
  const match = JSON.parse(secret.fields.state.stringValue);
  match.hands[0] = [card('A')];
  match.marble.splice(0, 4, 76, 77, 78, 79);
  match.marble.splice(8, 4, 75, 77, 78, 79);
  secret.fields.state.stringValue = JSON.stringify(match);
  const action = {id: match.id, revision: match.revision, card: 0, marble: 8};
  await handleJackaroo('play', '0', action, db, now);
  assert.equal(db.table().status, 'finished');
  assert.equal(db.table().winner, 0);
});

test('crazy mode starts on a separate table with one marble out and a special deck', async () => {
  const db = store();
  await handleJackaroo('join', 'classic', {seat: 0}, db, now);
  for (let seat = 0; seat < 4; seat++) {
    await handleJackaroo('join', 'wild-' + seat, {seat, wild: true}, db, now);
  }
  assert.deepEqual(db.table().players, ['classic', null, null, null]);
  const table = db.table('jackarooTables/wild');
  assert.equal(table.wild, true);
  assert.deepEqual(table.marble, [0, -1, -1, -1, 0, -1, -1, -1, 0, -1, -1, -1, 0, -1, -1, -1]);
  const secret = db.table('jackarooSecrets/wild-popular');
  const deck = [...secret.deck, ...secret.hands.flat()];
  assert.ok(deck.some(value => value.rank === 'TURBO'));
  assert.ok(deck.every(value => ['A', '3', '4', '7', '10', 'J', 'K', 'TURBO'].includes(value.rank)));
  assert.equal(db.docs.has('jackarooTables/popular/hands/wild-0'), false);
  assert.equal(db.docs.has('jackarooTables/wild/hands/wild-0'), true);
  await assert.rejects(handleJackaroo('join', 'wild-4', {seat: 0, wild: 'true'}, db, now), {status: 400});
});

test('crazy mode applies tile bonuses, tornado cards, king capture and the shorter safe lane', () => {
  const board = empty();
  board[0] = 5;
  const effect = {};
  assert.equal(moveJackaroo(board, 0, card('A'), {marble: 0}, true, effect)[0], 14);
  assert.equal(effect.tornado, true);
  assert.equal(moveJackaroo(board, 0, card('A'), {marble: 0})[0], 6);
  assert.equal(moveJackaroo(board, 0, card('3'), {marble: 0}, true)[0], 16);
  assert.equal(moveJackaroo(board, 0, card('TURBO'), {marble: 0}, true)[0], 13);
  board[4] = 3; // Absolute cell 16 is crossed by the king.
  assert.equal(moveJackaroo(board, 0, card('K'), {marble: 0}, true)[4], -1);
  board[0] = 51;
  assert.equal(moveJackaroo(board, 0, card('A'), {marble: 0}, true)[0], 52);
  assert.equal(moveJackaroo(board, 0, card('10'), {marble: 0}, true), null);
});
