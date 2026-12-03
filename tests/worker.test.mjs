import test from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, sign } from 'node:crypto';
import worker, { authorizeRoom } from '../cloudflare/worker.js';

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

test('launch reset requires owner confirmation and resumes using the committed cursor', async () => {
  const {handleLaunchReset, launchResetStore} = await import('../cloudflare/launch-reset.js');
  const project = 'demo-roqksa';
  const root = `projects/${project}/databases/(default)/documents/`;
  const marker = root + 'ownerAudit/launch-reset-v1';
  const int = (value) => ({integerValue: String(value)});
  const str = (value) => ({stringValue: value});
  const documents = new Map();
  let sequence = 0;
  let conflict = false;
  function seed(path, fields) {
    const name = root + path;
    documents.set(name, {name, fields, updateTime: String(++sequence)});
  }
  for (let i = 0; i < 81; i++) {
    seed('users/member-' + String(i).padStart(3, '0'), {vipLevel: int(8), displayName: str('عضو')});
  }
  seed('publicProfiles/owner', {vipLevel: int(5), bio: str('نبذة')});
  seed('wallets/owner', {coins: int(173), currency: str('coins')});
  seed('rooms/room', {level: int(12), supportCount: int(30)});
  seed('tribes/tribe', {level: int(6), name: str('قبيلة')});
  const fakeFetch = async (url, options) => {
    const name = url.split('/v1/')[1];
    if (options?.method !== 'POST') {
      const doc = documents.get(name);
      return doc ? Response.json(doc) : new Response(null, {status: 404});
    }
    if (url.endsWith(':runQuery')) {
      const {structuredQuery: query} = JSON.parse(options.body);
      const prefix = root + query.from[0].collectionId + '/';
      const cursor = query.startAt?.values[0].referenceValue ?? '';
      if (cursor) assert.equal(query.startAt.before, false);
      return Response.json([...documents.values()]
        .filter((record) => record.name.startsWith(prefix) && record.name > cursor)
        .slice(0, query.limit)
        .map((document) => ({document})));
    }
    const {writes} = JSON.parse(options.body);
    if (conflict || writes.some(({update, currentDocument}) => {
      const existing = documents.get(update.name);
      return currentDocument.exists === false
        ? Boolean(existing)
        : existing?.updateTime !== currentDocument.updateTime;
    })) {
      return Response.json({error: {status: 'FAILED_PRECONDITION'}}, {status: 400});
    }
    for (const {update, updateMask} of writes) {
      seed(update.name.slice(root.length), updateMask
        ? {...documents.get(update.name).fields, ...update.fields}
        : update.fields);
    }
    return Response.json({});
  };
  const store = launchResetStore(project, 'test-token', fakeFetch);
  const owner = {roqksaOwner: true, sub: 'owner'};
  const run = (action, confirmation) => handleLaunchReset(owner, {action, confirmation}, store);
  await assert.rejects(handleLaunchReset({sub: 'member'}, {action: 'status'}, store), {status: 403});
  assert.equal((await run('advance')).status, 'ready');
  await assert.rejects(run('start', 'خطأ'), {status: 400});
  assert.equal(documents.has(marker), false);
  assert.equal((await run('start', 'تصفير عند التدشين')).status, 'running');
  assert.equal(documents.get(root + 'users/member-000').fields.vipLevel.integerValue, '8');

  assert.deepEqual(await run('advance'), {status: 'running', stage: 0, processed: 80});
  conflict = true;
  await assert.rejects(run('advance'), {status: 409});
  assert.equal((await run('status')).processed, 80);
  assert.equal(documents.get(root + 'users/member-080').fields.vipLevel.integerValue, '8');
  conflict = false;
  let state = await run('status');
  while (state.status === 'running') state = await run('advance');
  assert.deepEqual(state, {status: 'completed', stage: 5, processed: 85});
  assert.equal(documents.get(root + 'users/member-080').fields.vipLevel.integerValue, '0');
  assert.equal(documents.get(root + 'users/member-080').fields.displayName.stringValue, 'عضو');
  assert.equal(documents.get(root + 'publicProfiles/owner').fields.vipLevel.integerValue, '0');
  assert.equal(documents.get(root + 'wallets/owner').fields.coins.integerValue, '0');
  assert.equal(documents.get(root + 'rooms/room').fields.level.integerValue, '0');
  assert.equal(documents.get(root + 'rooms/room').fields.supportCount.integerValue, '30');
  assert.equal(documents.get(root + 'tribes/tribe').fields.level.integerValue, '0');
  assert.deepEqual(await run('start', 'تصفير عند التدشين'), state);
});
