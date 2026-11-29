const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");

const db = getFirestore();

function requireAuth(request) {
  if (!request.auth) throw new HttpsError("unauthenticated", "يجب تسجيل الدخول أولاً.");
  return request.auth.uid;
}

function validUid(uid) {
  return typeof uid === "string" && uid.length > 0 && uid.length <= 128 && !uid.includes("/");
}

async function assertFriends(a, b, tx) {
  const aRef = db.doc(`friendships/${a}/friends/${b}`);
  const bRef = db.doc(`friendships/${b}/friends/${a}`);
  const [aDoc, bDoc] = await Promise.all([tx.get(aRef), tx.get(bRef)]);
  if (!aDoc.exists || !bDoc.exists ||
      aDoc.get("status") !== "accepted" || bDoc.get("status") !== "accepted") {
    throw new HttpsError("failed-precondition", "هذه الميزة متاحة للأصدقاء المقبولين فقط.");
  }
}

exports.sendFriendRequest = onCall(async (request) => {
  const uid = requireAuth(request);
  const targetId = request.data?.targetId;
  if (!validUid(targetId) || targetId === uid) {
    throw new HttpsError("invalid-argument", "معرّف الصديق غير صالح.");
  }
  const profile = await db.doc(`publicProfiles/${targetId}`).get();
  if (!profile.exists) throw new HttpsError("not-found", "الحساب غير موجود.");
  const ref = db.doc(`friendRequests/${targetId}/incoming/${uid}`);
  await db.runTransaction(async (tx) => {
    const existing = await tx.get(ref);
    if (existing.exists && existing.get("status") === "pending") {
      throw new HttpsError("already-exists", "طلب الصداقة مرسل مسبقاً.");
    }
    tx.set(ref, { senderId: uid, recipientId: targetId, status: "pending", createdAt: FieldValue.serverTimestamp() });
  });
  return { status: "pending" };
});

exports.respondFriendRequest = onCall(async (request) => {
  const uid = requireAuth(request);
  const senderId = request.data?.senderId;
  const accept = request.data?.accept;
  if (!validUid(senderId) || senderId === uid || typeof accept !== "boolean") {
    throw new HttpsError("invalid-argument", "بيانات طلب الصداقة غير صالحة.");
  }
  const requestRef = db.doc(`friendRequests/${uid}/incoming/${senderId}`);
  await db.runTransaction(async (tx) => {
    const pending = await tx.get(requestRef);
    if (!pending.exists || pending.get("status") !== "pending" || pending.get("senderId") !== senderId) {
      throw new HttpsError("not-found", "طلب الصداقة غير موجود أو تمت معالجته.");
    }
    if (accept) {
      const now = FieldValue.serverTimestamp();
      tx.set(db.doc(`friendships/${uid}/friends/${senderId}`), { status: "accepted", friendId: senderId, acceptedAt: now });
      tx.set(db.doc(`friendships/${senderId}/friends/${uid}`), { status: "accepted", friendId: uid, acceptedAt: now });
    }
    tx.delete(requestRef);
  });
  return { status: accept ? "accepted" : "rejected" };
});

exports.removeFriend = onCall(async (request) => {
  const uid = requireAuth(request);
  const friendId = request.data?.friendId;
  if (!validUid(friendId) || friendId === uid) throw new HttpsError("invalid-argument", "معرّف الصديق غير صالح.");
  await db.runTransaction(async (tx) => {
    await assertFriends(uid, friendId, tx);
    tx.delete(db.doc(`friendships/${uid}/friends/${friendId}`));
    tx.delete(db.doc(`friendships/${friendId}/friends/${uid}`));
    tx.delete(db.doc(`roomTrackingGrants/${uid}/followers/${friendId}`));
    tx.delete(db.doc(`roomTrackingGrants/${friendId}/followers/${uid}`));
    tx.delete(db.doc(`roomTrackingRequests/${uid}/incoming/${friendId}`));
    tx.delete(db.doc(`roomTrackingRequests/${friendId}/incoming/${uid}`));
    tx.delete(db.doc(`roomTrackingRequestsByRequester/${uid}/outgoing/${friendId}`));
    tx.delete(db.doc(`roomTrackingRequestsByRequester/${friendId}/outgoing/${uid}`));
  });
  return { removed: true };
});

exports.requestRoomTracking = onCall(async (request) => {
  const uid = requireAuth(request);
  const targetId = request.data?.targetId;
  if (!validUid(targetId) || targetId === uid) throw new HttpsError("invalid-argument", "معرّف الصديق غير صالح.");
  const requestRef = db.doc(`roomTrackingRequests/${targetId}/incoming/${uid}`);
  await db.runTransaction(async (tx) => {
    await assertFriends(uid, targetId, tx);
    const [profile, existing] = await Promise.all([
      tx.get(db.doc(`publicProfiles/${targetId}`)), tx.get(requestRef),
    ]);
    if (!profile.exists || profile.get("roomTrackingAllowed") !== true) {
      throw new HttpsError("permission-denied", "هذا الصديق لا يستقبل طلبات تتبّع حالياً.");
    }
    const consentVersion = Number.isSafeInteger(profile.get("roomTrackingConsentVersion"))
      ? profile.get("roomTrackingConsentVersion") : 0;
    const grant = await tx.get(db.doc(`roomTrackingGrants/${targetId}/followers/${uid}`));
    if (grant.exists && grant.get("active") === true) {
      throw new HttpsError("already-exists", "لديك موافقة تتبّع سارية بالفعل.");
    }
    if (existing.exists && existing.get("status") === "pending") {
      throw new HttpsError("already-exists", "طلب التتبّع قيد الانتظار بالفعل.");
    }
    const createdAt = FieldValue.serverTimestamp();
    tx.set(requestRef, {
      requesterId: uid, targetId, status: "pending", consentVersion, createdAt,
    });
    tx.set(db.doc(`roomTrackingRequestsByRequester/${uid}/outgoing/${targetId}`), {
      requesterId: uid, targetId, status: "pending", consentVersion, createdAt,
    });
  });
  return { status: "pending" };
});

exports.respondRoomTrackingRequest = onCall(async (request) => {
  const uid = requireAuth(request);
  const requesterId = request.data?.requesterId;
  const approve = request.data?.approve;
  if (!validUid(requesterId) || requesterId === uid || typeof approve !== "boolean") {
    throw new HttpsError("invalid-argument", "بيانات طلب التتبّع غير صالحة.");
  }
  const requestRef = db.doc(`roomTrackingRequests/${uid}/incoming/${requesterId}`);
  await db.runTransaction(async (tx) => {
    const pending = await tx.get(requestRef);
    if (!pending.exists || pending.get("status") !== "pending") {
      throw new HttpsError("not-found", "طلب التتبّع غير موجود أو تمت معالجته.");
    }
    await assertFriends(uid, requesterId, tx);
    if (approve) {
      const profile = await tx.get(db.doc(`publicProfiles/${uid}`));
      if (!profile.exists || profile.get("roomTrackingAllowed") !== true) {
        throw new HttpsError("permission-denied", "أوقف صاحب الحساب استقبال طلبات التتبّع.");
      }
      const consentVersion = Number.isSafeInteger(profile.get("roomTrackingConsentVersion"))
        ? profile.get("roomTrackingConsentVersion") : 0;
      if (pending.get("consentVersion") !== consentVersion) {
        throw new HttpsError("failed-precondition", "انتهت صلاحية طلب التتبّع بعد تغيير إعداد الخصوصية.");
      }
      tx.set(db.doc(`roomTrackingGrants/${uid}/followers/${requesterId}`), {
        ownerId: uid, followerId: requesterId, active: true, consentVersion,
        approvedAt: FieldValue.serverTimestamp(),
      });
    }
    tx.delete(requestRef);
    tx.delete(db.doc(`roomTrackingRequestsByRequester/${requesterId}/outgoing/${uid}`));
  });
  return { status: approve ? "approved" : "rejected" };
});

exports.stopRoomTracking = onCall(async (request) => {
  const uid = requireAuth(request);
  const targetId = request.data?.targetId;
  const revokeFollowerId = request.data?.revokeFollowerId;
  const cancelTargetId = request.data?.cancelTargetId;
  if (validUid(cancelTargetId) && !targetId && !revokeFollowerId && cancelTargetId !== uid) {
    const incomingRef = db.doc(`roomTrackingRequests/${cancelTargetId}/incoming/${uid}`);
    const outgoingRef = db.doc(`roomTrackingRequestsByRequester/${uid}/outgoing/${cancelTargetId}`);
    await db.runTransaction(async (tx) => {
      const pending = await tx.get(incomingRef);
      if (pending.exists && pending.get("status") === "pending"
          && pending.get("requesterId") === uid) tx.delete(incomingRef);
      tx.delete(outgoingRef);
    });
    return { cancelled: true };
  }
  if (validUid(targetId) && !revokeFollowerId && !cancelTargetId && targetId !== uid) {
    await db.doc(`roomTrackingGrants/${targetId}/followers/${uid}`).delete();
    return { stopped: true };
  }
  if (validUid(revokeFollowerId) && !targetId && !cancelTargetId && revokeFollowerId !== uid) {
    await db.doc(`roomTrackingGrants/${uid}/followers/${revokeFollowerId}`).delete();
    return { revoked: true };
  }
  throw new HttpsError("invalid-argument", "حدد الصديق الذي تريد إيقاف تتبّعه أو منعه من تتبّعك.");
});

exports.publishRoomTrackingLocation = onCall(async (request) => {
  const uid = requireAuth(request);
  const roomId = request.data?.roomId;
  const roomTitle = request.data?.roomTitle ?? "";
  if (!validUid(roomId) || typeof roomTitle !== "string" || roomTitle.length > 60) {
    throw new HttpsError("invalid-argument", "بيانات الغرفة غير صالحة.");
  }
  const [participant, profile] = await Promise.all([
    db.doc(`rooms/${roomId}/participants/${uid}`).get(),
    db.doc(`publicProfiles/${uid}`).get(),
  ]);
  if (!participant.exists || participant.get("uid") !== uid) {
    throw new HttpsError("permission-denied", "يجب أن تكون عضواً داخل الغرفة أولاً.");
  }
  if (!profile.exists || profile.get("roomTrackingAllowed") !== true) {
    await db.doc(`roomTrackingLocations/${uid}`).delete();
    return { published: false };
  }
  await db.doc(`roomTrackingLocations/${uid}`).set({
    ownerId: uid, roomId, roomTitle,
    updatedAt: FieldValue.serverTimestamp(),
  });
  return { published: true };
});

exports.clearRoomTrackingLocation = onCall(async (request) => {
  const uid = requireAuth(request);
  await db.doc(`roomTrackingLocations/${uid}`).delete();
  return { cleared: true };
});

exports.setRoomTrackingPreference = onCall(async (request) => {
  const uid = requireAuth(request);
  const allowed = request.data?.allowed;
  if (typeof allowed !== "boolean") {
    throw new HttpsError("invalid-argument", "قيمة خصوصية التتبّع غير صالحة.");
  }
  const profileRef = db.doc(`publicProfiles/${uid}`);
  await db.runTransaction(async (tx) => {
    const profile = await tx.get(profileRef);
    const currentVersion = profile.exists
      && Number.isSafeInteger(profile.get("roomTrackingConsentVersion"))
      ? profile.get("roomTrackingConsentVersion") : 0;
    tx.set(profileRef, {
      roomTrackingAllowed: allowed,
      roomTrackingConsentVersion: currentVersion + 1,
      updatedAt: FieldValue.serverTimestamp(),
    }, { merge: true });
  });

  if (!allowed) {
    await db.doc(`roomTrackingLocations/${uid}`).delete();
    const grants = await db.collection(`roomTrackingGrants/${uid}/followers`).get();
    for (let start = 0; start < grants.docs.length; start += 450) {
      const batch = db.batch();
      for (const grant of grants.docs.slice(start, start + 450)) batch.delete(grant.ref);
      await batch.commit();
    }

    // Do not leave old requests that could be approved if tracking is enabled again.
    const pendingRequests = await db.collection(`roomTrackingRequests/${uid}/incoming`)
      .where("status", "==", "pending").get();
    for (let start = 0; start < pendingRequests.docs.length; start += 450) {
      const batch = db.batch();
      for (const pendingRequest of pendingRequests.docs.slice(start, start + 450)) {
        batch.delete(pendingRequest.ref);
        const requesterId = pendingRequest.get("requesterId");
        if (validUid(requesterId)) {
          batch.delete(db.doc(`roomTrackingRequestsByRequester/${requesterId}/outgoing/${uid}`));
        }
      }
      await batch.commit();
    }
  }
  return { allowed };
});
