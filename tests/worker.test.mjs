import test from 'node:test';
import assert from 'node:assert/strict';
import { authorizeRoom } from '../cloudflare/worker.js';

const room = (micMode = 'open', hostId = 'alice', seatCount = 12) => ({
  fields: {
    hostId: { stringValue: hostId },
    micMode: { stringValue: micMode },
    seatCount: { integerValue: String(seatCount) },
    active: { booleanValue: true },
  },
});
const grant = (seatIndex = 8, active = true) => ({
  fields: {
    seatIndex: { integerValue: String(seatIndex) },
    active: { booleanValue: active },
  },
});
const participant = (seatIndex = 2) => ({
  fields: { seatIndex: { integerValue: String(seatIndex) } },
});
function fakeFetch(documents) {
  return async (url, options) => {
    assert.equal(options.headers.authorization, 'Bearer test-token');
    const path = decodeURIComponent(url.split('/documents/')[1]);
    if (documents[ path ] === 'forbidden') {
      return new Response('{}', { status: 403 });
    }
    if (!(path in documents)) {
      return new Response('{}', { status: 404 });
    }
    return new Response(JSON.stringify(documents[path]), { status: 200 });
  };
}

test('open rooms allow any authenticated room reader to publish', async () => {
  const fetchImpl = fakeFetch({
    'rooms/room-open': room('open'),
    'rooms/room-open/participants/bob': participant(2),
  });
  await assert.doesNotReject(
    authorizeRoom('room-open', 'bob', 'test-token', fetchImpl),
  );
});

test('new rooms reject publisher tokens when the member has no claimed seat', async () => {
  const fetchImpl = fakeFetch({ 'rooms/room-open': room('open') });
  await assert.rejects(
    authorizeRoom('room-open', 'bob', 'test-token', fetchImpl),
    /اختر مقعداً متاحاً/,
  );
});

test('approval rooms allow the host to publish without a grant', async () => {
  const fetchImpl = fakeFetch({
    'rooms/room-approval': room('approval', 'alice'),
    'rooms/room-approval/participants/alice': participant(1),
  });
  await assert.doesNotReject(
    authorizeRoom('room-approval', 'alice', 'test-token', fetchImpl),
  );
});

test('approval rooms require an active host-issued grant for other members', async () => {
  const fetchImpl = fakeFetch({
    'rooms/room-approval': room('approval', 'alice'),
    'rooms/room-approval/participants/bob': participant(8),
    'rooms/room-approval/micGrants/bob': grant(8),
  });
  await assert.doesNotReject(
    authorizeRoom('room-approval', 'bob', 'test-token', fetchImpl),
  );
});

test('approval rooms reject missing or inactive grants', async () => {
  const noGrant = fakeFetch({
    'rooms/room-approval': room('approval', 'alice'),
    'rooms/room-approval/participants/bob': participant(8),
  });
  await assert.rejects(
    authorizeRoom('room-approval', 'bob', 'test-token', noGrant),
    /لم يمنحك مضيف الغرفة/,
  );
  const inactiveGrant = fakeFetch({
    'rooms/room-approval': room('approval', 'alice'),
    'rooms/room-approval/participants/bob': participant(8),
    'rooms/room-approval/micGrants/bob': grant(8, false),
  });
  await assert.rejects(
    authorizeRoom('room-approval', 'bob', 'test-token', inactiveGrant),
    /لم يمنحك مضيف الغرفة/,
  );
});

test('approval rooms reject participants outside the configured seat count', async () => {
  const fetchImpl = fakeFetch({
    'rooms/room-approval': room('approval', 'alice', 8),
    'rooms/room-approval/participants/bob': participant(8),
    'rooms/room-approval/micGrants/bob': grant(7),
  });
  await assert.rejects(
    authorizeRoom('room-approval', 'bob', 'test-token', fetchImpl),
    /لم يمنحك مضيف الغرفة/,
  );
});

test('unknown non-legacy rooms are rejected', async () => {
  await assert.rejects(
    authorizeRoom('unknown-room', 'bob', 'test-token', fakeFetch({})),
    /الغرفة غير موجودة/,
  );
});

test('legacy built-in room channels remain compatible', async () => {
  await assert.doesNotReject(
    authorizeRoom('roqksa_room_12345', 'bob', 'test-token', fakeFetch({})),
  );
});
