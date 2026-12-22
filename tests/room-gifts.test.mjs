import test from 'node:test';
import assert from 'node:assert/strict';
import { handleRoomGift } from '../cloudflare/room-gifts.js';
import { roomGiftSymbols } from '../cloudflare/room-gift-symbols.js';

const now = Date.parse('2027-01-01T00:00:00Z');
const doc = (fields) => ({fields});
const str = (stringValue) => ({stringValue});
const bool = (booleanValue) => ({booleanValue});
const fresh = (name) => doc({displayName: str(name), lastSeenAt: {timestampValue: new Date(now - 1000).toISOString()}});
const requestId = 'Ab123456789012345678';
const eventId = 'alice_' + requestId;
const input = {id: 3, roomId: 'room', recipient: 'bob', requestId, price: 40};
function setup() {
  const records = new Map([
    ['rooms/room', doc({active: bool(true), visibility: str('public')})],
    ['rooms/room/participants/alice', fresh('أليس')],
    ['rooms/room/participants/bob', fresh('بوب')],
  ]);
  const db = {
    read: async path => records.get(path),
    readMany: async paths => new Map(paths.map(path => [path, records.get(path)])),
    freeCoinCredits: async () => 100,
    write: (path, previous, fields, timestamp) => ({path, previous, fields, timestamp}),
    async commit(writes) {
      for (const w of writes) assert.equal(records.get(w.path), w.previous ?? undefined);
      for (const {path, previous, fields, timestamp} of writes) {
        const merged = {...previous?.fields, ...fields};
        if (timestamp) merged[timestamp] = {timestampValue: new Date(now).toISOString()};
        records.set(path, doc(merged));
      }
    },
  };
  return {records, db};
}

test('room catalog includes 52 gifts and only the owner configures prices', async () => {
  assert.equal(roomGiftSymbols.length, 52);
  assert.equal(roomGiftSymbols[42], '🥁');
  const {db} = setup();
  await assert.rejects(handleRoomGift('configure', 'alice', {id: 3, price: 40}, db, false, now), {status: 403});
  await assert.rejects(handleRoomGift('send', 'alice', input, db, false, now), {status: 409});
  await handleRoomGift('configure', 'owner', {id: 3, price: 40}, db, true, now);
  await assert.rejects(handleRoomGift('send', 'alice', {...input, price: 5}, db, false, now), {status: 409});
});

test('the two animated gifts use separately configured owner prices', async () => {
  const {db, records} = setup();
  const dragon = {...input, id: 48, price: 40};
  const lips = {...input, id: 49, price: 15, requestId: 'ABCDEFGHIJKLMNOPQRST'};
  await assert.rejects(handleRoomGift('send', 'alice', dragon, db, false, now), {status: 409});
  await assert.rejects(handleRoomGift('configure', 'alice', {id: 48, price: 40}, db, false, now), {status: 403});
  await handleRoomGift('configure', 'owner', {id: 48, price: 40}, db, true, now);
  await handleRoomGift('configure', 'owner', {id: 49, price: 15}, db, true, now);
  await assert.rejects(handleRoomGift('send', 'alice', {...lips, price: 40}, db, false, now), {status: 409});
  await handleRoomGift('send', 'alice', dragon, db, false, now);
  await handleRoomGift('send', 'alice', lips, db, false, now);
  const firstReceipt = records.get('receivedProfileGifts/bob/gifts/' + eventId);
  const secondReceipt = records.get('receivedProfileGifts/bob/gifts/alice_' + lips.requestId);
  assert.equal(firstReceipt.fields.design.integerValue, '48');
  assert.equal(firstReceipt.fields.supporterUid.stringValue, 'alice');
  assert.equal(firstReceipt.fields.supportCoins.integerValue, '40');
  assert.equal(firstReceipt.fields.gift.stringValue, '🐉');
  assert.equal(secondReceipt.fields.design.integerValue, '49');
  assert.equal(secondReceipt.fields.gift.stringValue, '💋');
  assert.equal(records.get('wallets/alice').fields.spaceCoinDelta.integerValue, '-55');
});

test('purchase writes one event and profile receipt and debits only once on retry', async () => {
  const {db, records} = setup();
  await handleRoomGift('configure', 'owner', {id: 3, price: 40}, db, true, now);
  await handleRoomGift('send', 'alice', input, db, false, now);
  await handleRoomGift('send', 'alice', input, db, false, now);
  assert.equal(records.get('wallets/alice').fields.spaceCoinDelta.integerValue, '-40');
  assert.equal(records.get('rooms/room/symbolicGifts/' + eventId).fields.design.integerValue, '3');
  assert.equal(records.get('receivedProfileGifts/bob/gifts/' + eventId).fields.gift.stringValue, '💋');
  assert.equal(records.get('rooms/room/messages/' + eventId).fields.text.stringValue, '💋');
  assert.equal([...records.keys()].filter(path => path.startsWith('walletLedger/')).length, 1);
});

test('room access, fresh participation, kicking and insufficient funds prevent charging', async () => {
  const {db, records} = setup();
  await handleRoomGift('configure', 'owner', {id: 3, price: 200}, db, true, now);
  await assert.rejects(handleRoomGift('send', 'alice', {...input, price: 200}, db, false, now), {status: 409});
  await handleRoomGift('configure', 'owner', {id: 3, price: 40}, db, true, now);
  records.set('rooms/room/moderation/bob', doc({kicked: bool(true)}));
  await assert.rejects(handleRoomGift('send', 'alice', input, db, false, now), {status: 403});
  records.delete('rooms/room/moderation/bob');
  records.set('rooms/room', doc({active: bool(true), visibility: str('private'), hostId: str('alice')}));
  await assert.rejects(handleRoomGift('send', 'alice', input, db, false, now), {status: 403});
  records.set('rooms/room', doc({active: bool(true), visibility: str('public')}));
  records.delete('rooms/room/participants/bob');
  await assert.rejects(handleRoomGift('send', 'alice', input, db, false, now), {status: 403});
  assert.equal(records.has('wallets/alice'), false);
});

test('a group gift debits once, credits each recipient, and plays once in the room', async () => {
  const {db, records} = setup();
  records.set('rooms/room/participants/sara', fresh('سارة'));
  await handleRoomGift('configure', 'owner', {id: 3, price: 40}, db, true, now);
  const group = {...input, recipient: undefined, recipients: ['sara', 'bob']};
  await handleRoomGift('send', 'alice', group, db, false, now);
  await handleRoomGift('send', 'alice', {...group, recipients: ['bob', 'sara']}, db, false, now);
  assert.equal(records.get('wallets/alice').fields.spaceCoinDelta.integerValue, '-80');
  assert.equal(records.get('walletLedger/room-gift-' + eventId).fields.coins.integerValue, '80');
  assert.deepEqual(records.get('rooms/room/symbolicGifts/' + eventId).fields.recipientUids.arrayValue.values,
    [str('bob'), str('sara')]);
  for (const uid of group.recipients) {
    assert.equal(records.get('receivedProfileGifts/' + uid + '/gifts/' + eventId).fields.design.integerValue, '3');
    assert.equal(records.get('receivedProfileGifts/' + uid + '/gifts/' + eventId).fields.supportCoins.integerValue, '40');
  }
  assert.equal([...records.keys()].filter(path => path.includes('/symbolicGifts/')).length, 1);
  await assert.rejects(handleRoomGift('send', 'alice', {...group, recipients: ['bob']}, db, false, now), {status: 409});
});

test('a group with duplicate, absent, or unaffordable recipients produces no partial send', async () => {
  const {db, records} = setup();
  await handleRoomGift('configure', 'owner', {id: 3, price: 60}, db, true, now);
  const group = {...input, recipient: undefined, price: 60};
  await assert.rejects(handleRoomGift('send', 'alice', {...group, recipients: ['bob', 'bob']}, db, false, now), {status: 400});
  await assert.rejects(handleRoomGift('send', 'alice', {...group, recipients: ['bob', 'sara']}, db, false, now), {status: 403});
  records.set('rooms/room/participants/sara', fresh('سارة'));
  await assert.rejects(handleRoomGift('send', 'alice', {...group, recipients: ['bob', 'sara']}, db, false, now), {status: 409});
  assert.equal(records.has('wallets/alice'), false);
  assert.equal(records.has('rooms/room/symbolicGifts/' + eventId), false);
  assert.equal(records.has('receivedProfileGifts/bob/gifts/' + eventId), false);
});

test('free group gifts create receipts without debiting a wallet', async () => {
  const {db, records} = setup();
  records.set('rooms/room/participants/sara', fresh('سارة'));
  await handleRoomGift('configure', 'owner', {id: 3, price: 0}, db, true, now);
  await handleRoomGift('send', 'alice', {...input, price: 0, recipients: ['bob', 'sara']}, db, false, now);
  assert.equal(records.has('wallets/alice'), false);
  assert.equal(records.has('receivedProfileGifts/sara/gifts/' + eventId), true);
});

 test('sample pack gifts cannot be priced before their original is imported', async () => {
   const {db, records} = setup();
   for (const id of [50, 51, 52]) {
     await assert.rejects(handleRoomGift('configure', 'owner', {id, price: 0}, db, true, now), {status: 409});
     records.set('vipEntranceClips/gift' + id, doc({format: str('svga')}));
     await assert.rejects(handleRoomGift('configure', 'alice', {id, price: 0}, db, false, now), {status: 403});
     await handleRoomGift('configure', 'owner', {id, price: 0}, db, true, now);
     assert.equal(records.get('roomGiftListings/' + id).fields.price.integerValue, '0');
   }
 });
