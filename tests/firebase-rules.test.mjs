import { readFileSync } from 'node:fs';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  Bytes,
  collection,
  deleteDoc,
  deleteField,
  doc,
  getCountFromServer,
  getDoc,
  getDocs,
  increment,
  limit,
  orderBy,
  query,
  setDoc,
  serverTimestamp,
  Timestamp,
  updateDoc,
  where,
  writeBatch,
} from 'firebase/firestore';
import { getBytes, ref, uploadBytes } from 'firebase/storage';

const projectId = 'demo-roqksa';
let testEnv;

before(async () => {
  testEnv = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: readFileSync('firestore.rules', 'utf8'),
    },
    storage: {
      host: '127.0.0.1',
      port: 9199,
      rules: readFileSync('storage.rules', 'utf8'),
    },
  });
});

after(async () => {
  await testEnv.cleanup();
});

test('an unconfigured store defaults to free and validates the default package quantities', async () => {
  const uid = 'starter-free-store-member';
  const db = testEnv.authenticatedContext(uid).firestore();
  const draft = {
    uid, packageIndex: 6, coins: 65000, priceHalalas: 0, reference: '',
    purchaseMode: 'free', status: 'approved', createdAt: serverTimestamp(),
  };
  await assertFails(setDoc(doc(db, 'coinTopUpOrders/default-pack-wrong'), {...draft, coins: 65001}));
  await assertSucceeds(setDoc(doc(db, 'coinTopUpOrders/default-pack'), draft));
  assert.equal((await getDoc(doc(db, 'vipChargingProgress', uid))).exists(), false);

  const owner = testEnv.authenticatedContext('starter-store-owner', {roqksaOwner: true}).firestore();
  await assertSucceeds(setDoc(doc(owner, 'appConfig/coinPurchaseMode'), {mode: 'paid'}));
  const paid = {...draft, purchaseMode: 'paid', status: 'pending', priceHalalas: 500000};
  await assertFails(setDoc(doc(db, 'coinTopUpOrders/default-paid-wrong-price'), {...paid, priceHalalas: 499999}));
  await assertSucceeds(setDoc(doc(db, 'coinTopUpOrders/default-paid'), paid));
  await assertSucceeds(setDoc(doc(owner, 'appConfig/coinPurchaseMode'), {mode: 'free'}));
});

test('users can create only their own profile with the allowed fields', async () => {
  const db = testEnv.authenticatedContext('alice').firestore();
  await assertSucceeds(setDoc(doc(db, 'users/alice'), {
    uid: 'alice',
    displayName: 'Alice',
    bio: 'Hello',
  }));
  await assertFails(setDoc(doc(db, 'users/bob'), {
    uid: 'bob',
    displayName: 'Bob',
  }));
  await assertFails(setDoc(doc(db, 'users/alice'), {
    uid: 'alice',
    displayName: 'Alice',
    password: 'must-not-be-stored',
  }));

  await assertFails(getDoc(doc(db, 'users/bob')));
  const publicProfile = {
    uid: 'alice',
    displayName: 'Alice',
    photoUrl: null,
    bio: 'Hello',
    giftsCount: 0,
    postsCount: 0,
  };
  await assertSucceeds(setDoc(doc(db, 'publicProfiles/alice'), publicProfile));
  const bob = testEnv.authenticatedContext('bob').firestore();
  await assertSucceeds(getDoc(doc(bob, 'publicProfiles/alice')));
  await assertFails(getDoc(doc(bob, 'users/alice')));
  await assertFails(setDoc(doc(db, 'publicProfiles/bob'), {
    ...publicProfile,
    uid: 'bob',
  }));
  await assertFails(updateDoc(doc(db, 'publicProfiles/alice'), {
    giftsCount: 500,
  }));
});

test('only the app owner can assign name colors and the owner gradient stays on their account', async () => {
  const memberUid = 'name-color-member';
  const ownerUid = 'name-color-owner';
  const member = testEnv.authenticatedContext(memberUid).firestore();
  const owner = testEnv.authenticatedContext(ownerUid, {roqksaOwner: true}).firestore();
  const staff = testEnv.authenticatedContext('name-color-staff').firestore();
  const profile = (db, uid) => doc(db, 'publicProfiles', uid);

  for (const [db, uid] of [[member, memberUid], [owner, ownerUid]]) {
    await assertSucceeds(setDoc(profile(db, uid), {
      uid, displayName: uid, giftsCount: 0, postsCount: 0,
    }));
  }
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'appStaff/name-color-staff'), {
      active: true, vipLimit: 17, roomPermissions: ['grantBadge'],
    });
  });

  await assertFails(updateDoc(profile(member, memberUid), {nameColor: '000000'}));
  await assertFails(updateDoc(profile(member, memberUid), {nameColor: ''}));
  await assertFails(updateDoc(profile(member, memberUid), {ownerNameEffect: 'effect:5'}));
  await assertFails(updateDoc(profile(staff, memberUid), {ownerNameEffect: 'effect:5'}));
  for (const ownerNameEffect of [
    '000000', 'fantasy', 'rose-shine', 'violet-shine', 'ice-shine',
    'mint-shine', 'gold-shine', 'sunset-shine', 'effect:5', 'effect:50',
    'motion:045AF9', '',
  ]) {
    await assertSucceeds(updateDoc(profile(owner, memberUid), {ownerNameEffect}));
  }
  for (const ownerNameEffect of ['invalid', 'effect:51', 'motion:045AZ9', 'owner']) {
    await assertFails(updateDoc(profile(owner, memberUid), {ownerNameEffect}));
  }
  await assertSucceeds(updateDoc(profile(owner, ownerUid), {ownerNameEffect: 'owner'}));
  assert.equal((await getDoc(profile(member, ownerUid))).data().ownerNameEffect, 'owner');
});

test('profile visit counts increment per visitor and remain private to the profile owner', async () => {
  const owner = testEnv.authenticatedContext('visitedProfile').firestore();
  const visitor = testEnv.authenticatedContext('returningVisitor').firestore();
  const stranger = testEnv.authenticatedContext('unrelatedVisitor').firestore();
  const path = 'profileVisits/visitedProfile/visitors/returningVisitor';
  const ownVisit = doc(visitor, path);
  const visit = {
    ownerId: 'visitedProfile',
    visitorId: 'returningVisitor',
    lastVisitedAt: serverTimestamp(),
  };

  await assertSucceeds(setDoc(ownVisit, visit));
  assert.equal((await getDoc(doc(owner, path))).data().visitCount, undefined);
  await assertFails(getDoc(ownVisit));
  await assertFails(getDocs(collection(stranger, 'profileVisits/visitedProfile/visitors')));
  await assertFails(setDoc(doc(stranger, path), {...visit, visitCount: 1}, {merge: true}));
  await assertFails(setDoc(ownVisit, {...visit, visitCount: 8}, {merge: true}));

  await assertSucceeds(setDoc(ownVisit, {...visit, visitCount: increment(1)}, {merge: true}));
  await Promise.all([
    assertSucceeds(setDoc(ownVisit, {...visit, visitCount: increment(1)}, {merge: true})),
    assertSucceeds(setDoc(ownVisit, {...visit, visitCount: increment(1)}, {merge: true})),
  ]);
  // An older client may update the timestamp without changing the count.
  await assertSucceeds(setDoc(ownVisit, visit, {merge: true}));
  await assertFails(updateDoc(ownVisit, {visitCount: deleteField(), lastVisitedAt: serverTimestamp()}));
  assert.equal((await getDoc(doc(owner, path))).data().visitCount, 3);

  const newPath = 'profileVisits/secondProfile/visitors/returningVisitor';
  const newVisit = {...visit, ownerId: 'secondProfile', visitCount: increment(1)};
  await assertFails(setDoc(doc(visitor, newPath), {...newVisit, visitCount: 2}));
  await assertSucceeds(setDoc(doc(visitor, newPath), newVisit));
  const secondOwner = testEnv.authenticatedContext('secondProfile').firestore();
  assert.equal((await getDoc(doc(secondOwner, newPath))).data().visitCount, 1);
});

test('conversation data and messages are limited to members', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const mallory = testEnv.authenticatedContext('mallory').firestore();

  await assertSucceeds(setDoc(doc(alice, 'conversations/chat-1'), {
    memberIds: ['alice', 'bob'],
    createdAt: Timestamp.now(),
  }));
  await assertSucceeds(setDoc(doc(alice, 'conversations/chat-1/messages/msg-1'), {
    senderId: 'alice',
    text: 'مرحبا',
    createdAt: Timestamp.now(),
  }));
  await assertFails(getDoc(doc(mallory, 'conversations/chat-1')));
  await assertFails(getDoc(doc(mallory, 'conversations/chat-1/messages/msg-1')));
  await assertFails(setDoc(doc(mallory, 'conversations/chat-1/messages/msg-2'), {
    senderId: 'mallory',
    text: 'غير مصرح',
    createdAt: Timestamp.now(),
  }));
  await assertFails(setDoc(doc(bob, 'conversations/chat-1/messages/msg-3'), {
    senderId: 'alice',
    text: 'تزوير المرسل',
    createdAt: Timestamp.now(),
  }));
});

test('status visibility supports public, accepted friends, and selected viewers', async () => {
  const future = Timestamp.fromDate(new Date(Date.now() + 60 * 60 * 1000));
  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const carol = testEnv.authenticatedContext('carol').firestore();
  const mallory = testEnv.authenticatedContext('mallory').firestore();

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'friendships/alice/friends/bob'), { status: 'accepted' });
    await setDoc(doc(db, 'friendships/bob/friends/alice'), { status: 'accepted' });
  });

  await assertSucceeds(setDoc(doc(alice, 'statuses/public-1'), {
    ownerId: 'alice',
    text: 'للجميع',
    visibility: 'public',
    allowedUserIds: [],
    expiresAt: future,
  }));
  await assertSucceeds(getDoc(doc(bob, 'statuses/public-1')));

  await assertSucceeds(setDoc(doc(alice, 'statuses/friends-1'), {
    ownerId: 'alice',
    text: 'للأصدقاء',
    visibility: 'friends',
    allowedUserIds: [],
    expiresAt: future,
  }));
  await assertSucceeds(getDoc(doc(bob, 'statuses/friends-1')));
  await assertFails(getDoc(doc(carol, 'statuses/friends-1')));

  await assertSucceeds(setDoc(doc(alice, 'statuses/selected-1'), {
    ownerId: 'alice',
    text: 'لأشخاص محددين',
    visibility: 'selected',
    allowedUserIds: ['carol'],
    expiresAt: future,
  }));
  await assertSucceeds(getDoc(doc(carol, 'statuses/selected-1')));
  await assertFails(getDoc(doc(bob, 'statuses/selected-1')));
  await assertFails(getDoc(doc(mallory, 'statuses/selected-1')));

  await assertFails(setDoc(doc(alice, 'statuses/invalid-selected'), {
    ownerId: 'alice',
    visibility: 'selected',
    allowedUserIds: [],
    expiresAt: future,
  }));
  await assertFails(setDoc(doc(bob, 'statuses/impersonated'), {
    ownerId: 'alice',
    visibility: 'public',
    allowedUserIds: [],
    expiresAt: future,
  }));
  await assertFails(setDoc(doc(bob, 'friendships/bob/friends/mallory'), {
    status: 'accepted',
  }));
});

test('status content is immutable and only its owner can delete it', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  await assertSucceeds(setDoc(doc(alice, 'statuses/status-1'), {
    ownerId: 'alice',
    text: 'حالة تجريبية',
    visibility: 'public',
    allowedUserIds: [],
    expiresAt: Timestamp.fromDate(new Date(Date.now() + 60 * 60 * 1000)),
  }));
  await assertFails(updateDoc(doc(alice, 'statuses/status-1'), { text: 'تعديل' }));
  await assertFails(deleteDoc(doc(bob, 'statuses/status-1')));
  await assertSucceeds(deleteDoc(doc(alice, 'statuses/status-1')));
});

test('room participants can publish only their own live presence', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const presence = doc(alice, 'rooms/room-1/participants/alice');
  await assertSucceeds(setDoc(presence, {
    uid: 'alice',
    displayName: 'Alice',
    photoUrl: '',
    joinedAt: serverTimestamp(),
    lastSeenAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(doc(bob, 'rooms/room-1/participants/alice')));
  await assertSucceeds(updateDoc(presence, {
    lastSeenAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(presence, {
    seatIndex: 8,
    lastSeenAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(presence, {
    seatIndex: 24,
    lastSeenAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(bob, 'rooms/room-1/participants/alice'), {
    uid: 'alice',
    displayName: 'Impersonator',
    photoUrl: '',
    joinedAt: serverTimestamp(),
    lastSeenAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(alice, 'rooms/room-1/participants/bob'), {
    uid: 'bob',
    displayName: 'Bob',
    photoUrl: '',
    joinedAt: serverTimestamp(),
    lastSeenAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(presence, { uid: 'bob' }));
  await assertSucceeds(deleteDoc(presence));
});

test('room IDs are eight digits, atomically reserved, immutable and respect room privacy', async () => {
  const host = testEnv.authenticatedContext('numberHost').firestore();
  const guest = testEnv.authenticatedContext('numberGuest').firestore();
  const owner = testEnv.authenticatedContext('numberOwner', {roqksaOwner: true}).firestore();
  const room = (db, id) => doc(db, 'rooms', id);
  const number = (db, id) => doc(db, 'roomPublicIds', id);
  const details = (visibility) => ({
    hostId: 'numberHost', title: 'روم الاختبار', description: '', category: 'عام',
    visibility, micMode: 'open', seatCount: 12, memberIds: ['numberHost'], moderatorIds: [],
    createdAt: serverTimestamp(), updatedAt: serverTimestamp(), active: true,
  });
  const claim = (db, roomId, value, create) => {
    const batch = writeBatch(db);
    batch.set(number(db, value), {roomId});
    if (create) {
      batch.set(room(db, roomId), {...details('private'), publicRoomId: value});
    } else {
      batch.update(room(db, roomId), {publicRoomId: value});
    }
    return batch.commit();
  };

  assert.equal((await assertSucceeds(getDoc(number(guest, '48371952')))).exists(), false);
  await assertFails(setDoc(room(host, 'unreserved-number'), {...details('public'), publicRoomId: '48371952'}));
  await assertFails(claim(host, 'short-room-number', '8371952', true));
  await assertFails(claim(host, 'leading-zero-room-number', '08371952', true));
  await assertSucceeds(claim(host, 'private-room-number', '48371952', true));
  await assertFails(claim(host, 'duplicate-room-number', '48371952', true));
  await assertFails(claim(host, 'private-room-number', '59124686', false));
  await assertFails(deleteDoc(number(host, '48371952')));
  await assertFails(getDoc(number(guest, '48371952')));
  assert.equal((await assertSucceeds(getDoc(number(owner, '48371952')))).data().roomId, 'private-room-number');

  await assertSucceeds(setDoc(room(host, 'legacy-room-number'), details('public')));
  await assertFails(updateDoc(room(guest, 'legacy-room-number'), {publicRoomId: '59124686'}));
  await assertFails(setDoc(number(guest, '59124686'), {roomId: 'legacy-room-number'}));
  await assertSucceeds(claim(guest, 'legacy-room-number', '59124686', false));
  assert.equal((await getDoc(room(host, 'legacy-room-number'))).data().publicRoomId, '59124686');
  assert.equal((await getDoc(number(guest, '59124686'))).data().roomId, 'legacy-room-number');
  await assertFails(getDocs(collection(host, 'roomPublicIds')));
});

test('room creation validates owner settings and keeps private rooms private', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const mallory = testEnv.authenticatedContext('mallory').firestore();

  await assertSucceeds(setDoc(doc(alice, 'rooms/private-room'), {
    hostId: 'alice',
    title: 'غرفة خاصة',
    description: 'للأصدقاء',
    category: 'عام',
    visibility: 'private',
    micMode: 'approval',
    seatCount: 12,
    memberIds: ['alice'],
    moderatorIds: [],
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    active: true,
  }));
  await assertSucceeds(getDoc(doc(alice, 'rooms/private-room')));
  const listOwned = (db, owner) => getDocs(query(
    collection(db, 'rooms'), where('hostId', '==', owner),
  ));
  const listJoined = (db, member) => getDocs(query(
    collection(db, 'rooms'), where('memberIds', 'array-contains', member),
  ));
  assert.ok((await assertSucceeds(listOwned(alice, 'alice'))).docs
    .some((room) => room.id === 'private-room'));
  await assertFails(listOwned(bob, 'alice'));
  await assertFails(listJoined(bob, 'alice'));
  assert.ok(!(await assertSucceeds(listJoined(bob, 'bob'))).docs
    .some((room) => room.id === 'private-room'));

  await assertFails(getDoc(doc(bob, 'rooms/private-room')));
  await assertFails(getDoc(doc(bob, 'rooms/private-room/participants/alice')));

  // Only the room owner can invite a member by adding their Firebase UID.
  await assertSucceeds(updateDoc(doc(alice, 'rooms/private-room'), {
    memberIds: ['alice', 'bob'],
    updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(doc(bob, 'rooms/private-room')));
  assert.ok((await assertSucceeds(listJoined(bob, 'bob'))).docs
    .some((room) => room.id === 'private-room'));
  assert.ok(!(await assertSucceeds(listOwned(bob, 'bob'))).docs
    .some((room) => room.id === 'private-room'));
  await assertFails(listJoined(mallory, 'bob'));

  await assertSucceeds(getDoc(doc(bob, 'rooms/private-room/participants/alice')));
  await assertFails(getDoc(doc(mallory, 'rooms/private-room')));
  await assertFails(updateDoc(doc(bob, 'rooms/private-room'), {
    memberIds: ['alice', 'bob', 'mallory'],
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(alice, 'rooms/private-room'), {
    memberIds: ['bob'],
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(bob, 'rooms/private-room'), {
    title: 'محاولة تعديل من عضو مدعو',
    updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(alice, 'rooms/private-room'), {
    memberIds: ['alice'],
    updatedAt: serverTimestamp(),
  }));
  await assertFails(getDoc(doc(bob, 'rooms/private-room')));

  await assertSucceeds(setDoc(doc(alice, 'rooms/public-room'), {
    hostId: 'alice',
    title: 'غرفة عامة',
    description: '',
    category: 'مجالس',
    visibility: 'public',
    micMode: 'open',
    seatCount: 20,
    memberIds: ['alice'],
    moderatorIds: [],
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    active: true,
  }));
  await assertSucceeds(getDoc(doc(bob, 'rooms/public-room')));

  await assertFails(setDoc(doc(bob, 'rooms/forged-room'), {
    hostId: 'alice',
    title: 'انتحال',
    description: '',
    category: 'عام',
    visibility: 'public',
    micMode: 'open',
    seatCount: 12,
    memberIds: ['alice'],
    moderatorIds: [],
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    active: true,
  }));
  await assertFails(setDoc(doc(alice, 'rooms/invalid-room'), {
    hostId: 'alice',
    title: 'غرفة غير صالحة',
    description: '',
    category: 'عام',
    visibility: 'public',
    micMode: 'unrestricted',
    seatCount: 12,
    memberIds: ['alice'],
    moderatorIds: [],
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    active: true,
  }));
});

test('only the room host can lock seats and members cannot claim locked seats', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'rooms/locked-room'), {
      hostId: 'alice',
      title: 'غرفة الأقفال',
      description: '',
      category: 'عام',
      visibility: 'public',
      micMode: 'open',
      seatCount: 8,
      memberIds: ['alice'],
      moderatorIds: [],
      lockedSeats: [],
      active: true,
    });
  });

  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  await assertSucceeds(updateDoc(doc(alice, 'rooms/locked-room'), {
    lockedSeats: [2],
  }));
  await assertFails(updateDoc(doc(bob, 'rooms/locked-room'), {
    lockedSeats: [],
  }));

  await assertFails(setDoc(doc(bob, 'rooms/locked-room/participants/bob'), {
    uid: 'bob',
    displayName: 'Bob',
    photoUrl: '',
    joinedAt: serverTimestamp(),
    lastSeenAt: serverTimestamp(),
    seatIndex: 2,
  }));
  await assertSucceeds(setDoc(doc(bob, 'rooms/locked-room/participants/bob'), {
    uid: 'bob',
    displayName: 'Bob',
    photoUrl: '',
    joinedAt: serverTimestamp(),
    lastSeenAt: serverTimestamp(),
    seatIndex: 3,
  }));
});

test('microphone requests require approval mode, valid seats, and host decisions', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const mallory = testEnv.authenticatedContext('mallory').firestore();

  await assertSucceeds(setDoc(doc(alice, 'rooms/mic-room'), {
    hostId: 'alice',
    title: 'غرفة المايك',
    description: '',
    category: 'عام',
    visibility: 'public',
    micMode: 'approval',
    seatCount: 12,
    memberIds: ['alice'],
    moderatorIds: [],
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    active: true,
  }));

  const requestPath = 'rooms/mic-room/micRequests/request-bob';
  const bobRequest = doc(bob, requestPath);
  await assertSucceeds(setDoc(bobRequest, {
    uid: 'bob',
    displayName: 'Bob',
    seatIndex: 2,
    status: 'pending',
    requestedAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(bobRequest));
  await assertSucceeds(getDoc(doc(alice, requestPath)));
  await assertFails(getDoc(doc(mallory, requestPath)));
  await assertFails(updateDoc(bobRequest, {
    status: 'accepted',
    decidedAt: serverTimestamp(),
  }));

  await assertSucceeds(updateDoc(doc(alice, requestPath), {
    status: 'accepted',
    decidedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(alice, requestPath), {
    status: 'rejected',
    decidedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(bob, 'rooms/mic-room/micRequests/out-of-range'), {
    uid: 'bob',
    displayName: 'Bob',
    seatIndex: 12,
    status: 'pending',
    requestedAt: serverTimestamp(),
  }));
});

test('only the room host can issue microphone grants and members can read their own grant', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const mallory = testEnv.authenticatedContext('mallory').firestore();

  await assertSucceeds(setDoc(doc(alice, 'rooms/grant-room'), {
    hostId: 'alice',
    title: 'غرفة الصلاحيات',
    description: '',
    category: 'عام',
    visibility: 'public',
    micMode: 'approval',
    seatCount: 12,
    memberIds: ['alice'],
    moderatorIds: [],
    createdAt: serverTimestamp(),
    updatedAt: serverTimestamp(),
    active: true,
  }));

  const grantPath = 'rooms/grant-room/micGrants/bob';
  const grantData = {
    uid: 'bob',
    seatIndex: 8,
    active: true,
    grantedAt: serverTimestamp(),
  };
  await assertFails(setDoc(doc(bob, grantPath), grantData));
  await assertSucceeds(setDoc(doc(alice, grantPath), grantData));
  await assertSucceeds(getDoc(doc(bob, grantPath)));
  await assertSucceeds(getDoc(doc(alice, grantPath)));
  await assertFails(getDoc(doc(mallory, grantPath)));
  await assertFails(setDoc(doc(alice, 'rooms/grant-room/micGrants/mallory'), {
    uid: 'mallory',
    seatIndex: 12,
    active: true,
    grantedAt: serverTimestamp(),
  }));
  await assertSucceeds(deleteDoc(doc(bob, grantPath)));
  await assertSucceeds(setDoc(doc(alice, grantPath), grantData));
  await assertSucceeds(deleteDoc(doc(alice, grantPath)));
});

test('room host can edit validated room settings but cannot transfer ownership', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'rooms/room-1'), {
      hostId: 'alice',
      title: 'غرفة',
      description: 'وصف',
      category: 'عام',
      visibility: 'public',
      micMode: 'open',
      seatCount: 12,
      updatedAt: Timestamp.now(),
      participantCount: 1,
    });
  });

  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  await assertSucceeds(updateDoc(doc(alice, 'rooms/room-1'), {
    title: 'عنوان جديد',
    micMode: 'approval',
    seatCount: 16,
    updatedAt: serverTimestamp(),
  }));
  const photoBytes = Bytes.fromUint8Array(new Uint8Array([137, 80, 78, 71]));
  const updateRoom = (db, fields) => updateDoc(doc(db, 'rooms/room-1'), {
    ...fields, updatedAt: serverTimestamp(),
  });
  await assertSucceeds(updateRoom(alice, {photoBytes}));
  await assertFails(updateRoom(alice, {photoBytes: 'bad value'}));
  await assertSucceeds(updateRoom(alice, {
    photoBytes: Bytes.fromUint8Array(new Uint8Array(262144)),
  }));
  await assertFails(updateRoom(alice, {
    photoBytes: Bytes.fromUint8Array(new Uint8Array(262145)),
  }));
  const photoFraming = {zoom: 150, x: -25, y: 15, fill: true};
  await assertSucceeds(updateRoom(alice, {photoFraming}));
  await assertFails(updateRoom(bob, {photoFraming: {zoom: 125, x: 0, y: 0}}));
  await assertFails(updateRoom(alice, {photoFraming: {...photoFraming, zoom: 300}}));
  await assertFails(updateRoom(alice, {photoFraming: {...photoFraming, x: 101}}));
  await assertFails(updateRoom(alice, {photoFraming: {...photoFraming, fill: 'true'}}));
  await assertFails(updateRoom(alice, {photoFraming, hostId: 'bob'}));
  await assertFails(updateRoom(bob, {photoBytes}));
  await assertSucceeds(updateRoom(alice, {photoBytes: deleteField()}));
  await assertFails(updateRoom(alice, {level: 12}));
  await assertFails(updateDoc(doc(alice, 'rooms/room-1'), { hostId: 'bob' }));
  await assertFails(updateDoc(doc(alice, 'rooms/room-1'), { participantCount: 99 }));
  await assertFails(updateDoc(doc(alice, 'rooms/room-1'), {
    micMode: 'anyone',
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(bob, 'rooms/room-1'), {
    title: 'اختراق',
    updatedAt: serverTimestamp(),
  }));
});

test('reports can be submitted by their reporter but are not client-readable', async () => {
  const alice = testEnv.authenticatedContext('alice').firestore();
  await assertSucceeds(setDoc(doc(alice, 'reports/report-1'), {
    reporterId: 'alice',
    targetId: 'bob',
    reason: 'abuse',
  }));
  await assertFails(getDoc(doc(alice, 'reports/report-1')));
});

test('user media is private to its owner and accepts image uploads', async () => {
  const alice = testEnv.authenticatedContext('alice').storage();
  const bob = testEnv.authenticatedContext('bob').storage();
  const objectPath = 'users/alice/avatar.png';
  const bytes = new Uint8Array([137, 80, 78, 71]);

  await assertSucceeds(uploadBytes(ref(alice, objectPath), bytes, {
    contentType: 'image/png',
  }));
  await assertSucceeds(getBytes(ref(alice, objectPath)));
  await assertFails(getBytes(ref(bob, objectPath)));
  await assertFails(uploadBytes(ref(bob, objectPath), bytes, {
    contentType: 'image/png',
  }));
});

test('private conversation media stays blocked until membership authorization exists', async () => {
  const alice = testEnv.authenticatedContext('alice').storage();
  const objectRef = ref(alice, 'private-media/chat-1/clip.mp4');
  await assertFails(uploadBytes(objectRef, new Uint8Array([1, 2, 3]), {
    contentType: 'video/mp4',
  }));
  await assertFails(getBytes(objectRef));
});

test('member ID registry and friend requests are readable only by signed-in participants', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'memberIds/12345678'), { uid: 'alice' });
    await setDoc(doc(db, 'friendRequests/alice_bob'), {
      senderUid: 'alice',
      recipientUid: 'bob',
      status: 'pending',
    });
  });

  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const mallory = testEnv.authenticatedContext('mallory').firestore();
  const anonymous = testEnv.unauthenticatedContext().firestore();

  await assertFails(getDoc(doc(alice, 'memberIds/12345678')));
  await assertSucceeds(getDoc(doc(alice, 'friendRequests/alice_bob')));
  await assertSucceeds(getDoc(doc(bob, 'friendRequests/alice_bob')));
  const outgoing = await assertSucceeds(getDocs(query(
    collection(alice, 'friendRequests'), where('senderUid', '==', 'alice'),
  )));
  const incoming = await assertSucceeds(getDocs(query(
    collection(bob, 'friendRequests'), where('recipientUid', '==', 'bob'),
  )));
  assert.deepEqual(outgoing.docs.map((request) => request.id), ['alice_bob']);
  assert.deepEqual(incoming.docs.map((request) => request.id), ['alice_bob']);
  await assertFails(getDocs(query(
    collection(mallory, 'friendRequests'), where('recipientUid', '==', 'bob'),
  )));
  await assertFails(getDoc(doc(mallory, 'friendRequests/alice_bob')));
  await assertFails(getDoc(doc(anonymous, 'memberIds/12345678')));
  await assertFails(setDoc(doc(alice, 'memberIds/87654321'), { uid: 'alice' }));
  await assertFails(setDoc(doc(alice, 'friendRequests/alice_mallory'), {
    senderUid: 'alice',
    recipientUid: 'mallory',
    status: 'accepted',
  }));
});

test('direct messages, mentions and replies are private to accepted friends', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'friendships/chat-a/friends/chat-b'), {status: 'accepted'});
    await setDoc(doc(db, 'friendships/chat-b/friends/chat-a'), {status: 'accepted'});
  });
  const alice = testEnv.authenticatedContext('chat-a').firestore();
  const bob = testEnv.authenticatedContext('chat-b').firestore();
  const other = testEnv.authenticatedContext('chat-x').firestore();
  const path = 'directConversations/chat-a~chat-b';
  await assertSucceeds(getDoc(doc(alice, path)));
  await assertFails(getDoc(doc(other, path)));
  await assertSucceeds(setDoc(doc(alice, path), {memberIds: ['chat-a', 'chat-b']}));
  await assertFails(setDoc(doc(other, 'directConversations/chat-a~chat-x'), {memberIds: ['chat-a', 'chat-x']}));
  await assertSucceeds(setDoc(doc(alice, path + '/messages/m1'), {
    text: 'hello', senderId: 'chat-a', mentionUid: 'chat-b', createdAt: serverTimestamp(),
  }));
  const reply = writeBatch(bob);
  reply.set(doc(bob, path + '/messages/m2'), {
    text: 'reply', senderId: 'chat-b', replyId: 'm1', createdAt: serverTimestamp(),
  });
  reply.update(doc(bob, path), {lastMessage: 'reply', lastMessageAt: serverTimestamp()});
  await assertSucceeds(reply.commit());
  await assertFails(setDoc(doc(bob, path + '/messages/m3'), {
    text: 'wrong mention', senderId: 'chat-b', mentionUid: 'chat-x', createdAt: serverTimestamp(),
  }));
  await assertSucceeds(getDocs(query(collection(bob, 'directConversations'), where('memberIds', 'array-contains', 'chat-b'))));
  await assertFails(getDoc(doc(other, path)));
  await assertFails(getDoc(doc(other, path + '/messages/m1')));
});

test('room tracking respects approval, friendship, the public room, and revocation', async () => {
  const owner = 'tracking-a';
  const viewer = 'tracking-b';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'friendships/' + owner + '/friends/' + viewer), {status: 'accepted'});
    await setDoc(doc(db, 'friendships/' + viewer + '/friends/' + owner), {status: 'accepted'});
    await setDoc(doc(db, 'publicProfiles/' + owner), {
      uid: owner, roomTrackingAllowed: true, roomTrackingConsentVersion: 1,
    });
    await setDoc(doc(db, 'rooms/tracking-public'), {visibility: 'public', active: true});
    await setDoc(doc(db, 'rooms/tracking-private'), {visibility: 'private', active: true});
    await setDoc(doc(db, 'rooms/tracking-public/participants/' + owner), {uid: owner});
    await setDoc(doc(db, 'rooms/tracking-private/participants/' + owner), {uid: owner});
  });
  const a = testEnv.authenticatedContext(owner).firestore();
  const b = testEnv.authenticatedContext(viewer).firestore();
  const outsider = testEnv.authenticatedContext('tracking-x').firestore();
  const grant = 'roomTracking/' + owner + '/followers/' + viewer;
  const location = 'roomLocations/' + owner;
  const signal = (roomId) => ({roomId, sessionId: 'session', updatedAt: serverTimestamp()});
  await assertSucceeds(setDoc(doc(a, location), signal('tracking-public')));
  await assertFails(setDoc(doc(a, location), signal('tracking-private')));
  await assertFails(setDoc(doc(b, grant), {status: 'approved', version: 1}));
  await assertSucceeds(setDoc(doc(b, grant), {status: 'pending', version: 1}));
  await assertFails(getDoc(doc(b, location)));
  await assertSucceeds(updateDoc(doc(a, grant), {status: 'approved'}));
  await assertSucceeds(getDoc(doc(b, location)));
  await assertFails(getDoc(doc(outsider, location)));
  await assertSucceeds(updateDoc(doc(a, 'publicProfiles/' + owner), {
    roomTrackingAllowed: false, roomTrackingConsentVersion: 2,
  }));
  await assertFails(getDoc(doc(b, location)));
  await assertSucceeds(updateDoc(doc(a, 'publicProfiles/' + owner), {
    roomTrackingAllowed: true, roomTrackingConsentVersion: 3,
  }));
  await assertFails(getDoc(doc(b, location)));
  await assertFails(setDoc(doc(a, 'roomTracking/' + owner + '/followers/tracking-x'),
    {status: 'approved', version: 3}));
  const consent = writeBatch(a);
  consent.update(doc(a, 'publicProfiles/' + owner), {
    roomTrackingAllowed: false, roomTrackingConsentVersion: 4,
  });
  await assertSucceeds(consent.commit());
  const allow = writeBatch(a);
  allow.update(doc(a, 'publicProfiles/' + owner), {
    roomTrackingAllowed: true, roomTrackingConsentVersion: 5,
  });
  allow.set(doc(a, grant), {status: 'approved', version: 5});
  await assertSucceeds(allow.commit());
  await assertSucceeds(getDoc(doc(b, location)));
});

test('last seen is writable by the owner and visible only to accepted friends', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'friendships/presence-a/friends/presence-b'), {status: 'accepted'});
    await setDoc(doc(db, 'friendships/presence-b/friends/presence-a'), {status: 'accepted'});
    await setDoc(doc(db, 'friendships/presence-a/friends/presence-c'), {status: 'accepted'});
  });
  const owner = testEnv.authenticatedContext('presence-a').firestore();
  const friend = testEnv.authenticatedContext('presence-b').firestore();
  const oneWay = testEnv.authenticatedContext('presence-c').firestore();
  const path = 'memberPresence/presence-a';
  await assertSucceeds(setDoc(doc(owner, path), {
    sessionId: 'tab', online: true, lastSeenAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(doc(friend, path)));
  await assertFails(getDoc(doc(oneWay, path)));
  await assertFails(getDocs(collection(friend, 'memberPresence')));
  await assertFails(updateDoc(doc(friend, path), {online: false, lastSeenAt: serverTimestamp()}));
  await assertFails(updateDoc(doc(owner, path), {online: false, lastSeenAt: Timestamp.fromMillis(0)}));
  await assertSucceeds(updateDoc(doc(owner, path), {online: false, lastSeenAt: serverTimestamp()}));
});

test('room chat applies room access and verifies the participant name and sender', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'rooms/chat-private'), {
      active: true, visibility: 'private', hostId: 'chat-room-host', memberIds: ['chat-room-host', 'chat-room-friend'],
    });
    await setDoc(doc(db, 'rooms/chat-private/participants/chat-room-host'), {displayName: 'عضو'});
  });
  const host = testEnv.authenticatedContext('chat-room-host').firestore();
  const friend = testEnv.authenticatedContext('chat-room-friend').firestore();
  const outsider = testEnv.authenticatedContext('chat-room-x').firestore();
  const path = 'rooms/chat-private/messages/';
  const data = {text: 'حياكم', senderId: 'chat-room-host', senderName: 'عضو', createdAt: serverTimestamp()};
  await assertSucceeds(setDoc(doc(host, path + 'real'), data));
  await assertSucceeds(getDocs(collection(friend, 'rooms/chat-private/messages')));
  await assertFails(getDoc(doc(outsider, path + 'real')));
  await assertFails(setDoc(doc(friend, path + 'spoof-id'), data));
  await assertFails(setDoc(doc(host, path + 'spoof-name'), {...data, senderName: 'صديق'}));
  await assertFails(setDoc(doc(host, 'rooms/nonexistent/messages/fake'), data));
});

test('room invitations appear only for the invited member and require an actual private room grant', async () => {
  const room = 'notice-room';
  const owner = testEnv.authenticatedContext('notice-owner').firestore();
  const guest = testEnv.authenticatedContext('notice-guest').firestore();
  const outsider = testEnv.authenticatedContext('notice-outsider').firestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'rooms/' + room), {
      hostId: 'notice-owner', visibility: 'private', title: 'روم الدعوات', memberIds: ['notice-owner'],
    });
  });

  const notice = 'users/notice-guest/roomNotices/' + room;
  const data = {roomName: 'روم الدعوات', createdAt: serverTimestamp()};
  await assertFails(setDoc(doc(owner, notice), data));
  const invite = writeBatch(owner);
  invite.update(doc(owner, 'rooms/' + room), {
    memberIds: ['notice-owner', 'notice-guest'],
    updatedAt: serverTimestamp(),
  });
  invite.set(doc(owner, notice), data);
  await assertSucceeds(invite.commit());
  await assertSucceeds(getDocs(collection(guest, 'users/notice-guest/roomNotices')));
  await assertFails(getDoc(doc(outsider, notice)));
  await assertFails(setDoc(doc(guest, notice), data));
  await assertFails(setDoc(doc(owner, 'systemNotices/fake'), {title: 'غير مسموح'}));
});

test('public room shares and support are bound to existing members and a single vote', async () => {
  const room = 'rooms/popular-one';
  const voter = 'popular-a';
  const friend = 'popular-b';
  const outsider = 'popular-x';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, room), {hostId: voter, title: 'روم شائع', visibility: 'public', active: true});
    await setDoc(doc(db, room + '/participants/' + voter), {lastSeenAt: Timestamp.now()});
    await setDoc(doc(db, 'friendships/' + voter + '/friends/' + friend), {status: 'accepted'});
    await setDoc(doc(db, 'friendships/' + friend + '/friends/' + voter), {status: 'accepted'});
  });
  const a = testEnv.authenticatedContext(voter).firestore();
  const b = testEnv.authenticatedContext(friend).firestore();
  const x = testEnv.authenticatedContext(outsider).firestore();
  const notice = 'users/' + friend + '/roomNotices/popular-one';
  const payload = {roomName: 'روم شائع', sharedBy: voter, createdAt: serverTimestamp()};
  await assertSucceeds(setDoc(doc(a, notice), payload));
  await assertSucceeds(getDoc(doc(b, notice)));
  await assertFails(getDoc(doc(x, notice)));
  await assertFails(setDoc(doc(a, 'users/' + outsider + '/roomNotices/popular-one'), payload));
  await assertFails(setDoc(doc(a, notice), {...payload, roomName: 'مزور'}));

  const rooms = await assertSucceeds(getDocs(query(collection(b, 'rooms'), where('visibility', '==', 'public'))));
  assert.ok(rooms.docs.some((entry) => entry.id === 'popular-one'));
  const count = await assertSucceeds(getCountFromServer(query(collection(b, room + '/participants'),
    where('lastSeenAt', '>=', Timestamp.fromMillis(Date.now() - 100000)))));
  assert.equal(count.data().count, 1);

  const vote = room + '/supporters/' + voter;
  await assertFails(updateDoc(doc(a, room), {supportCount: 99}));
  await assertFails(setDoc(doc(a, vote), {createdAt: serverTimestamp()}));
  const support = writeBatch(a);
  support.update(doc(a, room), {supportCount: 1});
  support.set(doc(a, vote), {createdAt: serverTimestamp()});
  await assertSucceeds(support.commit());
  await assertFails(getDoc(doc(b, vote)));
  await assertFails(updateDoc(doc(a, room), {supportCount: 2}));
  const undo = writeBatch(a);
  undo.update(doc(a, room), {supportCount: 0});
  undo.delete(doc(a, vote));
  await assertSucceeds(undo.commit());
});

test('enabled seat moves reserve one position without changing the approved microphone seat', async () => {
  const room = 'rooms/seat-move-room';
  const host = testEnv.authenticatedContext('move-host').firestore();
  const a = testEnv.authenticatedContext('move-a').firestore();
  const b = testEnv.authenticatedContext('move-b').firestore();
  const member = (uid) => room + '/participants/' + uid;
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, room), {
      hostId: 'move-host', visibility: 'public', active: true,
      micMode: 'approval', seatCount: 8, lockedSeats: [7],
    });
    for (const [uid, seatIndex] of [['move-a', 0], ['move-b', 1]]) {
      await setDoc(doc(db, member(uid)), {
        uid, displayName: uid, photoUrl: '', seatIndex,
        joinedAt: Timestamp.now(), lastSeenAt: Timestamp.now(),
      });
    }
    await setDoc(doc(db, room + '/micGrants/move-a'), {uid: 'move-a', active: true, seatIndex: 0});
  });

  function move(db, uid, index) {
    const batch = writeBatch(db);
    batch.set(doc(db, room + '/seatClaims/' + index), {uid});
    batch.update(doc(db, member(uid)), {displaySeatIndex: index, lastSeenAt: serverTimestamp()});
    return batch.commit();
  }

  await assertFails(move(a, 'move-a', 3));
  await assertFails(updateDoc(doc(a, room), {allowSeatMoves: true}));
  await assertSucceeds(updateDoc(doc(host, room), {allowSeatMoves: true}));
  await assertFails(updateDoc(doc(a, member('move-a')), {
    displaySeatIndex: 3, lastSeenAt: serverTimestamp(),
  }));
  await assertFails(move(a, 'move-a', 7));
  await assertFails(move(a, 'move-a', 8));
  await assertSucceeds(move(a, 'move-a', 3));
  await assertFails(move(b, 'move-b', 3));
  await assertSucceeds(move(a, 'move-a', 4));
  await assertSucceeds(move(b, 'move-b', 3));
  assert.equal((await assertSucceeds(getDoc(doc(a, member('move-a'))))).data().seatIndex, 0);
  assert.equal((await assertSucceeds(getDoc(doc(a, room + '/micGrants/move-a')))).data().seatIndex, 0);

  await assertSucceeds(deleteDoc(doc(b, member('move-b'))));
  await assertSucceeds(move(a, 'move-a', 3));
  await assertSucceeds(updateDoc(doc(host, room), {allowSeatMoves: false}));
  await assertFails(move(a, 'move-a', 4));
});

test('room hosts can mute seats and privately invite an attendee; a listener can leave a moved seat', async () => {
  const room = 'rooms/seat-actions';
  const owner = testEnv.authenticatedContext('seat-owner').firestore();
  const guest = testEnv.authenticatedContext('seat-guest').firestore();
  const outsider = testEnv.authenticatedContext('seat-other').firestore();
  const participant = 'seat-guest';
  const presence = (db) => doc(db, room, 'participants', participant);
  const invite = (db) => doc(db, room, 'seatInvitations', participant);
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, room), {
      hostId: 'seat-owner', visibility: 'public', active: true, lockedSeats: [5],
      micMode: 'open', seatCount: 8, allowSeatMoves: true,
    });
    await setDoc(presence(db), {
      uid: participant, displayName: 'Guest', photoUrl: '',
      lastSeenAt: serverTimestamp(),
    });
  });
  await assertFails(updateDoc(doc(guest, room), {mutedSeats: [4]}));
  await assertFails(updateDoc(doc(owner, room), {mutedSeats: [24]}));
  await assertSucceeds(updateDoc(doc(owner, room), {mutedSeats: [4]}));

  const invitation = {seatIndex: 4, createdAt: serverTimestamp()};
  await assertFails(setDoc(invite(guest), invitation));
  await assertFails(setDoc(invite(owner), {...invitation, seatIndex: 5}));
  await assertSucceeds(setDoc(invite(owner), invitation));
  assert.equal((await assertSucceeds(getDoc(invite(guest)))).data().seatIndex, 4);
  await assertFails(getDoc(invite(outsider)));

  const takeSeat = writeBatch(guest);
  takeSeat.set(doc(guest, room, 'seatClaims', '4'), {uid: participant});
  takeSeat.update(presence(guest), {
    seatIndex: 4, displaySeatIndex: 4, lastSeenAt: serverTimestamp(),
  });
  await assertSucceeds(takeSeat.commit());
  await assertFails(setDoc(invite(owner), invitation));
  await assertFails(updateDoc(presence(guest), {
    displaySeatIndex: deleteField(), lastSeenAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(presence(guest), {
    seatIndex: deleteField(), displaySeatIndex: deleteField(), lastSeenAt: serverTimestamp(),
  }));
  assert.equal((await assertSucceeds(getDoc(presence(guest)))).data().seatIndex, undefined);
});

test('unread counts advance for an actual message and only the recipient can mark it read', async () => {
  const path = 'directConversations/badge-a~badge-b';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, path), {memberIds: ['badge-a', 'badge-b']});
    await setDoc(doc(db, 'friendships/badge-a/friends/badge-b'), {status: 'accepted'});
    await setDoc(doc(db, 'friendships/badge-b/friends/badge-a'), {status: 'accepted'});
  });
  const sender = testEnv.authenticatedContext('badge-a').firestore();
  const recipient = testEnv.authenticatedContext('badge-b').firestore();
  const chat = doc(sender, path);
  const summary = {lastMessage: 'مرحباً', lastMessageAt: serverTimestamp(),
    lastMessageId: 'one', 'messageCounts.badge-a': 1};
  await assertFails(updateDoc(chat, summary));

  const send = writeBatch(sender);
  send.update(chat, summary);
  send.set(doc(sender, path + '/messages/one'), {
    senderId: 'badge-a', text: 'مرحباً', sequence: 1, createdAt: serverTimestamp(),
  });
  await assertSucceeds(send.commit());
  await assertFails(updateDoc(chat, {'readCounts.badge-b': 1}));
  await assertFails(updateDoc(doc(recipient, path), {'readCounts.badge-b': 2}));
  await assertSucceeds(updateDoc(doc(recipient, path), {'readCounts.badge-b': 1}));
});

test('room entry records are atomic and a new entry has a fresh chat cutoff', async () => {
  const uid = 'room-entry-user';
  const room = 'rooms/entry-session-test';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, room), {active: true, visibility: 'public', hostId: 'host'});
    await setDoc(doc(db, room + '/messages/history'), {
      senderId: 'host', senderName: 'Host', text: 'Old chat', createdAt: Timestamp.fromMillis(1000),
    });
  });
  const db = testEnv.authenticatedContext(uid).firestore();
  const participant = doc(db, room + '/participants/' + uid);
  const messages = collection(db, room + '/messages');

  function entryData() {
    return {kind: 'entry', senderId: uid, senderName: 'Member', createdAt: serverTimestamp()};
  }

  async function enter(id) {
    const entry = doc(messages, id);
    const batch = writeBatch(db);
    batch.set(participant, {
      uid, displayName: 'Member', photoUrl: '', entryId: id,
      joinedAt: serverTimestamp(), lastSeenAt: serverTimestamp(),
    }, {merge: true});
    batch.set(entry, entryData());
    await assertSucceeds(batch.commit());
    return (await getDoc(entry)).data().createdAt;
  }

  await assertFails(setDoc(doc(messages, 'spoofed-entry'), entryData()));
  const first = await enter('first-entry');
  assert.deepEqual((await getDocs(query(messages, where('createdAt', '>=', first)))).docs.map((item) => item.id), ['first-entry']);
  await assertFails(updateDoc(participant, {joinedAt: serverTimestamp(), lastSeenAt: serverTimestamp()}));
  const second = await enter('second-entry');
  assert.deepEqual((await getDocs(query(messages, where('createdAt', '>=', second)))).docs.map((item) => item.id), ['second-entry']);
  assert.equal((await getDoc(doc(messages, 'history'))).exists(), true);
});

test('only the app owner can hide or show more account options', async () => {
  const path = 'appConfig/accountOptions';
  const owner = testEnv.authenticatedContext('app-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('account-options-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();

  assert.equal((await assertSucceeds(getDoc(doc(guest, path)))).exists(), false);
  await assertFails(setDoc(doc(member, path), {visible: false}));
  await assertFails(setDoc(doc(guest, path), {visible: false}));
  await assertFails(setDoc(doc(owner, path), {visible: 'false'}));
  await assertFails(setDoc(doc(owner, path), {visible: false, extra: true}));

  await assertSucceeds(setDoc(doc(owner, path), {visible: false}));
  assert.equal((await assertSucceeds(getDoc(doc(member, path)))).data().visible, false);
  await assertFails(updateDoc(doc(member, path), {visible: true}));

  await assertSucceeds(updateDoc(doc(owner, path), {visible: true}));
  assert.equal((await assertSucceeds(getDoc(doc(guest, path)))).data().visible, true);
});

test('the owner controls subscription visibility and users can only save their own valid mic style', async () => {
  const owner = testEnv.authenticatedContext('app-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('mic-style-member').firestore();
  const configPath = 'appConfig/micSubscription';
  const style = doc(member, 'micStyles/mic-style-member');
  await assertFails(setDoc(doc(member, configPath), {visible: false}));
  await assertSucceeds(setDoc(style, {design: 4}));
  await assertFails(setDoc(style, {design: 7, rgb: 16777216}));
  await assertFails(setDoc(doc(member, 'micStyles/another-user'), {design: 2}));
  await assertSucceeds(setDoc(doc(owner, configPath), {visible: false}));
  await assertFails(setDoc(style, {design: 2}));
  await assertSucceeds(setDoc(doc(owner, configPath), {visible: true}));
  await assertSucceeds(setDoc(style, {design: 7, rgb: 0x20cfff}));
});

test('room moderation enforces rank, releases the seat, and only a manager can lift a kick', async () => {
  const room = 'rooms/moderation-test';
  const participant = room + '/participants/guest-mod';
  const control = room + '/moderation/guest-mod';
  const db = (uid) => testEnv.authenticatedContext(uid).firestore();
  const host = db('host-mod');
  const mod = db('staff-mod');
  const superMod = db('super-mod');
  const guest = db('guest-mod');
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const seed = context.firestore();
    await setDoc(doc(seed, room), {
      active: true, visibility: 'public', hostId: 'host-mod',
      memberIds: ['host-mod'], seatCount: 12, micMode: 'open',
    });
    await setDoc(doc(seed, participant), {
      uid: 'guest-mod', displayName: 'Guest', photoUrl: '',
      joinedAt: serverTimestamp(), lastSeenAt: serverTimestamp(), seatIndex: 1,
    });
  });
  const roomControl = (role, muted = false, kicked = false) => ({
    role, muted, kicked, updatedAt: serverTimestamp(),
  });
  await assertSucceeds(updateDoc(doc(guest, room), {memberIds: ['host-mod', 'guest-mod']}));
  await assertFails(updateDoc(doc(mod, room), {memberIds: ['staff-mod', 'guest-mod']}));
  await assertSucceeds(setDoc(doc(host, room + '/moderation/staff-mod'), roomControl('moderator')));
  await assertSucceeds(setDoc(doc(host, room + '/moderation/super-mod'), roomControl('super')));
  await assertFails(setDoc(doc(mod, room + '/moderation/super-mod'), roomControl('member')));
  await assertFails(setDoc(doc(mod, control), roomControl('super')));
  await assertFails(setDoc(doc(mod, control), roomControl('member', true)));
  const mute = writeBatch(mod);
  mute.set(doc(mod, control), roomControl('member', true));
  mute.update(doc(mod, participant), {seatIndex: deleteField()});
  await assertSucceeds(mute.commit());
  await assertFails(updateDoc(doc(guest, participant), {
    seatIndex: 2, lastSeenAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(guest, participant), {lastSeenAt: serverTimestamp()}));

  const kick = writeBatch(superMod);
  kick.set(doc(superMod, control), roomControl('member', true, true));
  kick.delete(doc(superMod, participant));
  await assertSucceeds(kick.commit());
  await assertSucceeds(getDoc(doc(guest, control)));
  await assertFails(getDocs(collection(guest, room + '/messages')));
  await assertFails(setDoc(doc(guest, participant), {
    uid: 'guest-mod', displayName: 'Guest', photoUrl: '',
    joinedAt: serverTimestamp(), lastSeenAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(guest, control), roomControl('member')));
  await assertSucceeds(setDoc(doc(mod, control), roomControl('member')));
  await assertSucceeds(setDoc(doc(guest, participant), {
    uid: 'guest-mod', displayName: 'Guest', photoUrl: '',
    joinedAt: serverTimestamp(), lastSeenAt: serverTimestamp(),
  }));
});

test('tribe army setup accepts all eight designs and only the current leader can edit', async () => {
  const path = 'tribes/army-tribe/game/setup';
  const leader = testEnv.authenticatedContext('army-leader').firestore();
  const member = testEnv.authenticatedContext('army-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'tribes/army-tribe'), {
      leaderUid: 'army-leader', memberUids: ['army-leader', 'army-member'],
    });
  });
  assert.equal((await assertSucceeds(getDoc(doc(member, path)))).exists(), false);
  await assertFails(setDoc(doc(member, path), {castle: 1, soldiers: [5]}));
  for (const castle of [1, 2, 3, 4]) {
    await assertSucceeds(setDoc(doc(leader, path), {castle, soldiers: [5, 6, 7, 8]}));
  }
  const setup = await assertSucceeds(getDoc(doc(member, path)));
  assert.deepEqual(setup.data(), {castle: 4, soldiers: [5, 6, 7, 8]});
  await assertFails(getDoc(doc(guest, path)));
  for (const invalid of [
    {castle: 5, soldiers: [5]},
    {castle: 1, soldiers: []},
    {castle: 1, soldiers: [5, 5]},
    {castle: 1, soldiers: [4]},
    {castle: 1, soldiers: [5], leaderUid: 'army-member'},
  ]) {
    await assertFails(setDoc(doc(leader, path), invalid));
  }
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), 'tribes/army-tribe'), {leaderUid: 'army-member'});
  });
  await assertFails(setDoc(doc(leader, path), {castle: 2, soldiers: [7]}));
  await assertSucceeds(setDoc(doc(member, path), {castle: 2, soldiers: [7]}));
});

test('royal construction locks a plot, validates payment, and preserves existing buildings', async () => {
  const tribe = 'tribes/royal-construction';
  const path = tribe + '/game/city';
  const leader = testEnv.authenticatedContext('royal-leader').firestore();
  const member = testEnv.authenticatedContext('royal-member').firestore();
  const city = doc(leader, path);
  const levels = {hall: 2, barracks: 1, warehouse: 1, farm: 1, lumberyard: 1, quarry: 1, stable: 1, workshop: 1};
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, tribe), {name: 'القلعة الملكية', leaderUid: 'royal-leader', memberUids: ['royal-member']});
    await setDoc(doc(db, path), {
      levels, units: {infantry: 0, archers: 0, cavalry: 0, catapults: 0},
      stock: {food: 300, wood: 300, stone: 300}, lastHarvestAt: serverTimestamp(),
      action: 'found', target: '',
    });
  });
  const start = (target, plot, stock) => ({
    action: 'expansionStart', target, stock,
    expansion: {building: target, fromLevel: 0, startedAt: serverTimestamp(), plot},
  });
  const cost = {food: 210, wood: 230, stone: 250};
  await assertFails(updateDoc(doc(member, path), start('academy', 1, cost)));
  await assertFails(updateDoc(city, start('academy', 6, cost)));
  await assertFails(updateDoc(city, start('academy', 1, {food: 300, wood: 300, stone: 300})));
  await assertSucceeds(updateDoc(city, start('academy', 1, cost)));
  await assertFails(updateDoc(city, {
    action: 'upgradeStart', target: 'hall', stock: {food: 30, wood: 90, stone: 150},
    upgrade: {building: 'hall', fromLevel: 2, startedAt: serverTimestamp()},
  }));
  const finish = (plot) => ({
    action: 'expansionFinish', target: 'academy', expansion: deleteField(),
    levels: {...levels, academy: 1}, plots: {academy: plot},
  });
  await assertFails(updateDoc(city, finish(1)));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path), {
      'expansion.startedAt': new Date(Date.now() - 31000),
    });
  });
  await assertFails(updateDoc(city, finish(2)));
  await assertSucceeds(updateDoc(doc(member, path), finish(1)));
  const nextCost = {food: 120, wood: 160, stone: 200};
  await assertFails(updateDoc(city, start('market', 1, nextCost)));
  await assertFails(updateDoc(city, start('market', 6, nextCost)));
  await assertFails(updateDoc(city, start('hospital', 2, nextCost)));
  await assertFails(updateDoc(doc(member, path), start('hospital', 6, nextCost)));
  await assertSucceeds(updateDoc(city, start('hospital', 6, nextCost)));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path), {
      'expansion.startedAt': new Date(Date.now() - 31000),
    });
  });
  await assertSucceeds(updateDoc(city, {
    action: 'expansionFinish', target: 'hospital', expansion: deleteField(),
    'levels.hospital': 1, 'plots.hospital': 6,
  }));
  const finalCost = {food: 30, wood: 90, stone: 150};
  await assertFails(updateDoc(city, start('ironMine', 8, finalCost)));
  await assertFails(updateDoc(city, start('wall', 7, finalCost)));
  await assertSucceeds(updateDoc(city, start('market', 2, finalCost)));
  assert.equal((await getDoc(city)).data().levels.warehouse, 1);
});

test('tribe city validates creation, resource collection, building tiers and resource-backed training of 100000 troops', async () => {
  const tribe = 'tribes/city-tribe';
  const path = tribe + '/game/city';
  const leader = testEnv.authenticatedContext('city-leader').firestore();
  const member = testEnv.authenticatedContext('city-member').firestore();
  const city = doc(leader, path);
  const joinState = {
    levels: {hall: 1, barracks: 1, warehouse: 1, farm: 1, lumberyard: 1, quarry: 1, stable: 1, workshop: 1},
    units: {infantry: 0, archers: 0, cavalry: 0, catapults: 0},
    stock: {food: 300, wood: 300, stone: 300},
    lastHarvestAt: serverTimestamp(),
    action: 'found', target: '',
  };
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), tribe), {name: 'مدينة الاختبار', leaderUid: 'city-leader', memberUids: ['city-member']});
  });
  await assertFails(setDoc(city, joinState));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), tribe + '/game/setup'), {castle: 1, soldiers: [5]});
  });
  await assertFails(setDoc(doc(member, path), joinState));
  await assertSucceeds(setDoc(city, joinState));
  await assertSucceeds(getDoc(doc(member, path)));

  const startUpgrade = (target, fromLevel, food, wood, stone) => ({
    target, stock: {food, wood, stone}, action: 'upgradeStart',
    upgrade: {building: target, fromLevel, startedAt: serverTimestamp()},
  });
  const finishUpgrade = (target, levels) => ({
    target, levels, action: 'upgradeFinish', upgrade: deleteField(),
  });
  const ageUpgrade = (seconds) => testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path), {
      'upgrade.startedAt': new Date(Date.now() - seconds * 1000),
    });
  });
  const collect = (food, wood, stone) => ({
    target: '', lastHarvestAt: serverTimestamp(), action: 'harvest', stock: {food, wood, stone},
  });
  await assertFails(updateDoc(city, collect(365, 355, 345)));
  const marker = 'worldCastles/city-tribe';
  await assertFails(setDoc(doc(leader, marker), {name: 'مدينة الاختبار', castle: 1, hallLevel: 20}));
  await assertSucceeds(setDoc(doc(leader, marker), {name: 'مدينة الاختبار', castle: 1, hallLevel: 1}));
  await assertFails(updateDoc(city, startUpgrade('stable', 1, 210, 230, 250)));
  await assertFails(updateDoc(city, {target: 'cavalry', action: 'train',
    units: {...joinState.units, cavalry: 10}, stock: {food: 268, wood: 288, stone: 300}}));
  const hall2 = {...joinState.levels, hall: 2};
  await assertFails(updateDoc(city, {target: 'hall', levels: hall2,
    action: 'upgrade', stock: {food: 210, wood: 230, stone: 250}}));
  await assertFails(updateDoc(doc(member, path), startUpgrade('hall', 1, 210, 230, 250)));
  await assertSucceeds(updateDoc(city, startUpgrade('hall', 1, 210, 230, 250)));
  assert.equal((await getDoc(city)).data().levels.hall, 1);
  await assertFails(updateDoc(city, startUpgrade('hall', 1, 120, 160, 200)));
  await assertFails(updateDoc(city, finishUpgrade('hall', hall2)));
  await ageUpgrade(31);
  await assertFails(updateDoc(city, finishUpgrade('hall', hall2)));
  const guest = testEnv.authenticatedContext('city-guest').firestore();
  const untrusted = writeBatch(guest);
  untrusted.update(doc(guest, path), finishUpgrade('hall', hall2));
  untrusted.update(doc(guest, marker), {hallLevel: 2});
  await assertFails(untrusted.commit());
  const finish = writeBatch(member);
  finish.update(doc(member, path), finishUpgrade('hall', hall2));
  finish.update(doc(member, marker), {hallLevel: 2});
  await assertSucceeds(finish.commit());
  assert.equal((await getDoc(doc(guest, marker))).data().hallLevel, 2);
  await assertFails(updateDoc(doc(member, marker), {hallLevel: 3}));
  await assertSucceeds(updateDoc(city, startUpgrade('stable', 1, 120, 160, 200)));
  await ageUpgrade(31);
  await assertSucceeds(updateDoc(city, finishUpgrade('stable', {...hall2, stable: 2})));
  await assertSucceeds(updateDoc(city, {target: 'cavalry', action: 'train',
    units: {...joinState.units, cavalry: 10}, stock: {food: 88, wood: 148, stone: 200}}));

  const offer = {action: 'trade', target: 'food', stock: {food: 128, wood: 98, stone: 200}};
  await assertFails(updateDoc(doc(member, path), offer));
  await assertFails(updateDoc(city, {...offer, stock: {...offer.stock, food: 129}}));
  await assertSucceeds(updateDoc(city, offer));
  await assertFails(updateDoc(city, offer));
  await assertFails(updateDoc(city, startUpgrade('hall', 2, -52, -42, 100)));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path), {
      stock: {food: 300, wood: 300, stone: 300},
    });
  });
  await assertSucceeds(updateDoc(city, startUpgrade('hall', 2, 120, 160, 200)));
  const hall3 = {...hall2, hall: 3, stable: 2};
  const finishHallThree = () => {
    const batch = writeBatch(leader);
    batch.update(city, finishUpgrade('hall', hall3));
    batch.update(doc(leader, marker), {hallLevel: 3});
    return batch.commit();
  };
  await ageUpgrade(31);
  await assertFails(finishHallThree());
  await ageUpgrade(61);
  await assertSucceeds(finishHallThree());


  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path), {
      levels: {...hall2, hall: 3, barracks: 3, workshop: 2, archeryRange: 1},
      units: {...joinState.units, infantry: 280, archers: 10},
      stock: {food: 730, wood: 710, stone: 720},
      lastHarvestAt: new Date(0),
    });
  });
  await assertFails(updateDoc(city, collect(795, 765, 765)));
  await assertFails(updateDoc(city, {action: 'trade', target: 'food',
    stock: {food: 770, wood: 660, stone: 720}}));
  await assertSucceeds(updateDoc(city, collect(750, 750, 750)));
  await assertSucceeds(updateDoc(city, {
    action: 'train', target: 'catapults',
    units: {...joinState.units, infantry: 280, archers: 10, catapults: 10},
    stock: {food: 732, wood: 726, stone: 736},
  }));
  await assertSucceeds(updateDoc(city, {
    action: 'train', target: 'archers',
    units: {...joinState.units, infantry: 280, archers: 20, catapults: 10},
    stock: {food: 712, wood: 714, stone: 736},
  }));

  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path), {
      stock: {food: 200002, wood: 50001, stone: 100},
    });
  });
  const bulk = {
    action: 'train', target: 'infantry',
    units: {...joinState.units, infantry: 100280, archers: 20, catapults: 10},
    stock: {food: 2, wood: 1, stone: 100},
  };
  await assertFails(updateDoc(city, {...bulk, stock: {...bulk.stock, food: 3}}));
  await assertFails(updateDoc(city, {...bulk,
    units: {...bulk.units, infantry: 100282}}));
  await assertFails(updateDoc(doc(member, path), bulk));
  await assertSucceeds(updateDoc(city, bulk));
  await assertFails(updateDoc(city, {...bulk, units: {...bulk.units, infantry: 100281},
    stock: {food: 0, wood: 1, stone: 100}}));
  await assertSucceeds(updateDoc(city, {...bulk, units: {...bulk.units, infantry: 100281},
    stock: {food: 0, wood: 0, stone: 100}}));

});

test('new troop keys require their buildings and elite academy unlocks at hall 20', async () => {
  const id = 'elite-training';
  const uid = 'elite-training-leader';
  const path = 'tribes/' + id + '/game/city';
  const client = testEnv.authenticatedContext(uid).firestore();
  const seed = fn => testEnv.withSecurityRulesDisabled((context) => fn(context.firestore()));
  const units = {infantry: 9, archers: 0, cavalry: 0, catapults: 0};
  const stock = {food: 300, wood: 300, stone: 300};
  const city = doc(client, path);
  await seed(async (db) => {
    await setDoc(doc(db, 'tribes/' + id), {leaderUid: uid});
    await setDoc(doc(db, path), {levels: {hall: 19, barracks: 2, warehouse: 1}, units, stock});
  });
  const expansion = {
    action: 'expansionStart', target: 'eliteAcademy',
    expansion: {building: 'eliteAcademy', fromLevel: 0, startedAt: serverTimestamp(), plot: 4},
    stock: {food: 210, wood: 230, stone: 250},
  };
  await assertFails(updateDoc(city, expansion));
  await seed(db => updateDoc(doc(db, path), {'levels.hall': 20}));
  await assertSucceeds(updateDoc(city, expansion));
  await seed(db => updateDoc(doc(db, path), {'expansion.startedAt': new Date(Date.now() - 31000)}));
  await assertSucceeds(updateDoc(city, {
    action: 'expansionFinish', target: 'eliteAcademy', 'levels.eliteAcademy': 1,
    plots: {eliteAcademy: 4}, expansion: deleteField(),
  }));
  await assertFails(updateDoc(city, {
    action: 'train', target: 'royalGuard', units: {...units, royalGuard: 10},
    stock: {food: 90, wood: 156, stone: 202},
  }));
  await assertSucceeds(updateDoc(city, {
    action: 'train', target: 'armoredGuard', units: {...units, armoredGuard: 10},
    stock: {food: 140, wood: 200, stone: 230},
  }));
});

test('tribe world registers real castles and enforces private timed scouts and verified attacks', async () => {
  const origin = 'world-origin';
  const target = 'world-target';
  const leader = testEnv.authenticatedContext('world-leader').firestore();
  const guest = testEnv.authenticatedContext('world-guest').firestore();
  const missionPath = 'tribes/' + origin + '/game/mission';
  const cityPath = (id) => 'tribes/' + id + '/game/city';
  const setup = (id) => 'tribes/' + id + '/game/setup';
  const marker = (id) => 'worldCastles/' + id;
  const army = {infantry: 0, archers: 20, cavalry: 10, catapults: 10};
  const defense = {infantry: 10, archers: 0, cavalry: 0, catapults: 0};
  const stock = {food: 300, wood: 200, stone: 100};
  const seed = async (callback) => testEnv.withSecurityRulesDisabled(
    async (context) => callback(context.firestore()),
  );
  await seed(async (db) => {
    await setDoc(doc(db, 'tribeMemberships/world-leader'), {tribeId: origin});
    for (const [id, uid, units] of [[origin, 'world-leader', army], [target, 'world-rival', defense]]) {
      await setDoc(doc(db, 'tribes/' + id), {name: id, leaderUid: uid, memberUids: [uid]});
      await setDoc(doc(db, setup(id)), {castle: 2});
      await setDoc(doc(db, cityPath(id)), {stock, units, levels: {hall: 2}});
    }
    await setDoc(doc(db, marker(target)), {name: target, castle: 2});
  });
  await assertFails(setDoc(doc(guest, marker(origin)), {name: origin, castle: 2}));
  await assertFails(setDoc(doc(leader, marker(origin)), {name: origin, castle: 1}));
  await assertFails(setDoc(doc(leader, marker(origin)), {name: origin, castle: 2, skin: 3}));
  await assertSucceeds(setDoc(doc(leader, marker(origin)), {name: origin, castle: 2}));
  await assertFails(updateDoc(doc(leader, marker(origin)), {skin: 3}));
  await seed((db) => updateDoc(doc(db, marker(origin)), {skin: 3}));
  await assertSucceeds(setDoc(doc(leader, marker(origin)),
    {name: origin, castle: 2, hallLevel: 2}, {merge: true}));
  await assertFails(setDoc(doc(leader, marker(origin)), {name: origin, castle: 2, hallLevel: 2}));
  assert.equal((await assertSucceeds(getDoc(doc(guest, marker(origin))))).data().skin, 3);
  await assertFails(updateDoc(doc(leader, marker(origin)), {
    relocationTile: '1-1', relocationSpent: 0,
  }));
  await assertFails(setDoc(doc(leader, 'castleRelocationTiles/1-1'), {tribeId: origin}));
  await assertFails(getDoc(doc(leader, cityPath(target))));
  const mission = doc(leader, missionPath);
  const projection = doc(leader, 'worldMarches/' + origin);
  const guestProjection = doc(guest, projection.path);
  const scout = {target, sentAt: serverTimestamp(), mode: 'scout', state: 'marching', units: {}};
  await assertSucceeds(setDoc(mission, scout));
  assert.equal((await assertSucceeds(getDoc(guestProjection))).exists(), false);
  await assertFails(getDoc(doc(leader, cityPath(target))));
  const report = {state: 'resolved', report: {units: 10, stock}};
  await assertFails(updateDoc(mission, report));
  await seed((db) => updateDoc(doc(db, missionPath), {sentAt: new Date(Date.now() - 25000)}));
  await assertSucceeds(getDoc(doc(leader, cityPath(target))));
  const protectedBag = 'tribes/' + target + '/castleBags/city';
  await seed((db) => setDoc(doc(db, protectedBag), {
    effects: {antiScout: {end: Date.now() + 60000}},
  }));
  await assertFails(getDoc(doc(leader, cityPath(target))));
  await assertFails(updateDoc(mission, report));
  await seed((db) => updateDoc(doc(db, protectedBag), {
    effects: {antiScout: {end: Date.now() - 1000}},
  }));
  await assertSucceeds(getDoc(doc(leader, cityPath(target))));
  await assertFails(getDoc(doc(guest, cityPath(target))));
  await assertFails(updateDoc(mission, {state: 'resolved', report: {units: 5, stock}}));
  await assertSucceeds(updateDoc(mission, report));
  await assertFails(getDoc(doc(leader, cityPath(target))));
  await assertFails(getDoc(doc(guest, missionPath)));

  const selected = {cavalry: 8, catapults: 2};
  const attack = {...scout, mode: 'attack', units: selected};
  await assertFails(setDoc(mission, attack));
  const publicAttack = {target, units: selected, sentAt: serverTimestamp()};
  await assertFails(setDoc(guestProjection, publicAttack));
  await assertFails(setDoc(projection, publicAttack));
  const dispatch = (data, units = selected) => {
    const batch = writeBatch(leader);
    batch.set(mission, {...attack, units});
    batch.update(doc(leader, cityPath(origin)), {
      action: 'march', target, stock: {...stock, food: 285},
    });
    if (data) batch.set(projection, data);
    return batch.commit();
  };
  await assertFails(dispatch());
  await assertFails(dispatch({...publicAttack, units: army}));
  for (const units of [{}, {cavalry: -1}, {cavalry: 11}, {cavalry: 1.5},
                       {unknown: 1}, {royalGuard: 1}]) {
    await assertFails(dispatch({...publicAttack, units}, units));
  }
  await assertFails(dispatch({...publicAttack, report: {stock}}));
  await assertSucceeds(dispatch(publicAttack));
  const visible = await assertSucceeds(getDocs(query(collection(guest, 'worldMarches'),
    where('sentAt', '>', new Date(Date.now() - 80000)))));
  assert.equal(visible.size, 1);
  assert.deepEqual(visible.docs[0].data().units, selected);
  assert.deepEqual(Object.keys(visible.docs[0].data()).sort(), ['sentAt', 'target', 'units']);
  await assertFails(getDoc(doc(testEnv.unauthenticatedContext().firestore(), projection.path)));
  await assertFails(deleteDoc(projection));
  await assertFails(updateDoc(mission, {state: 'resolved', victory: true}));
  const fire = doc(leader, 'castleFires/' + target);
  const sentAt = new Date(Date.now() - 61000);
  await seed((db) => updateDoc(doc(db, missionPath), {sentAt}));
  const ignition = {origin, sentAt, startedAt: serverTimestamp()};
  await assertFails(setDoc(fire, ignition));
  await assertFails(updateDoc(mission, {state: 'resolved', victory: false}));
  const forged = writeBatch(leader);
  forged.update(mission, {state: 'resolved', victory: true});
  forged.set(fire, ignition);
  await assertFails(forged.commit());

  await seed(async (db) => {
    await updateDoc(doc(db, missionPath), {state: 'resolved', victory: true});
    await setDoc(doc(db, fire.path), {...ignition, startedAt: new Date()});
  });
  assert.equal((await assertSucceeds(getDoc(doc(guest, fire.path)))).exists(), true);
  await assertFails(deleteDoc(fire));
  const defender = testEnv.authenticatedContext('world-rival').firestore();
  await assertSucceeds(deleteDoc(doc(defender, fire.path)));
  assert.equal((await assertSucceeds(getDoc(doc(guest, fire.path)))).exists(), false);
  await assertSucceeds(getDoc(guestProjection));
  await assertFails(setDoc(mission, scout));
  await seed((db) => updateDoc(doc(db, missionPath), {sentAt: new Date(Date.now() - 91000)}));
  await assertSucceeds(setDoc(mission, scout));
});

test('room appearance designs require an active 30-day entitlement and owner visibility', async () => {
  const owner = testEnv.authenticatedContext('appearance-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('appearance-member').firestore();
  const other = testEnv.authenticatedContext('appearance-other').firestore();
  const subscription = 'roomAppearanceSubscriptions/appearance-member';
  const config = 'appConfig/roomAppearances';
  const selection = doc(member, subscription);
  const inbox = 'users/appearance-member/settings/inbox';
  const inboxSelection = doc(member, inbox);

  await assertFails(getDoc(doc(other, inbox)));
  await assertFails(setDoc(doc(other, inbox), {design: 1}));
  await assertFails(setDoc(inboxSelection, {design: 5}));
  await assertFails(setDoc(inboxSelection, {design: 2}));
  await assertSucceeds(setDoc(inboxSelection, {design: 1}));

  await assertFails(setDoc(selection, {activatedAt: serverTimestamp()}));
  await assertFails(setDoc(doc(member, config), {visible: false}));
  await assertSucceeds(setDoc(doc(owner, subscription), {activatedAt: serverTimestamp()}));
  await assertFails(getDoc(doc(other, subscription)));
  await assertSucceeds(setDoc(inboxSelection, {design: 5}));
  await assertFails(setDoc(inboxSelection, {design: 5, activatedAt: serverTimestamp()}));
  await assertFails(updateDoc(selection, {design: 8}));
  await assertSucceeds(updateDoc(selection, {design: 6}));
  await assertFails(updateDoc(selection, {design: 2, activatedAt: serverTimestamp()}));

  await assertSucceeds(setDoc(doc(owner, config), {visible: false}));
  await assertFails(updateDoc(selection, {design: 2}));
  await assertFails(setDoc(inboxSelection, {design: 5}));
  await assertSucceeds(setDoc(inboxSelection, {design: 7}));
  await assertSucceeds(setDoc(doc(owner, config), {visible: true}));
  await assertSucceeds(updateDoc(selection, {design: 2}));

  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), subscription), {
      activatedAt: Timestamp.fromMillis(Date.now() - 31 * 86400000),
    });
  });
  await assertFails(updateDoc(selection, {design: 7}));
  await assertFails(setDoc(inboxSelection, {design: 5}));
  await assertSucceeds(setDoc(inboxSelection, {design: 1}));
  await assertSucceeds(updateDoc(doc(owner, subscription), {activatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(selection, {design: 7}));
});

test('only the owner manages subscription tiers and members can activate free tiers', async () => {
  const uid = 'tier-member';
  const owner = testEnv.authenticatedContext('tier-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext(uid).firestore();
  const stranger = testEnv.authenticatedContext('tier-stranger').firestore();
  const catalog = (db) => doc(db, 'appConfig', 'subscriptionTiers');
  const plan = (db) => doc(db, 'roomAppearanceSubscriptions', uid);
  const profile = (db) => doc(db, 'profileAppearances', uid);
  const settings = {
    basic: {name: 'عادي', mode: 'free'},
    standard: {name: 'متوسط', mode: 'subscription'},
    strong: {name: 'قوي', mode: 'free'},
  };
  const activate = (db, tierId) => setDoc(
    plan(db), {activatedAt: serverTimestamp(), tierId}, {merge: true},
  );

  await assertFails(activate(member, 'basic'));
  await assertFails(setDoc(catalog(member), settings));
  await assertFails(setDoc(catalog(owner), {...settings, strong: {name: '  ', mode: 'free'}}));
  await assertSucceeds(setDoc(catalog(owner), settings));
  assert.equal((await getDoc(catalog(member))).data().standard.name, 'متوسط');
  await assertFails(activate(stranger, 'basic'));
  await assertFails(activate(member, 'standard'));
  await assertFails(activate(member, 'invalid'));
  await assertSucceeds(activate(member, 'basic'));
  await assertFails(activate(member, 'strong'));
  await assertSucceeds(activate(owner, 'standard'));

  const expired = Timestamp.fromMillis(Date.now() - 31 * 86400000);
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await updateDoc(plan(db), {activatedAt: expired, design: 6});
    await setDoc(profile(db), {activatedAt: expired, design: 2});
  });

  const visibility = doc(owner, 'appConfig', 'roomAppearances');
  await assertSucceeds(setDoc(visibility, {visible: false}));
  await assertFails(activate(member, 'basic'));
  await assertSucceeds(setDoc(visibility, {visible: true}));

  const renewal = writeBatch(member);
  renewal.update(plan(member), {activatedAt: serverTimestamp(), tierId: 'strong'});
  renewal.update(profile(member), {activatedAt: serverTimestamp()});
  await assertSucceeds(renewal.commit());
  const renewed = (await getDoc(plan(member))).data();
  assert.equal(renewed.tierId, 'strong');
  assert.equal(renewed.design, 6);
  assert.ok(renewed.activatedAt.isEqual((await getDoc(profile(member))).data().activatedAt));
});

test('room rankings accept only valid current-member symbolic gifts', async () => {
  const path = 'rooms/gift-ranking-test';
  const sender = testEnv.authenticatedContext('ranking-sender').firestore();
  const outsider = testEnv.authenticatedContext('ranking-outsider').firestore();
  const gift = {
    senderUid: 'ranking-sender',
    recipientUid: 'ranking-recipient',
    gift: '🌹',
    createdAt: serverTimestamp(),
  };
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, path), {
      hostId: 'ranking-sender',
      visibility: 'private',
      active: true,
      memberIds: ['ranking-sender', 'ranking-recipient'],
    });
    for (const uid of ['ranking-sender', 'ranking-recipient']) {
      await setDoc(doc(db, `${path}/participants/${uid}`), {lastSeenAt: Timestamp.now()});
    }
  });
  const event = doc(sender, `${path}/symbolicGifts/gift1`);
  await assertFails(setDoc(event, {...gift, recipientUid: 'ranking-sender'}));
  await assertFails(setDoc(event, {...gift, recipientUid: 'ranking-outsider'}));
  await assertFails(setDoc(event, {...gift, senderUid: 'ranking-recipient'}));
  await assertFails(setDoc(event, {...gift, gift: 'coins'}));
  await assertFails(setDoc(doc(outsider, event.path), {...gift, senderUid: 'ranking-outsider'}));
  await assertSucceeds(setDoc(event, gift));
  await assertFails(updateDoc(event, {gift: '👑'}));
  await assertFails(getDocs(query(collection(outsider, `${path}/symbolicGifts`), limit(200))));
  const visible = await assertSucceeds(getDocs(query(collection(sender, `${path}/symbolicGifts`), limit(200))));
  assert.equal(visible.size, 1);
});

test('room tracking requests notify only the owner and open mode needs no approval', async () => {
  const owner = 'tracking-modes-owner';
  const viewer = 'tracking-modes-viewer';
  const profile = 'publicProfiles/' + owner;
  const location = 'roomLocations/' + owner;
  const followers = 'roomTracking/' + owner + '/followers';
  const grant = followers + '/' + viewer;
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, profile), {
      uid: owner, roomTrackingMode: 'request', roomTrackingAllowed: true, roomTrackingConsentVersion: 1,
    });
    await setDoc(doc(db, 'rooms/tracking-modes-room'), {visibility: 'public', active: true});
    await setDoc(doc(db, 'rooms/tracking-modes-room/participants/' + owner), {uid: owner});
  });
  const a = testEnv.authenticatedContext(owner).firestore();
  const b = testEnv.authenticatedContext(viewer).firestore();
  const request = () => ({
    status: 'pending', version: 1, requestedAt: serverTimestamp(),
  });
  const notices = (db) => query(collection(db, followers),
    where('version', '==', 1), where('status', '==', 'pending'));
  await assertSucceeds(setDoc(doc(a, location), {
    roomId: 'tracking-modes-room', sessionId: 'session', updatedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(doc(b, grant), {...request(), status: 'following'}));
  await assertSucceeds(setDoc(doc(b, grant), request()));
  assert.equal((await assertSucceeds(getDocs(notices(a)))).size, 1);
  await assertFails(getDocs(notices(b)));
  await assertFails(getDoc(doc(b, location)));
  await assertSucceeds(updateDoc(doc(a, grant), {status: 'approved'}));
  assert.equal((await assertSucceeds(getDocs(notices(a)))).size, 0);
  await assertSucceeds(getDoc(doc(b, location)));
  await assertFails(updateDoc(doc(a, profile), {roomTrackingMode: 'open'}));
  await assertSucceeds(updateDoc(doc(a, profile), {
    roomTrackingMode: 'open', roomTrackingConsentVersion: 2,
  }));
  await assertFails(getDoc(doc(b, location)));
  await assertSucceeds(setDoc(doc(b, grant), {status: 'following', version: 2}));
  await assertSucceeds(getDoc(doc(b, location)));
  await assertSucceeds(updateDoc(doc(a, profile), {
    roomTrackingMode: 'request', roomTrackingConsentVersion: 3,
  }));
  await assertFails(getDoc(doc(b, location)));
  await assertSucceeds(setDoc(doc(b, grant), {...request(), version: 3}));
  await assertSucceeds(updateDoc(doc(a, grant), {status: 'rejected'}));
  await assertFails(deleteDoc(doc(b, grant)));
  await assertFails(setDoc(doc(b, grant), {...request(), version: 3}));
  await assertFails(getDoc(doc(b, location)));
});

test('only a new delivered room gift can appear in a profile without exposing its origin', async () => {
  const room = 'profile-gift-test';
  const senderUid = 'profile-gift-sender';
  const recipientUid = 'profile-gift-recipient';
  const sender = testEnv.authenticatedContext(senderUid).firestore();
  const viewer = testEnv.authenticatedContext('profile-gift-viewer').firestore();
  const anonymous = testEnv.unauthenticatedContext().firestore();
  const profilePath = `receivedProfileGifts/${recipientUid}/gifts`;
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'rooms', room), {
      hostId: senderUid, visibility: 'private', active: true,
      memberIds: [senderUid, recipientUid],
    });
    for (const uid of [senderUid, recipientUid]) {
      await setDoc(doc(db, 'rooms', room, 'participants', uid), {
        lastSeenAt: Timestamp.now(),
      });
    }
  });

  const publicGift = (gift) => ({gift, createdAt: serverTimestamp()});
  const stage = (id, gift, {receiptGift = gift, receiptOwner = recipientUid} = {}) => {
    const batch = writeBatch(sender);
    batch.set(doc(sender, 'rooms', room, 'symbolicGifts', id), {
      senderUid, recipientUid, ...publicGift(gift),
    });
    batch.set(doc(sender, 'profileGiftOrigins', id), {roomId: room});
    batch.set(doc(sender, 'receivedProfileGifts', receiptOwner, 'gifts', id),
      publicGift(receiptGift));
    return batch;
  };
  await assertFails(setDoc(doc(sender, profilePath, 'forged'), publicGift('🚗')));
  await assertFails(stage('wrong-gift', '🌹', {receiptGift: '🚗'}).commit());
  await assertFails(stage('wrong-member', '🚗', {receiptOwner: senderUid}).commit());
  await assertSucceeds(stage('rose', '🌹').commit());
  await assertSucceeds(stage('car', '🚗').commit());
  await assertFails(stage('car', '🚗').commit());

  const gifts = await assertSucceeds(getDocs(query(collection(viewer, profilePath), limit(6))));
  assert.deepEqual(gifts.docs.map((gift) => gift.data().gift).sort(), ['🌹', '🚗'].sort());
  assert.deepEqual(Object.keys(gifts.docs[0].data()).sort(), ['createdAt', 'gift']);
  await assertFails(getDoc(doc(viewer, 'profileGiftOrigins', 'car')));
  await assertFails(getDoc(doc(viewer, 'rooms', room, 'symbolicGifts', 'car')));
  await assertFails(getDocs(query(collection(anonymous, profilePath), limit(6))));
  await assertFails(updateDoc(doc(sender, profilePath, 'car'), {gift: '🌹'}));
});

test('only the app owner can grant a custom title and emblem on an existing member profile', async () => {
  const uid = 'badge-recipient';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'publicProfiles', uid), {uid});
  });
  const owner = testEnv.authenticatedContext('badge-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext(uid).firestore();
  const viewer = testEnv.authenticatedContext('badge-viewer').firestore();
  const anonymous = testEnv.unauthenticatedContext().firestore();
  const path = `profileBadges/${uid}/awards`;
  const expected = {title: 'فنان العود', icon: '🎵', awardedAt: serverTimestamp()};

  await assertFails(setDoc(doc(member, path, 'self'), expected));
  await assertFails(setDoc(doc(viewer, path, 'fake'), expected));
  await assertFails(setDoc(doc(owner, 'profileBadges/missing/awards/award'), expected));
  await assertFails(setDoc(doc(owner, path, 'empty'), {...expected, title: ' '}));
  await assertFails(setDoc(doc(owner, path, 'long'), {...expected, title: 'a'.repeat(41)}));
  await assertFails(setDoc(doc(owner, path, 'unknown-icon'), {...expected, icon: 'unknown'}));
  await assertFails(setDoc(doc(owner, path, 'two-icons'), {
    ...expected, iconBytes: Bytes.fromUint8Array(Uint8Array.of(1)),
  }));
  await assertFails(setDoc(doc(owner, path, 'large'), {
    title: 'فنان', awardedAt: serverTimestamp(),
    iconBytes: Bytes.fromUint8Array(new Uint8Array(65537)),
  }));
  await assertSucceeds(setDoc(doc(owner, path, 'music'), expected));
  await assertSucceeds(setDoc(doc(owner, path, 'custom'), {
    title: 'شخصية مشهورة', awardedAt: serverTimestamp(),
    iconBytes: Bytes.fromUint8Array(Uint8Array.of(1, 2, 3)),
  }));
  await assertFails(updateDoc(doc(member, path, 'music'), {title: 'تعديل'}));
  await assertFails(deleteDoc(doc(viewer, path, 'music')));
  assert.equal((await assertSucceeds(getDoc(doc(member, path, 'music')))).data().title, 'فنان العود');
  assert.equal((await assertSucceeds(getDocs(collection(viewer, path)))).size, 2);
  await assertFails(getDocs(collection(anonymous, path)));
});

test('profile designs 2, 3 and 4 require the member’s active appearance subscription', async () => {
  const uid = 'profile-appearance-member';
  const owner = testEnv.authenticatedContext('profile-appearance-owner', {roqksaOwner: true}).firestore();
  const subscriber = testEnv.authenticatedContext(uid).firestore();
  const viewer = testEnv.authenticatedContext('profile-appearance-viewer').firestore();
  const subscriptionPath = `roomAppearanceSubscriptions/${uid}`;
  const appearancePath = `profileAppearances/${uid}`;
  const style = doc(subscriber, appearancePath);
  const subscription = doc(owner, subscriptionPath);
  const config = doc(owner, 'appConfig/roomAppearances');

  await assertFails(setDoc(style, {design: 2, activatedAt: serverTimestamp()}));
  await assertSucceeds(setDoc(subscription, {activatedAt: serverTimestamp()}));
  const {activatedAt} = (await getDoc(subscription)).data();
  await assertFails(setDoc(style, {design: 3, activatedAt: serverTimestamp()}));
  await assertFails(setDoc(style, {design: 5, activatedAt}));
  await assertFails(setDoc(doc(viewer, appearancePath), {design: 2, activatedAt}));
  for (const design of [2, 3, 4]) {
    await assertSucceeds(setDoc(style, {design, activatedAt}));
  }
  assert.equal((await assertSucceeds(getDoc(doc(viewer, appearancePath)))).data().design, 4);
  await assertFails(getDoc(doc(viewer, subscriptionPath)));
  await assertFails(updateDoc(doc(owner, appearancePath), {activatedAt: serverTimestamp()}));

  const renewal = writeBatch(owner);
  renewal.update(subscription, {activatedAt: serverTimestamp()});
  renewal.update(doc(owner, appearancePath), {activatedAt: serverTimestamp()});
  await assertSucceeds(renewal.commit());
  assert.equal((await getDoc(doc(viewer, appearancePath))).data().design, 4);

  await assertSucceeds(setDoc(config, {visible: false}));
  await assertFails(updateDoc(style, {design: 2}));
  await assertSucceeds(setDoc(config, {visible: true}));
  const expired = Timestamp.fromMillis(Date.now() - 31 * 86400000);
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), subscriptionPath), {activatedAt: expired});
  });
  await assertFails(setDoc(style, {design: 2, activatedAt: expired}));
  await assertSucceeds(deleteDoc(style));
});


test('Last Chair is owner-assigned and enforces timed rounds, queue order and one ballot per attendee', async () => {
  const room = 'last-chair-test';
  const globalRevision = 'A'.repeat(20);
  const roomRevision = 'B'.repeat(20);
  const turn = 'C'.repeat(20);
  const nextTurn = 'D'.repeat(20);
  const host = testEnv.authenticatedContext('chairHost').firestore();
  const viewer = testEnv.authenticatedContext('chairViewer').firestore();
  const outsider = testEnv.authenticatedContext('chairOutsider').firestore();
  const owner = testEnv.authenticatedContext('chairOwner', {roqksaOwner: true}).firestore();
  const state = (db) => doc(db, 'rooms', room, 'lastChair', 'current');
  const config = (db) => doc(db, 'appConfig/lastChair');
  const assigned = (db) => doc(db, 'lastChairRooms', room);

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'rooms', room), {
      active: true, visibility: 'private', hostId: 'chairHost', memberIds: ['chairHost', 'chairViewer'],
    });
    for (const uid of ['chairHost', 'chairViewer']) {
      await setDoc(doc(db, 'rooms', room, 'participants', uid), {lastSeenAt: serverTimestamp()});
    }
  });
  const round = {
    globalRevision, roomRevision, turn, contestant: 'chairHost', queue: [],
    phase: 'speaking', startedAt: serverTimestamp(), prompt: 'بع لنا جوال ما يشحن', keep: 0, change: 0,
  };
  await assertFails(setDoc(state(host), round));
  await assertFails(setDoc(config(host), {enabled: true, revision: globalRevision}));
  await assertSucceeds(setDoc(config(owner), {enabled: true, revision: globalRevision}));
  await assertFails(setDoc(assigned(host), {enabled: true, revision: roomRevision, name: room}));
  await assertSucceeds(setDoc(assigned(owner), {enabled: true, revision: roomRevision, name: room}));
  await assertFails(setDoc(state(viewer), {...round, contestant: 'chairViewer'}));
  await assertSucceeds(setDoc(state(host), round));
  await assertFails(getDoc(state(outsider)));
  await assertFails(updateDoc(state(viewer), {queue: ['chairOutsider']}));
  await assertSucceeds(updateDoc(state(viewer), {queue: ['chairViewer']}));
  await assertFails(updateDoc(state(viewer), {phase: 'voting', startedAt: serverTimestamp()}));

  const ageClock = async (seconds) => testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(state(context.firestore()), {
      startedAt: Timestamp.fromMillis(Date.now() - seconds * 1000),
    });
  });
  await ageClock(61);
  await assertSucceeds(updateDoc(state(viewer), {phase: 'voting', startedAt: serverTimestamp()}));
  const ballot = (db, uid) => doc(db, 'rooms', room, 'lastChair', 'current', 'ballots', turn + '_' + uid);
  const vote = (db, uid) => {
    const batch = writeBatch(db);
    batch.set(ballot(db, uid), {choice: 'change'});
    batch.update(state(db), {change: increment(1)});
    return batch.commit();
  };
  await assertFails(updateDoc(state(viewer), {change: increment(1)}));
  await assertFails(vote(host, 'chairHost'));
  await assertSucceeds(vote(viewer, 'chairViewer'));
  await assertFails(vote(viewer, 'chairViewer'));
  await assertFails(getDoc(ballot(host, 'chairViewer')));

  await ageClock(16);
  await assertSucceeds(updateDoc(state(viewer), {phase: 'result', startedAt: serverTimestamp()}));
  await assertFails(setDoc(state(host), {...round, turn: nextTurn}));
  await assertSucceeds(setDoc(state(host), {...round, turn: nextTurn, contestant: 'chairViewer'}));
  await assertSucceeds(setDoc(assigned(owner), {enabled: false, revision: 'E'.repeat(20), name: room}));
  await assertFails(updateDoc(state(host), {queue: ['chairHost']}));
  await assertSucceeds(setDoc(assigned(owner), {enabled: true, revision: 'F'.repeat(20), name: room}));
  await assertFails(updateDoc(state(host), {queue: ['chairHost']}));
  await assertSucceeds(setDoc(state(host), {...round, roomRevision: 'F'.repeat(20)}));
});


test('room games allow spectators and automatically start at the selected player count', async () => {
  const roomId = 'carrom-test';
  const alice = testEnv.authenticatedContext('carromA').firestore();
  const bob = testEnv.authenticatedContext('carromB').firestore();
  const chris = testEnv.authenticatedContext('carromC').firestore();
  const dana = testEnv.authenticatedContext('carromD').firestore();
  const outsider = testEnv.authenticatedContext('carromX').firestore();
  const table = (db) => doc(db, 'rooms', roomId, 'carrom', 'live');
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'rooms', roomId), {active: true, visibility: 'private',
      hostId: 'carromA', memberIds: ['carromA', 'carromB', 'carromC', 'carromD']});
    for (const uid of ['carromA', 'carromB', 'carromC', 'carromD']) {
      await setDoc(doc(db, 'rooms', roomId, 'participants', uid), {lastSeenAt: serverTimestamp()});
    }
  });

  const lobby = {
    id: 'N'.repeat(20), owner: 'carromA', phase: 'lobby', target: 2,
    seats: {s0: '', s1: '', s2: '', s3: ''}, shots: [], updatedAt: serverTimestamp(),
  };
  const update = (db, values) => updateDoc(table(db), {
    ...values, updatedAt: serverTimestamp(),
  });
  const sit = (db, seat, uid, phase = 'lobby') => update(db, {
    ['seats.' + seat]: uid, phase,
  });
  const viewer = (db, uid) => doc(db, 'rooms', roomId, 'carrom', 'live', 'viewers', uid);
  const seen = {matchId: lobby.id, seenAt: serverTimestamp()};
  await assertFails(setDoc(table(outsider), {...lobby, owner: 'carromX'}));
  await assertSucceeds(setDoc(table(alice), lobby));
  await assertFails(getDoc(table(outsider)));
  await assertSucceeds(getDoc(table(bob)));
  await assertSucceeds(setDoc(viewer(chris, 'carromC'), seen));
  await assertFails(setDoc(viewer(chris, 'carromB'), seen));
  await assertFails(setDoc(viewer(outsider, 'carromX'), seen));
  await assertSucceeds(update(alice, {target: 4}));
  await assertFails(update(bob, {target: 3}));
  await assertSucceeds(sit(alice, 's0', 'carromA'));
  await assertFails(sit(alice, 's1', 'carromA'));
  await assertSucceeds(update(alice, {'seats.s0': '', 'seats.s1': 'carromA'}));
  await assertFails(update(alice, {phase: 'playing'}));
  await assertFails(sit(bob, 's1', 'carromB'));
  await assertSucceeds(sit(bob, 's3', 'carromB'));
  await assertSucceeds(sit(chris, 's0', 'carromC'));
  await assertFails(sit(dana, 's2', 'carromD'));
  await assertSucceeds(sit(dana, 's2', 'carromD', 'playing'));
  await assertFails(sit(chris, 's0', ''));

  await assertSucceeds(update(alice, {phase: 'closed'}));
  await assertFails(setDoc(table(alice), {...lobby, id: 'O'.repeat(20), physics: 99}));
  await assertSucceeds(setDoc(table(alice), {...lobby, id: 'O'.repeat(20), physics: 2}));
  await assertFails(update(alice, {physics: 1}));
  await assertSucceeds(sit(alice, 's1', 'carromA'));
  await assertFails(sit(bob, 's3', 'carromB'));
  await assertSucceeds(sit(bob, 's3', 'carromB', 'playing'));
  await assertSucceeds(getDoc(table(chris)));
  await assertFails(sit(chris, 's0', 'carromC'));

  const shot = {x: 160, dx: 15, dy: -64};
  const pass = {x: 0, dx: 0, dy: 0};
  const shots = (db, value) => updateDoc(table(db), {shots: value, updatedAt: serverTimestamp()});
  await assertFails(shots(bob, [shot]));
  await assertFails(shots(alice, [{...shot, x: 900}]));
  await assertFails(shots(alice, [pass]));
  await assertSucceeds(shots(alice, [shot]));
  await assertFails(shots(alice, [shot, shot]));
  await assertFails(shots(bob, [pass, shot]));
  await assertFails(shots(chris, [shot, pass]));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(table(context.firestore()), {updatedAt: Timestamp.fromMillis(Date.now() - 31_000)});
  });
  await assertFails(shots(bob, [shot, shot]));
  await assertSucceeds(shots(alice, [shot, pass]));
  await assertSucceeds(shots(alice, [shot, pass, shot]));
  await assertFails(updateDoc(table(chris), {phase: 'closed', updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(table(bob), {phase: 'closed', updatedAt: serverTimestamp()}));
  await assertSucceeds(setDoc(table(bob), {...lobby, id: 'P'.repeat(20), owner: 'carromB'}));

  const match = (db, game) => doc(db, 'rooms', roomId, 'roomGames', game);
  const changeGame = (db, game, values) => updateDoc(match(db, game), {
    ...values, updatedAt: serverTimestamp(),
  });
  for (const game of ['ludo', 'jackarooWild', 'jackaroo', 'candy', 'quiz', 'bubbles']) {
    await assertSucceeds(setDoc(match(alice, game), lobby));
    await assertSucceeds(getDoc(match(chris, game)));
    await assertFails(getDoc(match(outsider, game)));
  }
  await assertFails(setDoc(match(alice, 'unknown'), lobby));
  const pool = (db, values) => changeGame(db, 'eightBall', values);
  await assertFails(setDoc(match(outsider, 'eightBall'), lobby));
  await assertSucceeds(setDoc(match(alice, 'eightBall'), lobby));
  await assertFails(pool(alice, {target: 4}));
  await assertFails(pool(alice, {'seats.s2': 'carromA'}));
  await assertFails(pool(outsider, {'seats.s0': 'outsider'}));
  await assertSucceeds(pool(alice, {'seats.s0': 'carromA'}));
  await assertSucceeds(pool(bob, {'seats.s1': 'carromB', phase: 'playing'}));
  const breakShot = {dx: 800, dy: 0};
  await assertFails(pool(bob, {shots: [breakShot]}));
  await assertFails(pool(chris, {shots: [breakShot]}));
  await assertFails(pool(outsider, {shots: [breakShot]}));
  await assertFails(pool(alice, {shots: [{dx: 1001, dy: 0}]}));
  await assertSucceeds(pool(alice, {shots: [breakShot]}));
  await assertSucceeds(pool(bob, {shots: [breakShot, {dx: -510, dy: 155}]}));

  await assertSucceeds(changeGame(alice, 'candy', {'seats.s0': 'carromA'}));
  await assertSucceeds(changeGame(bob, 'candy', {'seats.s2': 'carromB', phase: 'playing'}));
  await assertFails(changeGame(chris, 'candy', {shots: [{choice: 0}]}));
  await assertFails(changeGame(alice, 'candy', {shots: [{choice: 6}]}));
  await assertSucceeds(changeGame(alice, 'candy', {shots: [{choice: 5}]}));

  await assertSucceeds(changeGame(alice, 'candy', {phase: 'closed'}));
  const battle = {...lobby, id: 'C'.repeat(20), battle: 2};
  await assertFails(setDoc(match(alice, 'candy'), {...battle, battleStartedAt: serverTimestamp()}));
  await assertSucceeds(setDoc(match(alice, 'candy'), battle));
  await assertFails(changeGame(alice, 'candy', {target: 3}));
  await assertSucceeds(changeGame(alice, 'candy', {'seats.s0': 'carromA'}));
  const startBattle = {'seats.s2': 'carromB', phase: 'playing'};
  await assertFails(changeGame(bob, 'candy', startBattle));
  await assertSucceeds(changeGame(bob, 'candy', {...startBattle, battleStartedAt: serverTimestamp()}));
  const candy = (db, shot) => changeGame(db, 'candy', {shots: [shot]});
  await assertFails(candy(alice, {from: 7, to: 8, target: 1}));
  await assertFails(candy(alice, {from: 26, to: 27, target: 0}));
  await assertFails(candy(alice, {from: 26, to: 27, target: 5}));
  await assertFails(candy(bob, {from: 26, to: 27, target: 0}));
  await assertSucceeds(candy(alice, {from: 27, to: 27, target: 1}));
  await assertFails(changeGame(bob, 'candy', {battleStartedAt: serverTimestamp()}));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(match(context.firestore(), 'candy'), {
      battleStartedAt: Timestamp.fromMillis(Date.now() - 91_000),
    });
  });
  await assertFails(changeGame(bob, 'candy', {
    shots: [{from: 27, to: 27, target: 1}, {from: 26, to: 27, target: 0}],
  }));

});

test('only the owner can publish seven valid coin packages and a scheduled offer', async () => {
  const owner = testEnv.authenticatedContext('coin-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('coin-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const shop = (db) => doc(db, 'appConfig', 'coinStore');
  const packages = [500, 1000, 3000, 10000, 20000, 50000, 100000]
    .map((coins, index) => ({coins, priceHalalas: index * 500}));
  const offer = {
    enabled: true,
    title: 'عروض الجمعة',
    packageIndex: 4,
    discount: 20,
    startsAt: Timestamp.fromMillis(100000),
    endsAt: Timestamp.fromMillis(200000),
  };
  const catalog = {packages, offer, updatedAt: serverTimestamp()};
  await assertFails(setDoc(shop(member), catalog));
  await assertFails(setDoc(shop(owner), {...catalog, packages: packages.slice(0, 6)}));
  await assertFails(setDoc(shop(owner), {...catalog, packages: [
    ...packages.slice(0, 6), {...packages[6], priceHalalas: -1},
  ]}));
  await assertFails(setDoc(shop(owner), {...catalog, offer: {...offer, discount: 100}}));
  await assertFails(setDoc(shop(owner), {...catalog, offer: {...offer, endsAt: offer.startsAt}}));
  await assertSucceeds(setDoc(shop(owner), catalog));
  const published = await assertSucceeds(getDoc(shop(member)));
  assert.equal(published.data().offer.title, 'عروض الجمعة');
  await assertFails(getDoc(shop(guest)));
  await assertFails(updateDoc(shop(member), {'offer.enabled': false, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(shop(owner), {'offer.enabled': false, updatedAt: serverTimestamp()}));
});

test('VIP grants and colors are owner-controlled and a manual grant does not unlock frames', async () => {
  const owner = testEnv.authenticatedContext('vip-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('vip-member').firestore();
  const other = testEnv.authenticatedContext('vip-other').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const profile = (db) => doc(db, 'publicProfiles', 'vip-member');
  const color = (db, level) => doc(db, 'vipColors', String(level));

  await assertSucceeds(setDoc(profile(member), {uid: 'vip-member', giftsCount: 0, postsCount: 0}));
  await assertFails(updateDoc(profile(member), {vipFrameEquipped: true}));
  await assertFails(updateDoc(profile(member), {vipLevel: 1}));
  await assertFails(updateDoc(profile(owner), {vipLevel: 18}));
  await assertFails(updateDoc(profile(owner), {vipLevel: 3, vipFrameEquipped: true}));
  await assertSucceeds(updateDoc(profile(owner), {vipLevel: 3}));
  await assertFails(updateDoc(profile(other), {vipFrameEquipped: true}));
  await assertFails(updateDoc(profile(member), {vipFrameEquipped: true}));
  assert.equal((await getDoc(profile(other))).data().vipLevel, 3);
  await assertSucceeds(updateDoc(profile(owner), {vipLevel: 17}));
  await assertFails(updateDoc(profile(member), {vipFrameEquipped: true}));
  await assertSucceeds(updateDoc(profile(owner), {vipLevel: 0}));
  assert.equal((await getDoc(profile(other))).data().vipLevel, 0);
  await assertFails(updateDoc(profile(member), {vipFrameEquipped: true}));

  await assertFails(setDoc(color(member, 3), {rgb: 0xffddaa}));
  await assertFails(setDoc(color(owner, 20), {rgb: 0}));
  await assertFails(setDoc(color(member, 18), {rgb: 0}));
  await assertSucceeds(setDoc(color(owner, 18), {rgb: 0xFFB84C}));
  await assertSucceeds(setDoc(color(owner, 19), {rgb: 0x87DFFF}));
  await assertFails(setDoc(color(owner, 3), {rgb: 0x1000000}));
  await assertSucceeds(setDoc(color(owner, 3), {rgb: 0xffddaa}));
  assert.equal((await assertSucceeds(getDoc(color(member, 3)))).data().rgb, 0xffddaa);
  await assertFails(getDoc(color(guest, 3)));
  await assertFails(getDocs(collection(guest, 'vipColors')));
  const palette = await assertSucceeds(getDocs(collection(member, 'vipColors')));
  assert.equal(palette.docs.find((entry) => entry.id === '3').data().rgb, 0xffddaa);

});


test('only the owner can review top-ups and approved credits are immutable', async () => {
  const uid = 'top-up-member';
  const owner = testEnv.authenticatedContext('top-up-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext(uid).firestore();
  const stranger = testEnv.authenticatedContext('top-up-stranger').firestore();
  const settings = (db) => doc(db, 'appConfig', 'coinTopUp');
  const order = (db, id = 'valid-order') => doc(db, 'coinTopUpOrders', id);
  const profile = (db) => doc(db, 'publicProfiles', uid);
  const progress = (db) => doc(db, 'vipChargingProgress', uid);
  const config = (db) => doc(db, 'appConfig', 'vipCharging');
  const thresholds = Array.from({length: 17}, (_, i) => (i + 1) * 200);
  const nameEffects = Array.from({length: 17}, (_, i) => 'effect:' + (i + 1));
  const vipConfig = {thresholds, nameEffects};

  await assertSucceeds(setDoc(doc(owner, 'appConfig/coinPurchaseMode'), {mode: 'paid'}));

  await assertSucceeds(setDoc(profile(member), {uid, giftsCount: 0, postsCount: 0}));
  await assertFails(setDoc(config(member), vipConfig));
  await assertFails(setDoc(config(owner), {...vipConfig, thresholds: [...thresholds].reverse()}));
  await assertFails(setDoc(config(owner), {...vipConfig, nameEffects: ['owner', ...nameEffects.slice(1)]}));
  await assertSucceeds(setDoc(config(owner), vipConfig));
  await assertFails(updateDoc(profile(member), {chargeVipLevel: 17}));

  await assertFails(setDoc(settings(member), {instructions: 'unauthorized'}));
  await assertSucceeds(setDoc(settings(owner), {instructions: 'Contact the owner.'}));
  await assertSucceeds(getDoc(settings(member)));
  await assertSucceeds(setDoc(doc(owner, 'appConfig', 'coinStore'), {
    packages: Array.from({length: 7}, (_, i) => ({coins: 500 * (i + 1), priceHalalas: 1001})),
    offer: {
      enabled: true, title: 'Offer', packageIndex: 0, discount: 25,
      startsAt: Timestamp.fromMillis(Date.now() - 60000),
      endsAt: Timestamp.fromMillis(Date.now() + 60000),
    },
    updatedAt: serverTimestamp(),
  }));

  const draft = {
    uid, packageIndex: 0, coins: 500, priceHalalas: 751,
    reference: '', status: 'pending', createdAt: serverTimestamp(),
  };
  await assertFails(setDoc(order(member, 'wrong-price'), {...draft, priceHalalas: 750}));
  await assertFails(setDoc(order(member, 'wrong-coins'), {...draft, coins: 900}));
  await assertFails(setDoc(order(member, 'wrong-user'), {...draft, uid: 'top-up-stranger'}));
  await assertFails(setDoc(order(member, 'false-approval'), {...draft, status: 'approved'}));
  await assertSucceeds(setDoc(order(member), draft));
  await assertSucceeds(getDoc(order(member)));
  await assertFails(getDoc(order(stranger)));
  const approval = {status: 'approved', reviewedAt: serverTimestamp()};
  await assertFails(updateDoc(order(member), approval));
  await assertFails(updateDoc(order(owner), {...approval, coins: 800}));
  await assertFails(updateDoc(order(owner), {...approval, vipCounted: true}));

  function approveWithProgress(total, level) {
    const batch = writeBatch(owner);
    batch.update(order(owner), {...approval, vipCounted: true});
    batch.set(progress(owner), {total, orderId: 'valid-order'});
    if (level != null) batch.update(profile(owner), {chargeVipLevel: level});
    return batch.commit();
  }

  await assertFails(approveWithProgress(700, 3));
  await assertFails(approveWithProgress(500, null));
  await assertFails(approveWithProgress(500, 1));
  await assertSucceeds(approveWithProgress(500, 2));
  await assertFails(approveWithProgress(1000, 5));
  await assertFails(updateDoc(order(owner), {status: 'rejected', reviewedAt: serverTimestamp()}));
  await assertFails(getDoc(progress(stranger)));
  assert.equal((await getDoc(progress(member))).data().total, 500);
  assert.equal((await getDoc(profile(stranger))).data().chargeVipLevel, 2);
  await assertSucceeds(updateDoc(profile(member), {vipFrameEquipped: true}));
  await assertSucceeds(updateDoc(profile(owner), {vipLevel: 4}));
  await assertFails(updateDoc(profile(owner), {vipLevel: 0, vipFrameEquipped: false}));
  await assertSucceeds(updateDoc(profile(owner), {vipLevel: 0}));
  assert.equal((await getDoc(profile(member))).data().vipFrameEquipped, true);

  const historicId = 'historic-approved';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(order(context.firestore(), historicId), {
      ...draft, coins: 650, status: 'approved', reviewedAt: serverTimestamp(),
    });
  });
  const importHistoric = (total) => {
    const batch = writeBatch(owner);
    batch.update(order(owner, historicId), {vipCounted: true});
    batch.set(progress(owner), {total, orderId: historicId});
    batch.update(profile(owner), {chargeVipLevel: 5});
    return batch.commit();
  };
  await assertSucceeds(importHistoric(1150));
  await assertFails(importHistoric(1800));
  assert.equal((await getDoc(profile(stranger))).data().chargeVipLevel, 5);

  const data = (await getDoc(order(member))).data();
  assert.equal(data.status, 'approved');
  assert.equal(data.coins, 500);
});

test('reaction packs follow the owner free list and active room subscriptions', async () => {
  const uid = 'sticker-user';
  const partner = 'sticker-partner';
  const user = testEnv.authenticatedContext(uid).firestore();
  const owner = testEnv.authenticatedContext('sticker-owner', {roqksaOwner: true}).firestore();
  const room = 'rooms/sticker-room';
  const setting = (db) => doc(db, 'appConfig', 'roomReactions');
  const plan = (db) => doc(db, 'roomAppearanceSubscriptions', uid);
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, room), {hostId: 'sticker-owner', visibility: 'public', active: true});
    await setDoc(doc(db, room, 'participants', uid), {
      uid, displayName: 'Sticker user', seatIndex: 0, lastSeenAt: serverTimestamp(),
    });
    await setDoc(doc(db, room, 'participants', partner), {
      uid: partner, displayName: 'Sticker partner', seatIndex: 1, lastSeenAt: serverTimestamp(),
    });
  });

  let count = 0;
  const send = (reactionPack, extra = {}) =>
    setDoc(doc(user, room, 'reactions', 'sticker-' + ++count), {
      kind: 'reaction',
      senderId: uid,
      senderName: 'Sticker user',
      reactionPack,
      reactionSticker: 0,
      createdAt: serverTimestamp(),
      ...extra,
    });

  await assertSucceeds(send(1));
  await assertSucceeds(send(1, {reactionSticker: 12, targetId: partner}));
  await assertFails(send(1, {reactionSticker: 12}));
  await assertFails(send(1, {reactionSticker: 12, targetId: uid}));
  await assertFails(send(1, {reactionSticker: 12, targetId: 'missing'}));
  await assertFails(send(1, {targetId: partner}));
  await assertFails(send(1, {reactionSticker: 13}));
  await assertFails(send(2));
  await assertFails(setDoc(setting(user), {freePacks: [1, 2]}));
  await assertFails(setDoc(setting(owner), {freePacks: [1, 5]}));
  await assertSucceeds(setDoc(setting(owner), {freePacks: [3]}));
  await assertSucceeds(send(3));
  await assertFails(send(1));
  await assertFails(send(1, {reactionSticker: 12, targetId: partner}));
  await assertFails(send(3, {reactionSticker: 12, targetId: partner}));
  await assertFails(send(3, {senderId: 'sticker-owner'}));

  await assertSucceeds(setDoc(plan(owner), {activatedAt: serverTimestamp()}));
  await assertSucceeds(send(4));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(plan(context.firestore()), {
      activatedAt: Timestamp.fromMillis(Date.now() - 31 * 24 * 60 * 60 * 1000),
    });
  });
  await assertFails(send(4));
});

test('owners can name and revoke staff roles and delegate an audited VIP raise to one member', async () => {
  const ownerUid = 'staff-owner';
  const staffUid = 'limited-staff';
  const targetUid = 'staff-target';
  const otherUid = 'other-staff-target';
  const owner = testEnv.authenticatedContext(ownerUid, {roqksaOwner: true}).firestore();
  const staff = testEnv.authenticatedContext(staffUid).firestore();
  const roleRef = (db) => doc(db, 'appStaff', staffUid);
  const profile = (db, uid) => doc(db, 'publicProfiles', uid);
  const audit = (db, id) => doc(db, 'ownerAudit', id);
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    for (const uid of [staffUid, targetUid, otherUid, ownerUid]) {
      await setDoc(profile(db, uid), {uid, displayName: uid, vipLevel: 1});
    }
  });
  const writeRole = (db, id, active) => {
    const batch = writeBatch(db);
    batch.set(roleRef(db), {
      ownerUid, title: 'نائب', active, vipLimit: active ? 5 : 0,
      vipTarget: active ? targetUid : null, auditId: id,
    });
    batch.update(profile(db, staffUid), {staffTitle: active ? 'نائب' : deleteField()});
    batch.set(audit(db, id), {
      actorUid: ownerUid, targetUid: staffUid, title: 'نائب',
      action: active ? 'saveStaffRole' : 'revokeStaffRole', createdAt: serverTimestamp(),
    });
    return batch.commit();
  };
  const raise = (target, previousLevel, level, id) => {
    const batch = writeBatch(staff);
    batch.update(profile(staff, target), {vipLevel: level, staffVipAuditId: id});
    batch.set(audit(staff, id), {
      action: 'raiseStaffVip', actorUid: staffUid, targetUid: target,
      previousLevel, level, createdAt: serverTimestamp(),
    });
    return batch.commit();
  };
  await assertFails(writeRole(staff, 'forged-role', true));
  await assertSucceeds(writeRole(owner, 'create-role', true));
  await assertSucceeds(getDoc(roleRef(staff)));
  await assertFails(getDoc(doc(staff, 'appStaff', otherUid)));
  await assertFails(updateDoc(profile(staff, targetUid), {vipLevel: 4}));
  await assertFails(raise(otherUid, 1, 4, 'wrong-target'));
  await assertFails(raise(targetUid, 1, 6, 'over-limit'));
  await assertFails(raise(staffUid, 1, 5, 'self-raise'));
  await assertFails(raise(targetUid, 2, 4, 'false-previous-level'));
  await assertSucceeds(raise(targetUid, 1, 4, 'verified-raise'));
  await assertSucceeds(getDoc(audit(owner, 'verified-raise')));
  await assertFails(getDoc(audit(staff, 'verified-raise')));
  await assertFails(deleteDoc(audit(owner, 'verified-raise')));
  await assertFails(raise(targetUid, 4, 3, 'lowering-level'));
  await assertSucceeds(writeRole(owner, 'revoke-role', false));
  await assertFails(raise(targetUid, 4, 5, 'after-revocation'));
});

test('app staff room permissions are independent and cannot alter room ranks', async () => {
  const uid = 'delegated-room-staff';
  const target = 'delegated-room-member';
  const owner = 'delegated-app-owner';
  const host = 'delegated-room-host';
  const room = 'rooms/delegated-room-permissions';
  const staff = testEnv.authenticatedContext(uid).firestore();
  const control = (member) => doc(staff, room, 'moderation', member);
  const participant = doc(staff, room, 'participants', target);
  const grant = doc(staff, room, 'micGrants', target);
  const flags = (muted, kicked, role = 'member') => ({
    role, muted, kicked, updatedAt: serverTimestamp(),
  });
  const assign = (roomPermissions, active = true) => testEnv.withSecurityRulesDisabled(
    async (context) => setDoc(doc(context.firestore(), 'appStaff', uid), {
      ownerUid: owner, title: 'مشرف', active, vipLimit: 0, vipTarget: null, roomPermissions,
    }),
  );
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const seed = context.firestore();
    await setDoc(doc(seed, room), {hostId: host, active: true, visibility: 'public', memberIds: []});
    await setDoc(doc(seed, participant.path), {uid: target, seatIndex: 1});
    await setDoc(doc(seed, grant.path), {uid: target, seatIndex: 1, active: true});
  });
  const kick = () => {
    const batch = writeBatch(staff);
    batch.set(control(target), flags(false, true));
    batch.delete(participant);
    batch.delete(grant);
    return batch.commit();
  };
  await assign(['mute']);
  await assertFails(kick());
  await assertFails(updateDoc(participant, {seatIndex: deleteField()}));
  await assertFails(setDoc(control(target), flags(true, false, 'moderator')));
  await assertFails(setDoc(control(host), flags(true, false)));
  await assertFails(setDoc(control(owner), flags(true, false)));
  const mute = writeBatch(staff);
  mute.set(control(target), flags(true, false));
  mute.update(participant, {seatIndex: deleteField()});
  mute.delete(grant);
  await assertSucceeds(mute.commit());
  await assertFails(setDoc(control(target), flags(false, false)));
  await assign(['unmute']);
  await assertSucceeds(setDoc(control(target), flags(false, false)));
  await assign(['kick']);
  await assertFails(setDoc(control(target), flags(true, true)));
  await assertFails(setDoc(control(target), flags(false, true)));
  await assertSucceeds(kick());
  await assertFails(setDoc(control(target), flags(false, false)));
  await assign(['unkick']);
  await assertSucceeds(setDoc(control(target), flags(false, false)));
  await assign(['kick'], false);
  await assertFails(kick());
});

test('delegated mic requests and seat locks require the matching permission', async () => {
  const uid = 'mic-permission-staff';
  const target = 'mic-permission-target';
  const roomId = 'room-mic-permissions';
  const room = 'rooms/' + roomId;
  const staff = testEnv.authenticatedContext(uid).firestore();
  const req = doc(staff, room, 'micRequests', 'pending');
  const grant = doc(staff, room, 'micGrants', target);
  const seat = doc(staff, room, 'participants', target);
  const lock = (seats) => updateDoc(doc(staff, room), {lockedSeats: seats, updatedAt: serverTimestamp()});
  const assign = (flags) => testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'appStaff', uid), {
      active: true, ownerUid: 'owner-of-mic-staff', roomPermissions: flags,
    });
  });
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const seed = context.firestore();
    await setDoc(doc(seed, room), {
      active: true, visibility: 'public', hostId: 'host-of-mic-test',
      memberIds: [], seatCount: 12, lockedSeats: [],
    });
    await setDoc(doc(seed, req.path), {uid: target, seatIndex: 2, status: 'pending'});
    await setDoc(doc(seed, seat.path), {uid: target, lastSeenAt: serverTimestamp()});
  });
  await assign(['rejectMic', 'lockSeat']);
  await assertSucceeds(lock([1]));
  await assertFails(lock([]));
  await assertFails(lock([1, 2, 3]));
  const approved = {status: 'accepted', decidedAt: serverTimestamp()};
  const grantData = {
    uid: target, requestId: req.id, seatIndex: 2, active: true, grantedAt: serverTimestamp(),
  };
  await assertFails(updateDoc(req, approved));
  const approve = () => {
    const batch = writeBatch(staff);
    batch.update(req, approved);
    batch.set(grant, grantData);
    return batch.commit();
  };
  await assertFails(approve());
  await assign(['approveMic', 'unlockSeat']);
  await assertSucceeds(lock([]));
  await assertFails(lock([2]));
  await assertFails(updateDoc(req, {status: 'rejected', decidedAt: serverTimestamp()}));
  await assertFails(updateDoc(req, approved));
  await assertFails(setDoc(grant, grantData));
  await assertSucceeds(approve());
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), seat.path), {seatIndex: 2});
  });
  await assign(['removeMic']);
  await assertFails(deleteDoc(grant));
  await assertFails(deleteDoc(seat));
  const remove = writeBatch(staff);
  remove.update(seat, {seatIndex: deleteField()});
  remove.delete(grant);
  await assertSucceeds(remove.commit());
});

test('approval and rejection of top-ups cannot be interchanged by app staff', async () => {
  const uid = 'top-up-permission-staff';
  const member = 'top-up-permission-member';
  const staff = testEnv.authenticatedContext(uid).firestore();
  const order = doc(staff, 'coinTopUpOrders', 'delegated-top-up');
  const progress = doc(staff, 'vipChargingProgress', member);
  const assign = (flags) => testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'appStaff', uid), {
      active: true, ownerUid: 'owner-of-top-up-staff', roomPermissions: flags,
    });
  });
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), order.path), {
      uid: member, coins: 500, priceHalalas: 1000, status: 'pending', createdAt: serverTimestamp(),
    });
  });
  const approve = (total) => {
    const batch = writeBatch(staff);
    batch.update(order, {status: 'approved', vipCounted: true, reviewedAt: serverTimestamp()});
    batch.set(progress, {orderId: order.id, total});
    return batch.commit();
  };
  await assign(['rejectTopUp']);
  await assertSucceeds(getDocs(query(collection(staff, 'coinTopUpOrders'),
    where('status', '==', 'pending'), limit(100))));
  await assertFails(getDocs(collection(staff, 'coinTopUpOrders')));
  await assertFails(approve(500));
  await assign(['approveTopUp']);
  await assertFails(updateDoc(order, {status: 'rejected', reviewedAt: serverTimestamp()}));
  await assertFails(approve(501));
  await assertSucceeds(approve(500));
  await assertFails(approve(1000));
});

test('free store credits only the published package and can never move VIP', async () => {
  const uid = 'free-store-member';
  const member = testEnv.authenticatedContext(uid).firestore();
  const owner = testEnv.authenticatedContext('free-store-owner', {roqksaOwner: true}).firestore();
  const mode = (db) => doc(db, 'appConfig/coinPurchaseMode');
  const order = (db, id) => doc(db, 'coinTopUpOrders', id);
  const progress = (db) => doc(db, 'vipChargingProgress', uid);
  const draft = {
    uid, packageIndex: 0, coins: 500, priceHalalas: 0, reference: '',
    purchaseMode: 'free', status: 'approved', createdAt: serverTimestamp(),
  };
  const paid = {...draft, purchaseMode: 'paid', priceHalalas: 1001, status: 'pending'};
  await assertSucceeds(setDoc(doc(owner, 'appConfig/coinStore'), {
    packages: Array.from({length: 7}, (_, i) => ({coins: 500 * (i + 1), priceHalalas: 1001})),
    offer: {enabled: false, title: 'Standard', packageIndex: -1, discount: 10, startsAt: null, endsAt: null},
    updatedAt: serverTimestamp(),
  }));
  await assertFails(setDoc(mode(member), {mode: 'free'}));
  await assertFails(setDoc(mode(owner), {mode: 'other'}));
  await assertSucceeds(setDoc(mode(owner), {mode: 'free'}));
  await assertFails(setDoc(order(member, 'free-unpublished-amount'), {...draft, coins: 501}));
  await assertFails(setDoc(order(member, 'free-for-another'), {...draft, uid: 'another'}));
  await assertFails(setDoc(order(member, 'free-fake-vip'), {...draft, vipCounted: true}));
  await assertFails(setDoc(order(member, 'free-fake-payment'), {...draft, priceHalalas: 1}));
  await assertSucceeds(setDoc(order(member, 'free-valid'), draft));
  await assertFails(setDoc(order(member, 'paid-when-free'), paid));

  function creditFree() {
    const batch = writeBatch(owner);
    batch.update(order(owner, 'free-valid'), {vipCounted: true});
    batch.set(progress(owner), {total: 500, orderId: 'free-valid'});
    return batch.commit();
  }
  await assertFails(creditFree());
  await assertSucceeds(setDoc(mode(owner), {mode: 'paid'}));
  await assertFails(setDoc(order(member, 'free-when-paid'), draft));
  await assertFails(creditFree());
  await assertSucceeds(setDoc(order(member, 'paid-real-pending'), paid));
  await assertSucceeds(setDoc(mode(owner), {mode: 'free'}));
  const paused = writeBatch(owner);
  paused.update(order(owner, 'paid-real-pending'), {status: 'approved', vipCounted: true, reviewedAt: serverTimestamp()});
  paused.set(progress(owner), {total: 500, orderId: 'paid-real-pending'});
  await assertFails(paused.commit());
  assert.equal((await getDoc(progress(member))).exists(), false);
});

test('staff room promotion, chat limits and room closure are separately authorized', async () => {
  const uid = 'staff-chat-permission';
  const member = 'member-chat-permission';
  const room = 'rooms/staff-chat-permission';
  const staff = testEnv.authenticatedContext(uid).firestore();
  const memberDb = testEnv.authenticatedContext(member).firestore();
  const roomRef = doc(staff, room);
  const chat = doc(staff, room, 'staffChat', member);
  const assign = (flags) => testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'appStaff', uid), {
      active: true, ownerUid: 'owner-of-chat-staff', roomPermissions: flags,
    });
  });
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, room), {
      active: true, visibility: 'public', hostId: 'host-of-chat-test', memberIds: [],
    });
    await setDoc(doc(db, room, 'participants', member), {uid: member, displayName: 'Member'});
  });
  const patch = (data) => updateDoc(roomRef, {...data, updatedAt: serverTimestamp()});
  const message = (id) => setDoc(doc(memberDb, room, 'messages', id), {
    senderId: member, senderName: 'Member', text: 'Hello', createdAt: serverTimestamp(),
  });
  await assign(['pinRoom']);
  await assertSucceeds(patch({staffPinned: true}));
  await assertFails(patch({active: false}));
  await assign(['warnMember']);
  await assertSucceeds(setDoc(chat, {warnedAt: serverTimestamp()}, {merge: true}));
  await assertFails(setDoc(chat, {timeoutAt: serverTimestamp(), minutes: 5}, {merge: true}));
  await assertSucceeds(message('unblocked'));
  await assign(['chatTimeout']);
  await assertFails(setDoc(chat, {timeoutAt: serverTimestamp(), minutes: 600}, {merge: true}));
  await assertSucceeds(setDoc(chat, {timeoutAt: serverTimestamp(), minutes: 5}, {merge: true}));
  await assertFails(message('blocked'));
  await assign(['closeRoom']);
  await assertFails(patch({staffPinned: false}));
  await assertSucceeds(patch({active: false}));
  await assertFails(patch({active: true}));
});

test('the shared app palette accepts supported colors from the owner only', async () => {
  const owner = testEnv.authenticatedContext('app-palette-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('app-palette-member').firestore();
  const visitor = testEnv.unauthenticatedContext().firestore();
  const palette = (db) => doc(db, 'appConfig', 'appPalette');
  await assertSucceeds(setDoc(palette(owner), {palette: 'lavender'}));
  await assertSucceeds(getDoc(palette(visitor)));
  await assertFails(setDoc(palette(member), {palette: 'navy'}));
  await assertFails(setDoc(palette(owner), {palette: 'unsupported'}));
  await assertFails(setDoc(palette(owner), {palette: 'navy', extra: true}));
  await assertSucceeds(setDoc(palette(owner), {palette: 'navy'}));
});

test('only authorized admins may stop accounts, and stopped accounts lose app access', async () => {
  const owner = testEnv.authenticatedContext('safety-owner', { roqksaOwner: true }).firestore();
  const member = testEnv.authenticatedContext('safety-target').firestore();
  const outsider = testEnv.authenticatedContext('safety-outsider').firestore();
  const moderator = testEnv.authenticatedContext('safety-banning-staff').firestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'publicProfiles/safety-target'), { displayName: 'Member' });
    await setDoc(doc(db, 'publicProfiles/safety-owner'), { displayName: 'Owner' });
    await setDoc(doc(db, 'appStaff/safety-banning-staff'), {
      active: true, ownerUid: 'safety-owner', roomPermissions: ['manageAccountBans'],
    });
  });
  const banPath = 'accountBans/safety-target';
  const payload = (actorUid) => ({ actorUid, reason: 'Rule violation', createdAt: serverTimestamp() });
  await assertFails(setDoc(doc(outsider, banPath), payload('safety-outsider')));
  await assertFails(setDoc(doc(moderator, 'accountBans/safety-owner'), payload('safety-banning-staff')));
  await assertSucceeds(setDoc(doc(moderator, banPath), payload('safety-banning-staff')));
  await assertSucceeds(getDoc(doc(member, banPath)));
  await assertFails(getDoc(doc(outsider, banPath)));
  await assertFails(getDoc(doc(member, 'publicProfiles/safety-owner')));
  await assertFails(deleteDoc(doc(member, banPath)));
  await assertSucceeds(deleteDoc(doc(owner, banPath)));
  await assertSucceeds(getDoc(doc(member, 'publicProfiles/safety-owner')));
});

test('uploaded report evidence is immutable and visible only to the reporter and authorized reviewers', async () => {
  const reporter = testEnv.authenticatedContext('safety-reporter').firestore();
  const reviewer = testEnv.authenticatedContext('safety-reviewer').firestore();
  const target = testEnv.authenticatedContext('safety-report-target').firestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'publicProfiles/safety-report-target'), { displayName: 'Reported member' });
    await setDoc(doc(db, 'appStaff/safety-reviewer'), {
      active: true, ownerUid: 'safety-owner', roomPermissions: ['reviewReports'],
    });
  });
  const path = 'safetyReports/report-image-audio';
  const report = {
    reporterUid: 'safety-reporter', targetId: 'safety-report-target', targetKind: 'member',
    description: 'Report with evidence', status: 'open', photo: true, audio: true,
    createdAt: serverTimestamp(),
  };
  const bytes = Bytes.fromUint8Array(Uint8Array.from([1, 2, 3]));
  await assertFails(setDoc(doc(reporter, path), report));
  const batch = writeBatch(reporter);
  batch.set(doc(reporter, path), report);
  batch.set(doc(reporter, `${path}/evidence/photo`), { bytes, mime: 'image/png' });
  batch.set(doc(reporter, `${path}/evidence/audio`), { bytes, mime: 'audio/mpeg' });
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDoc(doc(reporter, `${path}/evidence/photo`)));
  await assertSucceeds(getDoc(doc(reviewer, `${path}/evidence/audio`)));
  await assertFails(getDoc(doc(target, `${path}/evidence/photo`)));
  await assertFails(getDoc(doc(target, path)));
  await assertFails(setDoc(doc(reporter, `${path}/evidence/photo`), { bytes, mime: 'image/jpeg' }));
  const decision = { status: 'resolved', reviewerUid: 'safety-reviewer', reviewedAt: serverTimestamp() };
  await assertFails(updateDoc(doc(reporter, path), decision));
  await assertSucceeds(updateDoc(doc(reviewer, path), decision));
});

test('observation access is individually delegated and confined to active public rooms', async () => {
  const owner = testEnv.authenticatedContext('safety-owner', { roqksaOwner: true }).firestore();
  const moderator = testEnv.authenticatedContext('safety-observer').firestore();
  const user = testEnv.authenticatedContext('safety-observer-user').firestore();
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'rooms/safety-public'), { visibility: 'public', active: true });
    await setDoc(doc(db, 'rooms/safety-private'), { visibility: 'private', active: true });
    await setDoc(doc(db, 'rooms/safety-closed'), { visibility: 'public', active: false });
    await setDoc(doc(db, 'appStaff/safety-observer'), {
      active: true, ownerUid: 'safety-owner', roomPermissions: ['observePublicRooms'],
    });
  });
  const payload = (observerUid) => ({ observerUid, createdAt: serverTimestamp() });
  await assertSucceeds(setDoc(doc(owner, 'roomReviews/safety-public/sessions/owner'), payload('safety-owner')));
  await assertSucceeds(setDoc(doc(moderator, 'roomReviews/safety-public/sessions/staff'), payload('safety-observer')));
  await assertFails(setDoc(doc(user, 'roomReviews/safety-public/sessions/user'), payload('safety-observer-user')));
  await assertFails(setDoc(doc(moderator, 'roomReviews/safety-private/sessions/staff'), payload('safety-observer')));
  await assertFails(setDoc(doc(moderator, 'roomReviews/safety-closed/sessions/staff'), payload('safety-observer')));
  await assertFails(getDoc(doc(user, 'roomReviews/safety-public/sessions/staff')));
  await assertSucceeds(getDoc(doc(owner, 'roomReviews/safety-public/sessions/staff')));
  await testEnv.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'rooms/safety-public/participants/safety-observer'), { lastSeenAt: serverTimestamp() });
  });
  await assertFails(setDoc(doc(moderator, 'roomReviews/safety-public/sessions/staff-again'), payload('safety-observer')));
});

test('only the owner can assign valid avatar frames across all VIP levels', async () => {
  const owner = testEnv.authenticatedContext('vip-frames-owner', { roqksaOwner: true }).firestore();
  const member = testEnv.authenticatedContext('vip-frames-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const config = (db) => doc(db, 'appConfig/vipAvatarFrames');
  const frames = Array.from({ length: 17 }, (_, index) => index + 1);

  await assertFails(setDoc(config(member), { frames }));
  await assertFails(setDoc(config(owner), { frames: frames.slice(0, 16) }));
  await assertFails(setDoc(config(owner), { frames: [21, ...frames.slice(1)] }));
  await assertFails(setDoc(config(member), { frames: [20, ...frames.slice(1)] }));
  await assertSucceeds(setDoc(config(owner), { frames: [20, ...frames.slice(1)] }));
  await assertSucceeds(setDoc(config(owner), { frames }));
  await assertFails(getDoc(config(guest)));
  assert.deepEqual((await assertSucceeds(getDoc(config(member)))).data().frames, frames);
  await assertFails(setDoc(config(member), { frames: [...frames].reverse() }));
  await assertSucceeds(setDoc(config(owner), { frames: Array(17).fill(17) }));
  await assertSucceeds(setDoc(config(owner), { frames: [...frames, 18, 19] }));
});

test('voice wave visibility and prices are independently editable by the owner', async () => {
  const owner = testEnv.authenticatedContext('wave-owner', { roqksaOwner: true }).firestore();
  const member = testEnv.authenticatedContext('wave-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const listing = (db, id = '200') => doc(db, 'voiceWaveListings', id);

  await assertFails(setDoc(listing(member), { visible: false }));
  await assertFails(setDoc(listing(member, '201'), { price: 0 }));
  await assertSucceeds(setDoc(listing(owner, '201'), { price: 0 }));
  await assertSucceeds(setDoc(listing(owner, '250'), { price: 250000 }));
  await assertSucceeds(setDoc(listing(owner, '255'), {
    dailyPrice: 0, weeklyPrice: 700, monthlyPrice: 2400,
  }));
  await assertSucceeds(setDoc(listing(owner, '255'), { dailyPrice: null }, { merge: true }));
  await assertFails(setDoc(listing(member, '255'), { dailyPrice: 1 }, { merge: true }));
  await assertFails(setDoc(listing(owner, '255'), { weeklyPrice: -1 }, { merge: true }));
  await assertFails(setDoc(listing(owner, '255'), { monthlyPrice: 1000000001 }, { merge: true }));
  await assertFails(setDoc(listing(owner, '256'), { dailyPrice: 0 }));
  await assertFails(setDoc(listing(owner, '001'), { price: 0 }));
  await assertFails(setDoc(listing(owner), { price: -1 }));
  await assertFails(setDoc(listing(owner), { price: '100' }));
  await assertFails(setDoc(listing(owner), { visible: 'true' }));
  await assertSucceeds(setDoc(listing(owner), { visible: false }, { merge: true }));
  await assertSucceeds(setDoc(listing(owner), { price: 1200 }, { merge: true }));
  await assertFails(getDoc(listing(guest)));
  assert.deepEqual((await assertSucceeds(getDoc(listing(member)))).data(),
    { visible: false, price: 1200 });
  await assertSucceeds(setDoc(listing(owner), { visible: true }, { merge: true }));
  assert.deepEqual((await assertSucceeds(getDoc(listing(member)))).data(),
    { visible: true, price: 1200 });
});

test('wave purchases appear in an inventory readable only by its owner', async () => {
  const ownerUid = 'wave-inventory-member';
  const owner = testEnv.authenticatedContext(ownerUid).firestore();
  const other = testEnv.authenticatedContext('wave-inventory-other').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const inventory = db => collection(db, 'voiceWavePurchases', ownerUid, 'waves');

  await testEnv.withSecurityRulesDisabled(async context => {
    await setDoc(doc(inventory(context.firestore()), '1'), {price: 50000});
    await setDoc(doc(inventory(context.firestore()), '2'), {price: 0});
  });
  const owned = await assertSucceeds(getDocs(inventory(owner)));
  assert.deepEqual(owned.docs.map(entry => entry.id), ['1', '2']);
  await assertFails(getDocs(inventory(other)));
  await assertFails(getDocs(inventory(guest)));
  await assertFails(setDoc(doc(inventory(owner), '3'), {price: 0}));
  await assertFails(deleteDoc(doc(inventory(owner), '1')));
});

test('profile photos are free for stills and animated writes respect owner pricing', async () => {
  const owner = testEnv.authenticatedContext('profile-photo-owner', { roqksaOwner: true }).firestore();
  const member = testEnv.authenticatedContext('profile-photo-member').firestore();
  const other = testEnv.authenticatedContext('profile-photo-other').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const config = (db) => doc(db, 'appConfig/profilePhotos');
  const photo = (db) => doc(db, 'profilePhotos/profile-photo-member');
  const sub = (db) => doc(db, 'profilePhotoSubscriptions/profile-photo-member');
  const still = Bytes.fromUint8Array(new Uint8Array([137, 80, 78, 71]));
  const animation = Bytes.fromUint8Array(new Uint8Array([71, 73, 70, 56]));
  const paid = {mode: 'subscription', price: 100};

  await assertFails(setDoc(config(member), paid));
  await assertFails(setDoc(config(owner), {...paid, price: 0}));
  await assertFails(setDoc(config(owner), {...paid, mode: 'bad'}));
  await assertSucceeds(setDoc(config(owner), {mode: 'free', price: 100}));
  await assertSucceeds(setDoc(photo(member), {still, animation}));
  await assertFails(setDoc(photo(other), {still}));
  await assertFails(getDoc(photo(guest)));
  await assertSucceeds(getDoc(photo(other)));
  await assertSucceeds(setDoc(config(owner), paid));
  await assertSucceeds(setDoc(photo(member), {still}));
  await assertFails(setDoc(photo(member), {still, animation}));
  await assertFails(setDoc(sub(member), {expiresAt: Timestamp.fromMillis(Date.now() + 120000)}));

  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(sub(context.firestore()), {expiresAt: Timestamp.fromMillis(Date.now() + 120000)});
  });
  await assertSucceeds(setDoc(photo(member), {still, animation}));
  await assertFails(setDoc(photo(member), {
    still, animation: Bytes.fromUint8Array(new Uint8Array(262145)),
  }));
});

test('resource markets are readable after sign-in and only the server can write them', async () => {
  const owner = testEnv.authenticatedContext('market-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('market-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const config = db => doc(db, 'appConfig', 'tribeMarkets');
  const market = db => doc(db, 'tribeMarkets', 'east-castle');
  const stock = {food: 10, wood: 0, stone: 0};
  const terms = {enabled: true, price: 20, days: 7};
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(config(db), terms);
    await setDoc(market(db), {stock});
  });
  assert.deepEqual((await assertSucceeds(getDoc(config(member)))).data(), terms);
  assert.deepEqual((await assertSucceeds(getDoc(market(member)))).data().stock, stock);
  await assertFails(getDoc(config(guest)));
  await assertFails(getDoc(market(guest)));
  await assertFails(setDoc(config(owner), {...terms, price: 0}));
  await assertFails(setDoc(market(owner), {stock: {...stock, food: 100}}));
  await assertFails(setDoc(market(member), {stock: {...stock, food: 100}}));
});


test('castle skin listings respect visibility and purchase records are private', async () => {
  const owner = testEnv.authenticatedContext('skin-owner', {roqksaOwner: true}).firestore();
  const buyer = testEnv.authenticatedContext('skin-buyer').firestore();
  const other = testEnv.authenticatedContext('skin-other').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const visiblePath = 'castleSkinListings/3';
  const hiddenPath = 'castleSkinListings/4';
  const purchasePath = 'castleSkinPurchases/skin-buyer/skins/3';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, visiblePath), {visible: true, price: 50});
    await setDoc(doc(db, hiddenPath), {visible: false, price: 40});
    await setDoc(doc(db, purchasePath), {price: 50});
  });
  const visible = await assertSucceeds(getDocs(query(collection(buyer, 'castleSkinListings'),
    where('visible', '==', true))));
  assert.deepEqual(visible.docs.map(entry => entry.id), ['3']);
  await assertSucceeds(getDoc(doc(owner, hiddenPath)));
  await assertFails(getDoc(doc(buyer, hiddenPath)));
  await assertFails(getDoc(doc(guest, visiblePath)));
  await assertSucceeds(getDocs(collection(buyer, 'castleSkinPurchases/skin-buyer/skins')));
  await assertFails(getDoc(doc(other, purchasePath)));
  await assertFails(setDoc(doc(buyer, purchasePath), {price: 0}));
  await assertFails(updateDoc(doc(owner, hiddenPath), {visible: true}));
});


test('only the owner can customize independent VIP room effect colors', async () => {
  const owner = testEnv.authenticatedContext('vip-room-visual-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('vip-room-visual-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const effect = (db, level = '6') => doc(db, 'vipRoomVisuals', level);
  await assertFails(setDoc(effect(member), {frame: 1}));
  await assertFails(setDoc(effect(owner, '5'), {frame: 1}));
  await assertFails(setDoc(effect(owner, '20'), {frame: 1}));
  await assertSucceeds(setDoc(effect(owner, '18'), {frame: 0xFFB84C}));
  await assertSucceeds(setDoc(effect(owner, '19'), {frame: 0x87DFFF}));
  await assertFails(setDoc(effect(owner), {bubble: 'FF00FF'}));
  await assertFails(setDoc(effect(owner), {frame: 16777216}));
  await assertFails(setDoc(effect(owner), {enabled: true}));
  await assertSucceeds(setDoc(effect(owner), {frame: 255}));
  await assertSucceeds(setDoc(effect(owner), {bubble: 0, wave: 16777215}, {merge: true}));
  await assertFails(getDoc(effect(guest)));
  assert.deepEqual((await assertSucceeds(getDoc(effect(member)))).data(),
    {frame: 255, bubble: 0, wave: 16777215});
  await assertSucceeds(getDocs(collection(member, 'vipRoomVisuals')));
});

test('castle ranks unlock exactly one independently upgradeable second city', async () => {
  const id = 'castle-rank-test';
  const tribe = 'tribes/' + id;
  const path = tribe + '/game/';
  const marker = 'worldCastles/' + id;
  const leader = testEnv.authenticatedContext('rank-leader').firestore();
  const member = testEnv.authenticatedContext('rank-member').firestore();
  const outsider = testEnv.authenticatedContext('rank-outsider').firestore();
  const levels = {hall: 1, barracks: 1, warehouse: 1, farm: 1, lumberyard: 1, quarry: 1, stable: 1, workshop: 1};
  const founding = () => ({
    levels, units: {infantry: 0, archers: 0, cavalry: 0, catapults: 0},
    stock: {food: 300, wood: 300, stone: 300}, lastHarvestAt: serverTimestamp(),
    action: 'found', target: '',
  });
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, tribe), {name: 'قبيلة الاختبار', leaderUid: 'rank-leader', memberUids: ['rank-member']});
    await setDoc(doc(db, path + 'setup'), {castle: 1, soldiers: [5]});
    await setDoc(doc(db, path + 'city'), {
      ...founding(), levels: {...levels, hall: 34},
      stock: {food: 6000, wood: 6000, stone: 6000},
    });
    await setDoc(doc(db, marker), {name: 'قبيلة الاختبار', castle: 1, hallLevel: 34});
  });

  const foundSecond = (db) => {
    const batch = writeBatch(db);
    batch.set(doc(db, path + 'secondCity'), founding());
    batch.update(doc(db, marker), {secondHallLevel: 1});
    return batch.commit();
  };
  await assertFails(foundSecond(leader));
  await assertFails(updateDoc(doc(leader, marker), {secondHallLevel: 1}));

  const begin = (db, city, level, food, wood, stone) => updateDoc(doc(db, path + city), {
    action: 'upgradeStart', target: 'hall',
    stock: {food, wood, stone},
    upgrade: {building: 'hall', fromLevel: level, startedAt: serverTimestamp()},
  });
  await assertSucceeds(begin(leader, 'city', 34, 2940, 3620, 4300));
  await assertFails(foundSecond(leader));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path + 'city'), {
      'upgrade.startedAt': new Date(Date.now() - 1021000),
    });
  });

  const finish = (db, city, hall, markerField) => {
    const batch = writeBatch(db);
    batch.update(doc(db, path + city), {
      action: 'upgradeFinish', target: 'hall', levels: {...levels, hall}, upgrade: deleteField(),
    });
    batch.update(doc(db, marker), {[markerField]: hall});
    return batch.commit();
  };
  await assertSucceeds(finish(member, 'city', 35, 'hallLevel'));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path + 'city'), {
      stock: {food: 6000, wood: 6000, stone: 6000},
    });
  });
  await assertFails(begin(leader, 'city', 35, 2850, 3550, 4250));
  await assertFails(foundSecond(member));
  await assertFails(setDoc(doc(leader, path + 'secondCity'), founding()));
  await assertSucceeds(foundSecond(leader));
  await assertFails(foundSecond(leader));
  await assertFails(setDoc(doc(leader, path + 'thirdCity'), founding()));
  await assertFails(getDoc(doc(outsider, path + 'secondCity')));
  await assertSucceeds(getDoc(doc(member, path + 'secondCity')));
  await assertSucceeds(begin(leader, 'secondCity', 1, 210, 230, 250));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await updateDoc(doc(context.firestore(), path + 'secondCity'), {
      'upgrade.startedAt': new Date(Date.now() - 31000),
    });
  });
  await assertFails(finish(member, 'secondCity', 2, 'hallLevel'));
  await assertSucceeds(finish(member, 'secondCity', 2, 'secondHallLevel'));
  assert.deepEqual((await getDoc(doc(member, marker))).data(),
    {name: 'قبيلة الاختبار', castle: 1, hallLevel: 35, secondHallLevel: 2});
});

test('only the app owner can gift, edit or revoke a named microphone wave', async () => {
  const uid = 'wave-recipient';
  const path = 'giftedMicWaves/' + uid;
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'publicProfiles/' + uid), {displayName: 'Wave'});
  });
  const owner = testEnv.authenticatedContext('wave-owner', {roqksaOwner: true}).firestore();
  const recipient = testEnv.authenticatedContext(uid).firestore();
  const listener = testEnv.authenticatedContext('wave-listener').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const gift = (text) => ({text, updatedAt: serverTimestamp()});
  await assertFails(setDoc(doc(recipient, path), gift('توهج')));
  await assertFails(setDoc(doc(owner, 'giftedMicWaves/missing-member'), gift('توهج')));
  await assertFails(setDoc(doc(owner, path), gift('سطر\nآخر')));
  await assertFails(setDoc(doc(owner, path), gift('   ')));
  await assertFails(setDoc(doc(owner, path), gift('أ'.repeat(25))));
  await assertSucceeds(setDoc(doc(owner, path), gift('همس الخليج')));
  assert.equal((await assertSucceeds(getDoc(doc(listener, path)))).data().text, 'همس الخليج');
  await assertFails(getDoc(doc(guest, path)));
  await assertFails(updateDoc(doc(listener, path), gift('موجة')));
  await assertSucceeds(updateDoc(doc(owner, path), gift('موجة')));
  await assertFails(deleteDoc(doc(recipient, path)));
  await assertSucceeds(deleteDoc(doc(owner, path)));
});

test('premium ID listings are readable after login and only written by the backend', async () => {
  const path = 'premiumIdListings/hams';
  const member = testEnv.authenticatedContext('premium-listing-member').firestore();
  const owner = testEnv.authenticatedContext('premium-listing-owner', {roqksaOwner: true}).firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  await testEnv.withSecurityRulesDisabled(context =>
    setDoc(doc(context.firestore(), path), {displayId: 'Hams', price: 80}));
  assert.equal((await assertSucceeds(getDoc(doc(member, path)))).data().price, 80);
  await assertFails(getDoc(doc(guest, path)));
  await assertFails(updateDoc(doc(member, path), {price: 0}));
  await assertFails(updateDoc(doc(owner, path), {price: 0}));
  await assertFails(deleteDoc(doc(owner, path)));
});

test('Jackaroo hands are private and only the server can change tables', async () => {
  const uid = 'jackaroo-alice';
  const other = 'jackaroo-bob';
  const room = 'jackaroo-private-room';
  await testEnv.withSecurityRulesDisabled(async context => {
    const db = context.firestore();
    await setDoc(doc(db, 'rooms', room), {
      active: true, visibility: 'private', hostId: uid, memberIds: [uid],
    });
    await setDoc(doc(db, 'rooms', room, 'jackaroo', 'live'), {state: '{}'});
    await setDoc(doc(db, 'rooms', room, 'jackaroo', 'live', 'hands', uid), {cards: '[]'});
    await setDoc(doc(db, 'jackarooTables', 'popular'), {state: '{}'});
    await setDoc(doc(db, 'jackarooTables', 'wild'), {state: '{}'});
    await setDoc(doc(db, 'jackarooTables', 'wild', 'hands', uid), {cards: '[]'});
    await setDoc(doc(db, 'rooms', room, 'jackaroo', 'wild'), {state: '{}'});
    await setDoc(doc(db, 'rooms', room, 'jackaroo', 'wild', 'hands', uid), {cards: '[]'});
    await setDoc(doc(db, 'jackarooTables', 'popular', 'hands', uid), {cards: '[]'});
    await setDoc(doc(db, 'jackarooSecrets', 'popular'), {state: '{}'});
  });
  const a = testEnv.authenticatedContext(uid).firestore();
  const b = testEnv.authenticatedContext(other).firestore();
  await assertSucceeds(getDoc(doc(b, 'jackarooTables', 'popular')));
  await assertSucceeds(getDoc(doc(a, 'jackarooTables', 'popular', 'hands', uid)));
  await assertFails(getDoc(doc(b, 'jackarooTables', 'popular', 'hands', uid)));
  await assertFails(getDocs(collection(a, 'jackarooTables', 'popular', 'hands')));
  await assertFails(getDoc(doc(a, 'jackarooSecrets', 'popular')));
  await assertFails(updateDoc(doc(a, 'jackarooTables', 'popular'), {state: 'forged'}));
  await assertFails(setDoc(doc(a, 'jackarooTables', 'popular', 'hands', uid), {cards: 'forged'}));
  await assertSucceeds(getDoc(doc(a, 'rooms', room, 'jackaroo', 'live')));
  await assertFails(getDoc(doc(b, 'rooms', room, 'jackaroo', 'live')));
  await assertSucceeds(getDoc(doc(a, 'rooms', room, 'jackaroo', 'live', 'hands', uid)));
  await assertFails(getDoc(doc(b, 'rooms', room, 'jackaroo', 'live', 'hands', other)));
  await assertSucceeds(getDoc(doc(b, 'jackarooTables', 'wild')));
  await assertSucceeds(getDoc(doc(a, 'jackarooTables', 'wild', 'hands', uid)));
  await assertFails(getDoc(doc(b, 'jackarooTables', 'wild', 'hands', uid)));
  await assertFails(updateDoc(doc(a, 'jackarooTables', 'wild'), {state: 'forged'}));
  await assertSucceeds(getDoc(doc(a, 'rooms', room, 'jackaroo', 'wild', 'hands', uid)));
  await assertFails(getDoc(doc(b, 'rooms', room, 'jackaroo', 'wild')));
});

test('moment media is accessible only to its audience and expires after 24 hours', async () => {
  const owner = 'moment-test-owner';
  const friend = 'moment-test-friend';
  const stranger = 'moment-test-stranger';
  const ownerDb = testEnv.authenticatedContext(owner).firestore();
  const friendDb = testEnv.authenticatedContext(friend).firestore();
  const strangerDb = testEnv.authenticatedContext(stranger).firestore();
  const guestDb = testEnv.unauthenticatedContext().firestore();
  const path = 'moments/moment-test-private';
  const draft = {
    owner,
    name: 'Moment test',
    public: false,
    viewerIds: [owner, friend],
    mediaType: 'video/mp4',
    partCount: 1,
    hasPoster: true,
    createdAt: serverTimestamp(),
  };
  const part = {bytes: Bytes.fromUint8Array(Uint8Array.of(1, 2, 3))};
  const batch = writeBatch(ownerDb);
  batch.set(doc(ownerDb, path), draft);
  batch.set(doc(ownerDb, path + '/parts/0'), part);
  batch.set(doc(ownerDb, path + '/parts/poster'), part);
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDoc(doc(friendDb, path + '/parts/0')));
  await assertFails(getDoc(doc(strangerDb, path + '/parts/0')));
  await assertFails(getDoc(doc(guestDb, path + '/parts/0')));
  await assertSucceeds(getDoc(doc(friendDb, path + '/parts/poster')));
  await assertFails(getDoc(doc(strangerDb, path + '/parts/poster')));
  await assertFails(setDoc(doc(ownerDb, path + '/parts/1'), part));
  await assertFails(setDoc(doc(strangerDb, 'moments/moment-test-forged'), draft));
  await assertSucceeds(getDocs(query(
    collection(friendDb, 'moments'), where('viewerIds', 'array-contains', friend), limit(50),
  )));
  const expired = 'moments/moment-test-expired';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, expired), {
      ...draft, public: true, createdAt: Timestamp.fromMillis(Date.now() - 25 * 60 * 60 * 1000),
    });
    await setDoc(doc(db, expired + '/parts/0'), part);
    await setDoc(doc(db, expired + '/parts/poster'), part);
  });
  await assertFails(getDoc(doc(friendDb, expired + '/parts/0')));
  await assertFails(getDoc(doc(friendDb, expired + '/parts/poster')));
});

test('castle pack catalog and receipts can only be written by the trusted backend', async () => {
  const market = 'appConfig/castleMarketPacks';
  const tribe = 'pack-test-tribe';
  const receipt = `tribes/${tribe}/castlePackReceipts/test-order`;
  const owner = testEnv.authenticatedContext('pack-app-owner', {roqksaOwner: true}).firestore();
  const leader = testEnv.authenticatedContext('pack-tribe-leader').firestore();
  const outsider = testEnv.authenticatedContext('pack-outsider').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  await testEnv.withSecurityRulesDisabled(async context => {
    const db = context.firestore();
    await setDoc(doc(db, market), {payload: '[]', revision: 1});
    await setDoc(doc(db, 'tribes', tribe), {leaderUid: 'pack-tribe-leader'});
    await setDoc(doc(db, receipt), {city: 'city', payload: '{}'});
  });
  await assertSucceeds(getDoc(doc(outsider, market)));
  await assertFails(getDoc(doc(guest, market)));
  await assertFails(updateDoc(doc(owner, market), {payload: '[]'}));
  await assertSucceeds(getDoc(doc(leader, receipt)));
  await assertFails(getDoc(doc(outsider, receipt)));
  await assertFails(setDoc(doc(leader, receipt + '-fake'), {city: 'city', payload: '{}'}));
});

test('only a member can read their own agency state and clients cannot change balances', async () => {
  const agencyId = 'agency-rules-member';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'coinAgencies', agencyId), {
      active: true, balance: 100,
    });
  });
  const member = testEnv.authenticatedContext(agencyId).firestore();
  const other = testEnv.authenticatedContext('agency-rules-other').firestore();
  const owner = testEnv.authenticatedContext('agency-rules-owner', { roqksaOwner: true }).firestore();
  await assertSucceeds(getDoc(doc(member, 'coinAgencies', agencyId)));
  await assertFails(getDoc(doc(other, 'coinAgencies', agencyId)));
  await assertFails(getDocs(collection(member, 'coinAgencies')));
  await assertFails(updateDoc(doc(member, 'coinAgencies', agencyId), { balance: 999 }));
  await assertFails(updateDoc(doc(owner, 'coinAgencies', agencyId), { balance: 999 }));
  await assertFails(getDoc(doc(member, 'coinAgencies', agencyId, 'operations', 'test')));
});

test('profile posts are owner-writable and private unless explicitly shown', async () => {
  const owner = testEnv.authenticatedContext('post-author').firestore();
  const reader = testEnv.authenticatedContext('post-reader').firestore();
  const path = 'profilePosts/post-author/entries';
  const post = {text: 'منشوري الأول', public: false, publicAt: null, createdAt: serverTimestamp(), updatedAt: serverTimestamp()};
  await assertSucceeds(setDoc(doc(owner, path, 'one'), post));
  await assertFails(setDoc(doc(reader, path, 'other'), post));
  await assertFails(getDoc(doc(reader, path, 'one')));
  await assertFails(getDocs(query(collection(reader, path), limit(50))));
  const publicFeed = query(collection(reader, path),
    where('publicAt', '>', Timestamp.fromMillis(0)), orderBy('publicAt', 'desc'), limit(50));
  assert.equal((await assertSucceeds(getDocs(publicFeed))).size, 0);
  await assertFails(updateDoc(doc(owner, path, 'one'), {publicAt: serverTimestamp(), updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(doc(owner, path, 'one'), {
    public: true, publicAt: serverTimestamp(), updatedAt: serverTimestamp(),
  }));
  assert.equal((await assertSucceeds(getDocs(publicFeed))).size, 1);
  await assertSucceeds(updateDoc(doc(owner, path, 'one'), {text: 'تعديل المنشور', updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(doc(owner, path, 'one'), {
    public: false, publicAt: null, updatedAt: serverTimestamp(),
  }));
  assert.equal((await assertSucceeds(getDocs(publicFeed))).size, 0);
  await assertFails(deleteDoc(doc(reader, path, 'one')));
  await assertSucceeds(deleteDoc(doc(owner, path, 'one')));
});

test('mine prices are owner-managed and locked to the accepted request', async () => {
  const owner = testEnv.authenticatedContext('mine-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('mine-member').firestore();
  const outside = testEnv.authenticatedContext('mine-outside').firestore();
  const active = () => ({state: 'active', updatedAt: serverTimestamp()});
  const pending = (amount) => ({
    state: 'pending', updatedAt: serverTimestamp(),
    ...(amount == null ? {} : {requestedPriceHalalas: amount}),
  });
  const config = 'appConfig/mineSubscription';
  const basic = 'mineSubscriptions/basic/members/mine-member';
  const standard = 'mineSubscriptions/standard/members/mine-member';
  const legacy = 'mineSubscriptions/standard/members/legacy-mine';
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), legacy), {state: 'pending', updatedAt: Timestamp.now()});
  });
  await assertFails(setDoc(doc(member, config), {basic: 'free', standardPriceHalalas: 1999}));
  await assertFails(setDoc(doc(owner, config), {standardPriceHalalas: -1}));
  await assertFails(setDoc(doc(owner, config), {standardPriceHalalas: 1.5}));
  await assertFails(setDoc(doc(owner, config), {standardPriceHalalas: 10000001}));
  await assertSucceeds(setDoc(doc(owner, config), {basic: 'free', standard: 'subscription'}));
  await assertSucceeds(setDoc(doc(member, basic), active()));
  await assertFails(setDoc(doc(member, basic), active()));
  await assertFails(setDoc(doc(member, standard), pending()));
  await assertSucceeds(updateDoc(doc(owner, config), {standardPriceHalalas: 1999}));
  await assertFails(setDoc(doc(member, standard), active()));
  await assertFails(setDoc(doc(member, standard), pending(1)));
  await assertSucceeds(setDoc(doc(member, standard), pending(1999)));
  await assertFails(getDoc(doc(outside, standard)));
  await assertFails(updateDoc(doc(member, standard), active()));
  await assertSucceeds(updateDoc(doc(owner, config), {standardPriceHalalas: 2999}));
  await assertFails(updateDoc(doc(owner, standard), {...active(), requestedPriceHalalas: 2999}));
  await assertSucceeds(updateDoc(doc(owner, standard), active()));
  await assertSucceeds(updateDoc(doc(owner, legacy), active()));
  const activated = (await getDoc(doc(member, standard))).data();
  assert.equal(activated.state, 'active');
  assert.equal(activated.requestedPriceHalalas, 1999);
});

test('short direct videos publish atomically and bytes are visible only to chat members', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'friendships/video-a/friends/video-b'), {status: 'accepted'});
    await setDoc(doc(db, 'friendships/video-b/friends/video-a'), {status: 'accepted'});
  });
  const a = testEnv.authenticatedContext('video-a').firestore();
  const b = testEnv.authenticatedContext('video-b').firestore();
  const outside = testEnv.authenticatedContext('video-outsider').firestore();
  const path = 'directConversations/video-a~video-b';
  const chat = doc(a, path);
  await assertSucceeds(setDoc(chat, {memberIds: ['video-a', 'video-b']}));
  const bytes = Bytes.fromUint8Array(new Uint8Array([1, 2, 3]));
  function send(id, count, {part = true, type = 'video/mp4', parts = 1} = {}) {
    const write = writeBatch(a);
    const message = doc(a, path, 'messages', id);
    write.set(message, {
      senderId: 'video-a', text: 'مقطع فيديو', createdAt: serverTimestamp(), sequence: count,
      video: {type, parts},
    });
    if (part && parts <= 12) {
      for (let index = 0; index < parts; index++) {
        write.set(doc(message, 'videoParts', String(index)), {bytes});
      }
    }
    write.update(chat, {
      lastMessage: 'مقطع فيديو', lastMessageAt: serverTimestamp(), lastMessageId: id,
      'messageCounts.video-a': count,
    });
    return write.commit();
  }
  await assertFails(send('missing', 1, {part: false}));
  await assertFails(send('wrong-format', 1, {type: 'image/jpeg'}));
  await assertFails(send('too-many', 1, {parts: 13}));
  await assertSucceeds(send('video', 1));
  const payload = path + '/messages/video/videoParts/';
  assert.deepEqual((await getDoc(doc(b, payload + '0'))).data().bytes.toUint8Array(), bytes.toUint8Array());
  await assertFails(getDoc(doc(outside, payload + '0')));
  await assertFails(setDoc(doc(a, payload + '1'), {bytes}));
  await assertFails(updateDoc(doc(a, payload + '0'), {bytes}));
  await assertSucceeds(send('maximum-parts', 2, {parts: 12}));
  await assertSucceeds(getDoc(doc(b, path, 'messages', 'maximum-parts', 'videoParts', '11')));
  assert.equal((await getDoc(doc(b, path))).data().messageCounts['video-a'], 2);
});

test('only the owner sets official VIP and can remove the override without changing earned VIP', async () => {
  const uid = 'official-vip-member';
  const owner = testEnv.authenticatedContext('official-vip-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext(uid).firestore();
  const other = testEnv.authenticatedContext('official-vip-other').firestore();
  const path = 'publicProfiles/' + uid;
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), path), {uid, displayName: 'عضو', vipLevel: 6, chargeVipLevel: 10});
  });

  await assertFails(updateDoc(doc(member, path), {officialVipLevel: 17}));
  await assertFails(updateDoc(doc(other, path), {officialVipLevel: 17}));
  await assertFails(updateDoc(doc(owner, path), {officialVipLevel: 20}));
  for (const level of [18, 19]) {
    await assertFails(updateDoc(doc(member, path), {officialVipLevel: level}));
    await assertSucceeds(updateDoc(doc(owner, path), {officialVipLevel: level}));
    await assertSucceeds(updateDoc(doc(member, path), {vipFrameEquipped: true}));
  }
  await assertFails(updateDoc(doc(owner, path), {officialVipLevel: '9'}));
  await assertFails(updateDoc(doc(owner, path), {officialVipLevel: 3, chargeVipLevel: 2}));
  await assertSucceeds(updateDoc(doc(owner, path), {officialVipLevel: 13}));
  await assertSucceeds(updateDoc(doc(owner, path), {officialVipLevel: 3}));
  await assertSucceeds(updateDoc(doc(member, path), {vipFrameEquipped: true}));
  await assertSucceeds(updateDoc(doc(owner, path), {officialVipLevel: 0}));
  await assertSucceeds(updateDoc(doc(member, path), {vipFrameEquipped: false}));
  await assertFails(updateDoc(doc(member, path), {vipFrameEquipped: true}));
  await assertSucceeds(updateDoc(doc(owner, path), {officialVipLevel: deleteField()}));

  const profile = (await getDoc(doc(member, path))).data();
  assert.equal(profile.vipLevel, 6);
  assert.equal(profile.chargeVipLevel, 10);
  assert.equal(profile.officialVipLevel, undefined);
});

test('the owner configures a separate VIP perk selection for each level', async () => {
  const owner = testEnv.authenticatedContext('vip-perks-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('vip-perks-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const path = 'vipLevelPerks/';
  await assertSucceeds(setDoc(doc(owner, path + '1'), {enabled: ['rankBadge']}));
  await assertSucceeds(setDoc(doc(owner, path + '17'), {enabled: ['royalFrame', 'soundWave']}));
  await assertSucceeds(setDoc(doc(owner, path + '18'), {enabled: ['royalFrame']}));
  await assertSucceeds(setDoc(doc(owner, path + '19'), {enabled: ['entranceEffect']}));
  await assertFails(setDoc(doc(owner, path + '20'), {enabled: []}));
  await assertFails(setDoc(doc(owner, path + '2'), {enabled: ['unknown']}));
  await assertFails(setDoc(doc(owner, path + '2'), {enabled: ['rankBadge', 'rankBadge']}));
  await assertFails(setDoc(doc(owner, path + '2'), {enabled: ['rankBadge'], strength: 17}));
  await assertFails(setDoc(doc(member, path + '1'), {enabled: []}));
  await assertFails(getDoc(doc(guest, path + '1')));
  assert.deepEqual((await assertSucceeds(getDoc(doc(member, path + '1')))).data().enabled, ['rankBadge']);
  assert.deepEqual((await assertSucceeds(getDoc(doc(member, path + '17')))).data().enabled, ['royalFrame', 'soundWave']);
  await assertSucceeds(setDoc(doc(owner, path + '1'), {enabled: []}));
  assert.deepEqual((await getDoc(doc(member, path + '1'))).data().enabled, []);
});

test('VIP 18 and 19 clip manifests and segments are atomic and owner-controlled', async () => {
  const owner = testEnv.authenticatedContext('royal-clip-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('royal-clip-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const id = 'GoldClipAssetId00018';
  const prefix = 'vipEntranceClips/18';
  const part = prefix + '/uploads/' + id + '/parts/0';
  const bytes = Bytes.fromUint8Array(Uint8Array.of(0, 0, 0, 24, 102, 116, 121, 112));
  await assertFails(setDoc(doc(member, prefix), {id, parts: 1}));
  await assertFails(setDoc(doc(owner, prefix), {id: '../../clip', parts: 1}));
  await assertFails(setDoc(doc(owner, prefix), {id, parts: 13}));
  await assertFails(setDoc(doc(owner, part), {bytes}));
  const batch = writeBatch(owner);
  batch.set(doc(owner, prefix), {id, parts: 1});
  batch.set(doc(owner, part), {bytes});
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDoc(doc(member, prefix)));
  assert.deepEqual((await assertSucceeds(getDoc(doc(member, part)))).data().bytes.toUint8Array(), bytes.toUint8Array());
  await assertFails(getDoc(doc(guest, part)));
  await assertFails(getDocs(collection(member, prefix + '/uploads/' + id + '/parts')));
  await assertFails(setDoc(doc(member, part), {bytes}));
  await assertFails(setDoc(doc(owner, part), {bytes}));
  await assertFails(setDoc(doc(owner, prefix + '/uploads/' + id + '/parts/1'), {bytes}));
  await assertSucceeds(deleteDoc(doc(owner, prefix)));
  await assertFails(getDoc(doc(member, part)));
});

test('SVGA entrance manifests can be assigned to each official VIP level by the owner', async () => {
  const owner = testEnv.authenticatedContext('svga-clip-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('svga-clip-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const clip = (db, level) => doc(db, 'vipEntranceClips', String(level));
  const manifest = {id: 'SvgaEntryAsset000007', parts: 1, format: 'svga'};
  const level = 7;
  await assertFails(setDoc(clip(member, level), manifest));
  await assertFails(setDoc(clip(owner, level), {...manifest, format: 'mp4'}));
  await assertFails(setDoc(clip(owner, level), {...manifest, format: 'unknown'}));
  await assertFails(setDoc(clip(owner, 20), manifest));
  await assertFails(setDoc(clip(owner, 0), manifest));
  const path = `vipEntranceClips/${level}/uploads/${manifest.id}/parts/0`;
  const batch = writeBatch(owner);
  batch.set(clip(owner, level), manifest);
  batch.set(doc(owner, path), {bytes: Bytes.fromUint8Array(Uint8Array.of(0x78, 0x9C))});
  await assertSucceeds(batch.commit());
  assert.deepEqual((await assertSucceeds(getDoc(clip(member, level)))).data(), manifest);
  await assertSucceeds(getDoc(doc(member, path)));
  await assertFails(getDoc(clip(guest, level)));
  await assertSucceeds(setDoc(clip(owner, 1), manifest));
  await assertSucceeds(setDoc(clip(owner, 19), manifest));
});

test('CP 33 frame remains private until a manual owner gift', async () => {
  const owner = testEnv.authenticatedContext('cp33-owner', {roqksaOwner: true}).firestore();
  const recipientUid = 'cp33-recipient';
  const otherUid = 'cp33-other';
  const recipient = testEnv.authenticatedContext(recipientUid).firestore();
  const other = testEnv.authenticatedContext(otherUid).firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const art = (db) => doc(db, 'cpFrameArtwork/cp33');
  const gift = (db, target = recipientUid) => doc(db, 'cpFrameGifts', target);
  const bytes = Bytes.fromUint8Array(Uint8Array.of(1, 2, 3));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'publicProfiles', recipientUid), {displayName: 'Recipient'});
    await setDoc(doc(db, 'publicProfiles', otherUid), {displayName: 'Other'});
  });

  const grant = (durationDays = null) => ({artworkId: 'cp33', grantedAt: serverTimestamp(), durationDays});
  await assertFails(setDoc(gift(owner), grant()));
  await assertFails(setDoc(art(other), {bytes, updatedAt: serverTimestamp()}));
  await assertSucceeds(setDoc(art(owner), {bytes, updatedAt: serverTimestamp()}));
  await assertSucceeds(getDoc(art(owner)));
  await assertFails(getDoc(art(recipient)));
  await assertFails(getDoc(art(other)));
  await assertFails(getDoc(art(guest)));
  await assertFails(getDocs(collection(other, 'cpFrameArtwork')));
  await assertFails(setDoc(gift(recipient), grant()));
  assert.equal((await assertSucceeds(getDoc(gift(recipient)))).exists(), false);
  await assertFails(getDoc(gift(other)));
  await assertFails(setDoc(gift(owner, 'no-such-cp33-member'), grant()));

  await assertFails(setDoc(gift(owner), grant(0)));
  await assertFails(setDoc(gift(owner), grant(3651)));
  await assertSucceeds(setDoc(gift(owner), grant(7)));
  await assertSucceeds(getDoc(art(recipient)));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(gift(context.firestore()), {
      artworkId: 'cp33',
      grantedAt: Timestamp.fromMillis(Date.now() - 8 * 86400000),
      durationDays: 7,
    });
  });
  await assertFails(getDoc(art(recipient)));
  await assertSucceeds(setDoc(gift(owner), grant(30)));
  await assertSucceeds(getDoc(art(recipient)));
  await assertSucceeds(setDoc(gift(owner), grant()));
  assert.equal((await assertSucceeds(getDoc(gift(recipient)))).data().artworkId, 'cp33');
  assert.deepEqual((await assertSucceeds(getDoc(art(recipient)))).data().bytes.toUint8Array(),
    bytes.toUint8Array());
  await assertFails(getDoc(art(other)));
  await assertFails(getDoc(gift(other)));
  await assertFails(getDocs(collection(recipient, 'cpFrameGifts')));
  await assertFails(deleteDoc(gift(recipient)));
});

test('VIP bubble plans accept catalog designs and existing RGB colors', async () => {
  const owner = testEnv.authenticatedContext('vip-bubble-owner', {roqksaOwner: true}).firestore();
  const plan = doc(owner, 'vipLevelPerks/3');
  const select = (chatBubble) => setDoc(plan, {
    active: true,
    enabled: ['chatBubble'],
    styles: {chatBubble},
  });
  await assertSucceeds(select(0xEAC574));
  await assertSucceeds(select(0x1000000));
  await assertSucceeds(select(0x1000010));
  await assertSucceeds(select(0x1000011));
  await assertSucceeds(select(0x1000012));
  await assertFails(select(0x1000013));
});

test('active VIP styles, gifts and support use the member’s current official level', async () => {
  const uid = 'vip-automatic-member';
  const member = testEnv.authenticatedContext(uid).firestore();
  const other = testEnv.authenticatedContext('vip-automatic-other').firestore();
  const owner = testEnv.authenticatedContext('vip-automatic-owner', {roqksaOwner: true}).firestore();
  const perks = {
    active: true,
    enabled: ['royalFrame', 'vipSupport', 'roomImmunity', 'giftBox'],
    styles: {royalFrame: 14, giftBox: 205206},
  };
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'publicProfiles', uid), {
      officialVipLevel: 10, vipLevel: 17,
    });
  });
  await assertSucceeds(setDoc(doc(owner, 'vipLevelPerks/10'), perks));
  await assertFails(setDoc(doc(owner, 'vipLevelPerks/9'), perks));
  await assertFails(setDoc(doc(owner, 'vipLevelPerks/10'), {...perks, styles: {royalFrame: 18, giftBox: 205205}}));
  await assertFails(setDoc(doc(other, 'vipLevelPerks/10'), perks));
  await assertSucceeds(getDocs(collection(member, 'vipLevelPerks')));
  const ticket = 'vipSupportRequests/automatic-test';
  await assertSucceeds(setDoc(doc(member, ticket), {
    uid, state: 'open', body: 'طلب مساعدة', createdAt: serverTimestamp(),
  }));
  await assertFails(getDoc(doc(other, ticket)));
  await assertSucceeds(getDocs(query(collection(member, 'vipSupportRequests'), where('uid', '==', uid))));
  await assertSucceeds(updateDoc(doc(owner, ticket), {state: 'closed', closedAt: serverTimestamp()}));

  function gift(level, pack, waves) {
    const batch = writeBatch(member);
    batch.set(doc(member, 'vipGiftBoxes', uid, 'levels', level), {pack, createdAt: serverTimestamp()});
    for (const id of waves) {
      batch.set(doc(member, 'voiceWavePurchases', uid, 'waves', id), {
        giftLevel: level, expiresAt: null, purchasedAt: serverTimestamp(),
      });
    }
    return batch.commit();
  }
  await assertFails(gift('17', 205206, ['205', '206']));
  await assertFails(gift('10', 205206, ['205', '207']));
  await assertSucceeds(gift('10', 205206, ['205', '206']));
  await assertFails(gift('10', 205206, ['205', '206']));
  await assertFails(setDoc(doc(member, 'voiceWavePurchases', uid, 'waves', '207'), {
    giftLevel: '10', expiresAt: null, purchasedAt: serverTimestamp(),
  }));
  await assertSucceeds(updateDoc(doc(owner, 'publicProfiles', uid), {officialVipLevel: 9}));
  await assertFails(setDoc(doc(member, 'vipSupportRequests/after-vip-downgrade'), {
    uid, state: 'open', body: 'طلب مساعدة', createdAt: serverTimestamp(),
  }));
  assert.equal((await getDoc(doc(member, 'voiceWavePurchases', uid, 'waves', '205'))).data().expiresAt, null);
});

test('room hosts and moderators cannot kick protected VIP 10+ members until the level changes', async () => {
  const uid = 'vip-immune-guest';
  const host = testEnv.authenticatedContext('vip-immune-host').firestore();
  const mod = testEnv.authenticatedContext('vip-immune-mod').firestore();
  const owner = testEnv.authenticatedContext('vip-immune-owner', {roqksaOwner: true}).firestore();
  const room = 'rooms/vip-immunity';
  const memberPath = room + '/participants/' + uid;
  const controlPath = room + '/moderation/' + uid;
  const control = (role, muted = false, kicked = false) => ({role, muted, kicked, updatedAt: serverTimestamp()});
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const seed = context.firestore();
    await setDoc(doc(seed, room), {hostId: 'vip-immune-host', visibility: 'public', active: true});
    await setDoc(doc(seed, memberPath), {uid, displayName: 'Member'});
    await setDoc(doc(seed, 'publicProfiles', uid), {officialVipLevel: 11, chargeVipLevel: 17});
    await setDoc(doc(seed, 'vipLevelPerks/11'), {enabled: ['roomImmunity'], active: true, styles: {}});
    await setDoc(doc(seed, room + '/moderation/vip-immune-mod'), control('moderator'));
  });
  function kick(db) {
    const batch = writeBatch(db);
    batch.set(doc(db, controlPath), control('member', false, true));
    batch.delete(doc(db, memberPath));
    return batch.commit();
  }
  await assertFails(deleteDoc(doc(host, memberPath)));
  await assertFails(kick(host));
  await assertFails(kick(mod));
  await assertSucceeds(setDoc(doc(mod, controlPath), control('member', true)));
  await assertSucceeds(updateDoc(doc(owner, 'publicProfiles', uid), {officialVipLevel: 9}));
  await assertSucceeds(kick(mod));
});

test('page colors are public to read and only the app owner can change them', async () => {
  const path = 'appConfig/pageColors';
  const guest = testEnv.unauthenticatedContext().firestore();
  const member = testEnv.authenticatedContext('page-colors-member').firestore();
  const owner = testEnv.authenticatedContext(
    'page-colors-owner', {roqksaOwner: true},
  ).firestore();
  const theme = {
    global: {background: 0x0d1424, panel: 0x1b1c23, chrome: 0x0a0f1f},
    pages: {ProfileScreen: {chrome: 0x111111}},
  };
  await assertFails(setDoc(doc(guest, path), theme));
  await assertFails(setDoc(doc(member, path), theme));
  await assertSucceeds(setDoc(doc(owner, path), theme));
  const saved = await assertSucceeds(getDoc(doc(guest, path)));
  assert.deepEqual(saved.data(), theme);
  await assertFails(updateDoc(doc(member, path), {'pages.ProfileScreen.chrome': 0}));
  await assertSucceeds(setDoc(doc(owner, path), {global: {}, pages: {}}));
});

test('only the owner configures the discover campaign image and rewards', async () => {
  const path = 'appConfig/homeBanner';
  const owner = testEnv.authenticatedContext(
    'campaign-owner', {roqksaOwner: true},
  ).firestore();
  const member = testEnv.authenticatedContext('campaign-viewer').firestore();
  const legacy = {enabled: true, imageUrl: 'https://example.com/old-banner.png'};
  const campaign = {
    enabled: true, imageUrl: '', imageBytes: Bytes.fromUint8Array(new Uint8Array([1, 2])),
    title: 'عرض الهدايا', description: 'تفاصيل العرض',
    supportCoins: 100, frames: 1, coins: 250, boxes: 2,
  };
  await assertSucceeds(setDoc(doc(owner, path), legacy));
  await assertFails(setDoc(doc(member, path), campaign));
  await assertFails(setDoc(doc(owner, path), {...campaign, boxes: -1}));
  const {imageBytes, ...withoutImage} = campaign;
  await assertFails(setDoc(doc(owner, path), withoutImage));
  await assertSucceeds(setDoc(doc(owner, path), campaign));
  const saved = await assertSucceeds(getDoc(doc(member, path)));
  assert.equal(saved.data().supportCoins, 100);
  assert.equal(saved.data().boxes, 2);
  assert.deepEqual(saved.data().imageBytes.toUint8Array(), imageBytes.toUint8Array());
});

test('gold chat frames enforce storefront, VIP, hidden, and private owner gift access', async () => {
  const uid = 'gold-frame-member';
  const member = testEnv.authenticatedContext(uid).firestore();
  const other = testEnv.authenticatedContext('gold-frame-other').firestore();
  const owner = testEnv.authenticatedContext('gold-frame-owner', {roqksaOwner: true}).firestore();
  const listing = 'chatFrameListings/30';
  const grant = `chatFrameGifts/${uid}/frames/30`;
  const equipped = `chatFrameEquipped/${uid}`;
  const store = {visible: true, placement: 'store', level: 1};
  await assertFails(setDoc(doc(member, listing), store));
  await assertFails(setDoc(doc(member, grant), {id: 30}));
  await assertFails(setDoc(doc(member, equipped), {id: 30, source: 'gift'}));
  await assertSucceeds(setDoc(doc(owner, listing), store));
  await assertSucceeds(setDoc(doc(member, equipped), {id: 30, source: 'store'}));
  await assertFails(setDoc(doc(other, equipped), {id: 30, source: 'store'}));
  await assertSucceeds(setDoc(doc(owner, listing), {...store, visible: false}));
  await assertFails(setDoc(doc(member, equipped), {id: 30, source: 'store'}));
  await assertSucceeds(setDoc(doc(owner, listing), {visible: true, placement: 'vip', level: 6}));
  await assertFails(setDoc(doc(member, equipped), {id: 30, source: 'vip'}));

  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), 'publicProfiles', uid), {officialVipLevel: 6});
  });
  await assertSucceeds(setDoc(doc(member, equipped), {id: 30, source: 'vip'}));
  await assertSucceeds(setDoc(doc(owner, listing), {visible: false, placement: 'private', level: 1}));
  await assertSucceeds(setDoc(doc(owner, grant), {id: 30}));
  await assertFails(getDoc(doc(other, grant)));
  await assertSucceeds(setDoc(doc(member, equipped), {id: 30, source: 'gift'}));
  const purchase = `chatFramePurchases/${uid}/frames/30`;
  await assertFails(setDoc(doc(member, purchase), {id: 30, price: 0}));
  await assertFails(setDoc(doc(owner, listing), {...store, price: -1}));
  await assertSucceeds(setDoc(doc(owner, listing), {...store, price: 42}));
  await assertFails(setDoc(doc(member, equipped), {id: 30, source: 'store'}));
  await assertFails(setDoc(doc(member, equipped), {id: 30, source: 'purchase'}));
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(context.firestore(), purchase), {id: 30, price: 42});
  });
  await assertFails(getDoc(doc(other, purchase)));
  await assertSucceeds(setDoc(doc(member, equipped), {id: 30, source: 'purchase'}));
  await assertSucceeds(deleteDoc(doc(member, equipped)));
});

test('only the app owner may import sample pack assets; signed-in members may play them', async () => {
  const owner = testEnv.authenticatedContext('sample-owner', {roqksaOwner: true}).firestore();
  const member = testEnv.authenticatedContext('sample-member').firestore();
  const guest = testEnv.unauthenticatedContext().firestore();
  const id = 'Ab123456789012345678';
  const slots = ['ring', 'gift50', 'gift51', 'gift52', 'charge', 'agent', 'great', 'car'];
  const manifest = {id, parts: 1, format: 'svga'};
  const part = {bytes: Bytes.fromUint8Array(new Uint8Array([120, 156, 1]))};
  await assertFails(setDoc(doc(member, 'vipEntranceClips/ring'), manifest));
  await assertFails(setDoc(doc(owner, 'vipEntranceClips/unlisted'), manifest));
  await assertFails(setDoc(doc(member, 'vipEntranceClips/car'), manifest));
  const batch = writeBatch(owner);
  for (const slot of slots) {
    batch.set(doc(owner, 'vipEntranceClips/' + slot), manifest);
    batch.set(doc(owner, 'vipEntranceClips/' + slot + '/uploads/' + id + '/parts/0'), part);
  }
  await assertSucceeds(batch.commit());
  await assertSucceeds(getDoc(doc(member, 'vipEntranceClips/car/uploads/' + id + '/parts/0')));
  await assertFails(getDoc(doc(guest, 'vipEntranceClips/ring')));
  await assertSucceeds(getDoc(doc(member, 'vipEntranceClips/ring/uploads/' + id + '/parts/0')));
  await assertFails(setDoc(doc(member, 'vipEntranceClips/ring/uploads/' + id + '/parts/0'), part));
});
