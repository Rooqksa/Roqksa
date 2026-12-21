import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, sign } from 'node:crypto';
import worker, { authorizeRoom } from '../cloudflare/worker.js';
import spaceWheel from '../cloudflare/space-wheel.js';

test('space wheel forwards upgrades from the official Pages origin', async () => {
  let forwarded = 0;
  const env = { SPACE_WHEEL: { getByName(name) {
    assert.equal(name, 'global');
    return { fetch() { forwarded++; return new Response(null, { status: 204 }); } };
  } } };
  const request = (origin) => new Request('https://wheel.example/rounds', {
    headers: { Origin: origin, Upgrade: 'websocket' },
  });
  assert.equal((await spaceWheel.fetch(request('https://rooqksa.pages.dev'), env)).status, 204);
  assert.equal((await spaceWheel.fetch(request('https://rooqksa.github.io'), env)).status, 204);
  assert.equal((await spaceWheel.fetch(request('https://unrelated.example'), env)).status, 403);
  assert.equal(forwarded, 2);
});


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

test('an audience member can listen without a seat or mic grant', async () => {
  const fetchImpl = fakeFetch({
    'rooms/room-approval': room('approval'),
    'rooms/room-approval/moderation/bob': { fields: { muted: { booleanValue: true } } },
  });
  await assert.doesNotReject(
    authorizeRoom('room-approval', 'bob', 'test-token', fetchImpl, 'listener'),
  );
  await assert.rejects(authorizeRoom('room-approval', 'bob', 'test-token', fetchImpl), /المايك مكتوم/);
});

test('private, inactive and moderated-out rooms still deny listeners', async () => {
  const inactive = room();
  inactive.fields.active.booleanValue = false;
  for (const [documents, reason] of [
    [{ 'rooms/room-open': 'forbidden' }, /لا تملك صلاحية/],
    [{ 'rooms/room-open': inactive }, /غير نشطة/],
    [{
      'rooms/room-open': room(),
      'rooms/room-open/moderation/bob': { fields: { kicked: { booleanValue: true } } },
    }, /لا تملك صلاحية/],
  ]) {
    await assert.rejects(
      authorizeRoom('room-open', 'bob', 'test-token', fakeFetch(documents), 'listener'),
      reason,
    );
  }
});

test('room audio capability can be checked without account credentials', async () => {
  const response = await worker.fetch(new Request('https://worker.test/rtc/capabilities'), {});
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { listenerTokens: true, accountBans: true });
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

test('approval rooms reject grants outside the configured seat count', async () => {
  const fetchImpl = fakeFetch({
    'rooms/room-approval': room('approval', 'alice', 8),
    'rooms/room-approval/participants/bob': participant(7),
    'rooms/room-approval/micGrants/bob': grant(8),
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

test('signed-in members without profile documents get a stable public ID', async (t) => {
  const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const now = Math.floor(Date.now() / 1000);
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  const jwt = [
    encode({ alg: 'RS256', kid: 'member-test' }),
    encode({ sub: 'legacy-member', name: 'Legacy member', aud: 'roqksa',
      iss: 'https://securetoken.google.com/roqksa', iat: now, exp: now + 600 }),
  ].join('.');
  const token = jwt + '.' + sign('RSA-SHA256', Buffer.from(jwt), privateKey).toString('base64url');
  const documents = new Map();
  const fetchMock = t.mock.method(globalThis, 'fetch', async (url, options) => {
    if (url.includes('/jwk/')) {
      return Response.json({ keys: [{ ...publicKey.export({ format: 'jwk' }), kid: 'member-test' }] });
    }
    if (url === 'https://oauth2.googleapis.com/token') {
      return Response.json({ access_token: 'test-firestore-token' });
    }
    if (url.endsWith('/accountBans/legacy-member')) {
      assert.equal(options.headers.authorization, 'Bearer ' + token);
      const ban = documents.get('accountBans/legacy-member');
      return ban ? Response.json(ban) : new Response(null, { status: 404 });
    }

    assert.equal(options.headers.authorization, 'Bearer test-firestore-token');
    if (url.endsWith('/documents:commit')) {
      assert.equal(documents.size, 0, 'a retry must reuse the existing ID');
      const { writes } = JSON.parse(options.body);
      assert.equal(writes.length, 3);
      for (const { update, currentDocument } of writes) {
        assert.deepEqual(currentDocument, { exists: false });
        documents.set(update.name.split('/documents/')[1], { ...update, updateTime: 'saved' });
      }
      return Response.json({});
    }

    const document = documents.get(url.split('/documents/')[1]);
    return document ? Response.json(document) : new Response(null, { status: 404 });
  });
  const env = {
    FIRESTORE_CLIENT_EMAIL: 'worker@example.invalid',
    FIRESTORE_PRIVATE_KEY: privateKey.export({ type: 'pkcs8', format: 'pem' }),
  };
  const ensure = (secret = env.FIRESTORE_PRIVATE_KEY) => worker.fetch(new Request('https://worker.invalid/member-id/ensure', {
    method: 'POST', headers: { authorization: 'Bearer ' + token }, body: '{}',
  }), { ...env, FIRESTORE_PRIVATE_KEY: secret });

  const invalid = await ensure('invalid-key-test-marker');
  assert.equal(invalid.status, 503);
  assert.deepEqual(await invalid.json(), { error: 'صيغة مفتاح خادم Firestore غير صالحة.' });
  assert.equal(documents.size, 0);

  const response = await ensure();
  assert.equal(response.status, 200);
  const { memberId } = await response.json();
  assert.match(memberId, /^[1-9][0-9]{7}$/);
  assert.equal(documents.get('memberIds/' + memberId).fields.uid.stringValue, 'legacy-member');
  assert.equal(documents.get('users/legacy-member').fields.memberId.stringValue, memberId);
  const profile = documents.get('publicProfiles/legacy-member').fields;
  assert.equal(profile.memberId.stringValue, memberId);
  assert.equal(profile.displayName.stringValue, 'Legacy member');

  const pem = env.FIRESTORE_PRIVATE_KEY;
  for (const secret of [pem.replace(/\n/g, '\\n'), JSON.stringify(pem), JSON.stringify({ private_key: pem })]) {
    const retry = await ensure(secret);
    assert.equal(retry.status, 200);
    assert.deepEqual(await retry.json(), { memberId });
  }
  assert.equal(fetchMock.mock.calls.filter(({ arguments: [url] }) => url.endsWith(':commit')).length, 1);
  documents.set('accountBans/legacy-member', { fields: {} });
  const banned = await ensure();
  assert.equal(banned.status, 403);
  assert.deepEqual(await banned.json(), { error: 'هذا الحساب موقوف من روقكسا.' });
});

test('friend request lists use the authenticated member and optionally include history', async (t) => {
  const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const now = Math.floor(Date.now() / 1000);
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  const jwt = [
    encode({ alg: 'RS256', kid: 'friend-list-test' }),
    encode({ sub: 'member', aud: 'roqksa',
      iss: 'https://securetoken.google.com/roqksa', iat: now, exp: now + 600 }),
  ].join('.');
  const token = jwt + '.' + sign('RSA-SHA256', Buffer.from(jwt), privateKey).toString('base64url');
  const env = {
    FIRESTORE_CLIENT_EMAIL: 'worker@example.invalid',
    FIRESTORE_PRIVATE_KEY: privateKey.export({ type: 'pkcs8', format: 'pem' }),
  };
  const row = (senderUid, recipientUid, status = 'pending', updatedAt = '2026-12-01T10:00:00Z') => ({
    document: {
      name: `projects/roqksa/databases/(default)/documents/friendRequests/${senderUid}_${recipientUid}`,
      fields: {
        senderUid: { stringValue: senderUid },
        recipientUid: { stringValue: recipientUid },
        status: { stringValue: status },
        updatedAt: { timestampValue: updatedAt },
      },
    },
  });
  const queried = new Set();
  t.mock.method(globalThis, 'fetch', async (url, options) => {
    if (url.includes('/jwk/')) {
      return Response.json({ keys: [{ ...publicKey.export({ format: 'jwk' }), kid: 'friend-list-test' }] });
    }
    if (url === 'https://oauth2.googleapis.com/token') {
      return Response.json({ access_token: 'friend-list-firestore-token' });
    }
    if (url.endsWith('/accountBans/member')) {
      assert.equal(options.headers.authorization, 'Bearer ' + token);
      return new Response(null, { status: 404 });
    }
    assert.match(url, /\/documents:runQuery$/);
    assert.equal(options.headers.authorization, 'Bearer friend-list-firestore-token');
    const { structuredQuery } = JSON.parse(options.body);
    assert.deepEqual(structuredQuery.from, [{ collectionId: 'friendRequests' }]);
    const { field, op, value } = structuredQuery.where.fieldFilter;
    assert.equal(op, 'EQUAL');
    assert.deepEqual(value, { stringValue: 'member' });
    queried.add(field.fieldPath);

    if (field.fieldPath === 'recipientUid') {
      return Response.json([
        row('sender', 'member'),
        row('newer-sender', 'member', 'pending', '2026-12-01T11:00:00Z'),
        row('handled', 'member', 'accepted'),
        row('sender', 'outsider'),
        { readTime: '2026-12-01T12:00:00Z' },
      ]);
    }
    assert.equal(field.fieldPath, 'senderUid');
    return Response.json([row('member', 'recipient'), row('outsider', 'recipient')]);
  });

  const request = (headers = {}, includeHistory = false) => new Request('https://worker.invalid/friends/requests', {
    method: 'POST', headers, body: JSON.stringify({ uid: 'outsider', includeHistory }),
  });
  assert.equal((await worker.fetch(request(), env)).status, 401);
  assert.equal(queried.size, 0);
  const response = await worker.fetch(request({ authorization: 'Bearer ' + token }), env);
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), {
    incoming: [
      { id: 'newer-sender_member', uid: 'newer-sender' },
      { id: 'sender_member', uid: 'sender' },
    ],
    outgoing: [{ id: 'member_recipient', uid: 'recipient' }],
  });
  assert.deepEqual(queried, new Set(['recipientUid', 'senderUid']));
  const history = await worker.fetch(request({ authorization: 'Bearer ' + token }, true), env);
  assert.equal(history.status, 200);
  const records = await history.json();
  assert.deepEqual(records.incoming.map(({uid}) => uid).sort(),
    ['handled', 'newer-sender', 'sender']);
  assert.deepEqual(records.outgoing.map(({uid}) => uid), ['recipient']);
  assert.deepEqual(records.incoming.find(({uid}) => uid === 'handled'), {
    id: 'handled_member', uid: 'handled', status: 'accepted',
    updatedAt: '2026-12-01T10:00:00Z', createdAt: '2026-12-01T10:00:00Z',
  });
});

test('tribe membership appears on profiles only after leader approval', async () => {
  const { handleTribe } = await import('../cloudflare/tribes.js');
  const docs = new Map();
  let revision = 0;
  const store = {
    read: async (path) => docs.get(path) ?? null,
    write: (path, previous, fields) => ({path, previous, fields}),
    remove: (doc) => ({path: doc.path, previous: doc}),
    async commit(writes) {
      for (const {path, previous} of writes) {
        assert.equal(docs.get(path)?.updateTime ?? null, previous?.updateTime ?? null);
      }
      for (const {path, fields} of writes) {
        if (!fields) {
          docs.delete(path);
          continue;
        }
        docs.set(path, {path, updateTime: ++revision, fields: {...docs.get(path)?.fields, ...fields}});
      }
    },
  };
  const call = (action, sub, body = {}) => handleTribe(action, {sub}, body, store);
  await call('create', 'leader', {name: 'روّاد روقكسا'});
  await assert.rejects(call('create', 'leader', {name: 'ثانية'}), {status: 409});
  const {tribe} = await call('profile', 'visitor', {uid: 'leader'});
  assert.equal(tribe.name, 'روّاد روقكسا');
  assert.equal(tribe.level, 1);
  assert.deepEqual(tribe.memberUids, []);

  await call('join', 'visitor', {id: tribe.id});
  await call('join', 'visitor', {id: tribe.id});
  assert.deepEqual((await call('details', 'leader', {id: tribe.id})).applicants, ['visitor']);
  assert.deepEqual((await call('details', 'viewer', {id: tribe.id})).applicants, []);
  assert.equal((await call('profile', 'viewer', {uid: 'visitor'})).tribe, null);
  await assert.rejects(call('decide', 'visitor', {id: tribe.id, uid: 'visitor', accept: true}), {status: 403});

  await call('decide', 'leader', {id: tribe.id, uid: 'visitor', accept: true});
  assert.equal((await call('profile', 'viewer', {uid: 'visitor'})).tribe.id, tribe.id);
  assert.deepEqual((await call('details', 'viewer', {id: tribe.id})).tribe.memberUids, ['leader', 'visitor']);
  await assert.rejects(call('leave', 'leader', {id: tribe.id}), {status: 409});
  await call('leave', 'visitor', {id: tribe.id});
  assert.equal((await call('profile', 'viewer', {uid: 'visitor'})).tribe, null);
});

test('farm wheel records one pick, one result and one debit on retry', async () => {
  const { handleFarmWheel } = await import('../cloudflare/farm-wheel.js');
  const documents = new Map();
  const store = {
    name: path => path,
    read: async path => documents.get(path),
    commit: async writes => {
      for (const { update, transform } of writes) {
        if (update) documents.set(update.name, { ...update, updateTime: 'test-revision' });
        if (transform) {
          const picks = documents.get(transform.document)?.fields.picks.integerValue ?? '0';
          documents.set(transform.document, {
            fields: { picks: { integerValue: String(Number(picks) + 1) } },
          });
        }
      }
    },
  };
  const user = { sub: 'member' };
  const initial = await handleFarmWheel('state', user, {}, store, false);
  const input = {
    choice: 'gazelle', amount: 500, revision: initial.revision,
    requestId: 'abcdef0123456789abcdef01',
  };
  const spin = await handleFarmWheel('spin', user, input, store, false);
  assert.deepEqual(spin.history, [spin.result]);
  assert.equal(spin.balance, initial.balance - 500 + spin.won);
  assert.equal(spin.won, spin.result === 'gazelle' ? 1500 : 0);
  assert.deepEqual(await handleFarmWheel('spin', user, input, store, false), spin);
  await assert.rejects(handleFarmWheel('admin', user, {}, store, false), { status: 403 });
  await assert.rejects(handleFarmWheel('settings', user, {}, store, false), { status: 403 });
  const admin = await handleFarmWheel('admin', user, {}, store, true);
  assert.deepEqual(admin.totals[0], { choice: 'gazelle', picks: 1 });

  await handleFarmWheel('settings', user, {
    enabled: false, multiplier: 2, revision: admin.revision,
  }, store, true);
  const updated = await handleFarmWheel('state', user, {}, store, false);
  assert.equal(updated.multiplier, 2);
  await assert.rejects(handleFarmWheel('spin', user, {
    ...input, revision: updated.revision, requestId: 'fedcba9876543210abcdef01',
  }, store, false), { status: 409 });
});

test('shared farm rounds settle once, respect the published pool and authorize monitoring', async () => {
  const { handleFarmRounds } = await import('../cloudflare/farm-rounds.js');
  const docs = new Map();
  const text = stringValue => ({ stringValue });
  let revision = 0;
  let now = 1000009;
  const db = {
    name: path => path,
    read: async path => docs.get(path),
    roundEntries: async () => [],
    async commit(writes) {
      for (const { update, currentDocument } of writes) {
        if (!update) continue;
        const doc = docs.get(update.name);
        if (currentDocument.exists === false ? doc : doc?.updateTime !== currentDocument.updateTime) {
          throw Object.assign(new Error('conflict'), { status: 409 });
        }
      }
      for (const { update, transform } of writes) {
        if (update) {
          docs.set(update.name, {
            fields: { ...docs.get(update.name)?.fields, ...update.fields },
            updateTime: String(++revision),
          });
        }
        if (transform) {
          const doc = docs.get(transform.document) || { fields: {} };
          for (const { fieldPath, increment } of transform.fieldTransforms) {
            doc.fields[fieldPath] = { integerValue: String(
              Number(doc.fields[fieldPath]?.integerValue || 0) + Number(increment.integerValue),
            ) };
          }
          docs.set(transform.document, doc);
        }
      }
    },
  };
  const player = { sub: 'alice' };
  const other = { sub: 'bob' };
  const viewer = { sub: 'moderator' };
  const call = (action, user, input = {}, owner = false) =>
    handleFarmRounds(action, user, input, db, owner, () => now);

  const first = await call('round-state', player);
  const otherState = await call('round-state', other);
  assert.equal(first.id, otherState.id);
  assert.equal(first.previousResult, '');
  assert.equal(first.remainingMs, 9991);
  await assert.rejects(call('round-admin', other), { status: 403 });
  await assert.rejects(call('round-select', player, {
    id: first.id, amount: 10, choices: first.choices.slice(0, 5),
  }), { status: 400 });
  const selected = { id: first.id, amount: 500, choices: ['tomato', 'lion'] };
  const accepted = await call('round-select', player, selected);
  assert.equal(accepted.balance, 99000);
  assert.equal((await call('round-select', player, selected)).balance, accepted.balance);
  const before = await call('round-state', other);
  assert.equal(before.totals.find(item => item.choice === 'tomato').points, 500);
  assert.ok(['lion', 'tomato'].includes(before.hot));

  docs.set('memberIds/12345678', { fields: { uid: text(viewer.sub) } });
  const settings = { enabled: true, pool: ['carrot', 'shark'], cap: 5, monitorId: '12345678', revision: '' };
  await call('round-settings', player, settings, true);
  assert.deepEqual((await call('round-state', player)).choices, first.choices);
  assert.equal((await call('round-admin', viewer)).owner, false);
  await assert.rejects(call('round-settings', viewer, settings), { status: 403 });

  now = 1010010;
  const [settled, observed] = await Promise.all([
    call('round-state', player), call('round-state', other),
  ]);
  assert.equal(settled.previousResult, observed.previousResult);
  assert.deepEqual(settled.choices, settings.pool);
  assert.equal(settled.balance, accepted.balance + settled.won);
  assert.equal((await call('round-state', player)).balance, settled.balance);
  await assert.rejects(call('round-select', player, selected), { status: 409 });
  await assert.rejects(call('round-select', player, {
    id: settled.id, amount: 10, choices: ['tomato'],
  }), { status: 400 });
});

test('coin gifts use the verified owner role and respect an explicit owner UID', async (t) => {
  const { publicKey, privateKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
  const now = Math.floor(Date.now() / 1000);
  const kid = 'coin-gift-owner-test';
  const encode = value => Buffer.from(JSON.stringify(value)).toString('base64url');
  const tokenFor = (sub, roqksaOwner) => {
    const data = [
      encode({ alg: 'RS256', kid }),
      encode({ sub, aud: 'roqksa', iss: 'https://securetoken.google.com/roqksa',
        iat: now, exp: now + 600, roqksaOwner }),
    ].join('.');
    return data + '.' + sign('RSA-SHA256', Buffer.from(data), privateKey).toString('base64url');
  };
  const env = {
    FIRESTORE_CLIENT_EMAIL: 'worker@example.invalid',
    FIRESTORE_PRIVATE_KEY: privateKey.export({ type: 'pkcs8', format: 'pem' }),
  };
  const fetchMock = t.mock.method(globalThis, 'fetch', async url => {
    if (url.includes('/jwk/')) {
      return Response.json({ keys: [{ ...publicKey.export({ format: 'jwk' }), kid }] });
    }
    if (url === 'https://oauth2.googleapis.com/token') {
      return Response.json({ access_token: 'test-firestore-token' });
    }
    if (url.endsWith('/accountBans/banned-owner')) return Response.json({ fields: {} });
    if (url.includes('/accountBans/') || url.endsWith('/ownerCoinGiftState/active')) {
      return new Response(null, { status: 404 });
    }
    assert.fail('Unexpected Firestore request: ' + url);
  });
  const status = (token, options = env) => worker.fetch(
    new Request('https://worker.test/owner/coin-gifts/status', {
      method: 'POST', headers: { authorization: 'Bearer ' + token }, body: '{}',
    }),
    options,
  );
  assert.equal((await status(tokenFor('member', false))).status, 403);
  assert.equal((await status(tokenFor('banned-owner', true))).status, 403);
  const owner = tokenFor('current-owner', true);
  assert.equal((await status(owner, { ...env, ROQKSA_OWNER_UID: 'other-owner' })).status, 403);
  assert.equal(fetchMock.mock.calls.filter(({ arguments: [url] }) =>
    url.endsWith('/ownerCoinGiftState/active')).length, 0);

  const result = await status(owner);
  assert.equal(result.status, 200);
  assert.deepEqual(await result.json(), { bulk: null });
  assert.equal((await status(owner, { ...env, ROQKSA_OWNER_UID: 'current-owner' })).status, 200);
});
