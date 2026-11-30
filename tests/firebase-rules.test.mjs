import { readFileSync } from 'node:fs';
import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  doc,
  getDoc,
  setDoc,
  serverTimestamp,
  Timestamp,
  updateDoc,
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
    roomTrackingAllowed: false,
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
  // The global tracking preference is server-managed so disabling it
  // always revokes old grants; clients cannot toggle it directly.
  await assertFails(updateDoc(doc(db, 'publicProfiles/alice'), {
    roomTrackingAllowed: true,
    updatedAt: serverTimestamp(),
  }));
  // Keeping the already-false preference unchanged is safe; the rule
  // rejects changing this server-managed field to true.
  await assertSucceeds(updateDoc(doc(db, 'publicProfiles/alice'), {
    roomTrackingAllowed: false,
    updatedAt: serverTimestamp(),
  }));
  await assertFails(updateDoc(doc(db, 'publicProfiles/alice'), {
    roomTrackingAllowed: 'yes',
    updatedAt: serverTimestamp(),
  }));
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
  await assertFails(getDoc(doc(bob, 'rooms/private-room')));
  await assertFails(getDoc(doc(bob, 'rooms/private-room/participants/alice')));

  // Only the room owner can invite a member by adding their Firebase UID.
  await assertSucceeds(updateDoc(doc(alice, 'rooms/private-room'), {
    memberIds: ['alice', 'bob'],
    updatedAt: serverTimestamp(),
  }));
  await assertSucceeds(getDoc(doc(bob, 'rooms/private-room')));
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

test('room tracking locations require friendship, active consent, and owner visibility preference', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'publicProfiles/alice'), {
      uid: 'alice', displayName: 'Alice', roomTrackingAllowed: true,
      roomTrackingConsentVersion: 1,
    });
    await setDoc(doc(db, 'friendships/alice/friends/bob'), { status: 'accepted' });
    await setDoc(doc(db, 'friendships/bob/friends/alice'), { status: 'accepted' });
    await setDoc(doc(db, 'roomTrackingGrants/alice/followers/bob'), {
      ownerId: 'alice', followerId: 'bob', active: true, consentVersion: 1,
    });
    await setDoc(doc(db, 'roomTrackingLocations/alice'), {
      ownerId: 'alice', roomId: 'room-1', roomTitle: 'مجلس الأصدقاء',
      updatedAt: Timestamp.now(),
    });
  });

  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const mallory = testEnv.authenticatedContext('mallory').firestore();
  await assertSucceeds(getDoc(doc(alice, 'roomTrackingLocations/alice')));
  await assertSucceeds(getDoc(doc(bob, 'roomTrackingLocations/alice')));
  await assertFails(getDoc(doc(mallory, 'roomTrackingLocations/alice')));

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await updateDoc(doc(db, 'publicProfiles/alice'), {
      roomTrackingAllowed: false, roomTrackingConsentVersion: 2,
    });
  });
  await assertFails(getDoc(doc(bob, 'roomTrackingLocations/alice')));

  // Re-enabling tracking must not revive a grant from an earlier consent cycle.
  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await updateDoc(doc(db, 'publicProfiles/alice'), {
      roomTrackingAllowed: true, roomTrackingConsentVersion: 3,
    });
  });
  await assertFails(getDoc(doc(bob, 'roomTrackingLocations/alice')));

  await testEnv.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await updateDoc(doc(db, 'roomTrackingGrants/alice/followers/bob'), {
      consentVersion: 3,
    });
  });
  await assertSucceeds(getDoc(doc(bob, 'roomTrackingLocations/alice')));
  await assertFails(setDoc(doc(bob, 'roomTrackingLocations/alice'), {
    ownerId: 'alice', roomId: 'room-1', roomTitle: 'تزوير',
    updatedAt: serverTimestamp(),
  }));
});

test('outgoing tracking requests are readable only by the requester and server-managed', async () => {
  await testEnv.withSecurityRulesDisabled(async (context) => {
    await setDoc(doc(
      context.firestore(),
      'roomTrackingRequestsByRequester/alice/outgoing/bob',
    ), {
      requesterId: 'alice',
      targetId: 'bob',
      status: 'pending',
      consentVersion: 1,
    });
  });

  const alice = testEnv.authenticatedContext('alice').firestore();
  const bob = testEnv.authenticatedContext('bob').firestore();
  const mallory = testEnv.authenticatedContext('mallory').firestore();
  const requestPath = 'roomTrackingRequestsByRequester/alice/outgoing/bob';

  await assertSucceeds(getDoc(doc(alice, requestPath)));
  await assertFails(getDoc(doc(bob, requestPath)));
  await assertFails(getDoc(doc(mallory, requestPath)));
  await assertFails(setDoc(doc(alice, requestPath), {
    requesterId: 'alice',
    targetId: 'bob',
    status: 'pending',
    consentVersion: 1,
  }));
  await assertFails(updateDoc(doc(alice, requestPath), { status: 'approved' }));
  await assertFails(deleteDoc(doc(alice, requestPath)));
});
