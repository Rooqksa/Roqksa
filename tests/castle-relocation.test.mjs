import assert from 'node:assert/strict';
import test from 'node:test';
import {relocateCastle} from '../cloudflare/castle-relocation.js';

const string = stringValue => ({stringValue});
const marker = 'worldCastles/tribe';
const reservation = 'castleRelocationTiles/';
const order = tile => ({tribeId: 'tribe', tile, expectedTile: ''});

test('castle relocation reserves a valid tile and spends each inventory card once', async () => {
  const docs = new Map([
    ['tribes/tribe', {fields: {leaderUid: string('leader')}}],
    ['tribeMemberships/leader', {fields: {tribeId: string('tribe')}}],
    [marker, {fields: {name: string('Castle')}}],
    [reservation + '2-1', {fields: {tribeId: string('other')}}],
  ]);
  let purchased = 0;
  let incoming = [];
  let commits = 0;
  const now = Date.now();
  const db = {
    read: async path => docs.get(path),
    auditQuery: async parent => parent ? [{fields: {
      payload: string(JSON.stringify({exactTp: purchased})),
    }}] : incoming,
    write: (path, previous, fields) => ({path, fields}),
    remove: doc => ({path: doc.path}),
    async commit(writes) {
      commits++;
      for (const {path, fields} of writes) {
        if (fields) docs.set(path, {path, fields: {...docs.get(path)?.fields, ...fields}});
        else docs.delete(path);
      }
    },
  };

  await assert.rejects(relocateCastle('other', order('1-1'), db, now), {status: 403});
  await assert.rejects(relocateCastle('leader', order('6-6'), db, now), {status: 400});
  await assert.rejects(relocateCastle('leader', order('2-1'), db, now), {status: 409});
  await assert.rejects(relocateCastle('leader', order('1-1'), db, now), {status: 409});
  purchased = 1;
  incoming = [{fields: {sentAt: {timestampValue: new Date(now).toISOString()}}}];
  await assert.rejects(relocateCastle('leader', order('1-1'), db, now), {status: 409});
  assert.equal(commits, 0);
  incoming = [];

  await relocateCastle('leader', order('1-1'), db, now);
  await relocateCastle('leader', order('1-1'), db, now);
  assert.equal(commits, 1);
  assert.equal(docs.get(marker).fields.relocationSpent.integerValue, '1');
  const second = { ...order('3-1'), expectedTile: '1-1' };
  await assert.rejects(relocateCastle('leader', second, db, now), {status: 409});

  purchased = 2;
  await assert.rejects(relocateCastle('leader', order('3-1'), db, now), {status: 409});
  await relocateCastle('leader', second, db, now);
  assert.equal(docs.has(reservation + '1-1'), false);
  assert.equal(docs.get(reservation + '3-1').fields.tribeId.stringValue, 'tribe');
  assert.equal(docs.get(marker).fields.relocationSpent.integerValue, '2');
});
