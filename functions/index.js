const crypto = require("node:crypto");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const { RtcTokenBuilder, RtcRole } = require("agora-token");

const AGORA_APP_ID = "dc8edeee6c3f4ca8bcfd7a73abf3468b";
const AGORA_APP_CERTIFICATE = defineSecret("AGORA_APP_CERTIFICATE");
const TOKEN_TTL_SECONDS = 60 * 60;

exports.createAgoraRtcToken = onCall(
  {
    region: "us-central1",
    secrets: [AGORA_APP_CERTIFICATE],
    enforceAppCheck: false,
  },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "يجب تسجيل الدخول أولاً.");
    }

    const channelName = request.data?.channelName;
    if (
      typeof channelName !== "string" ||
      channelName.length < 1 ||
      Buffer.byteLength(channelName, "utf8") > 64 ||
      !/^[a-zA-Z0-9 !#$%&()+\-:;=?@\[\]^_{}|~,]+$/.test(channelName)
    ) {
      throw new HttpsError("invalid-argument", "اسم القناة غير صالح.");
    }

    const certificate = AGORA_APP_CERTIFICATE.value();
    if (!certificate) {
      throw new HttpsError("failed-precondition", "لم يتم إعداد سر Agora على الخادم.");
    }

    // Stable positive 32-bit UID derived from the authenticated Firebase UID.
    const digest = crypto.createHash("sha256").update(request.auth.uid).digest();
    const uid = (digest.readUInt32BE(0) & 0x7fffffff) || 1;

    try {
      const token = RtcTokenBuilder.buildTokenWithUid(
        AGORA_APP_ID,
        certificate,
        channelName,
        uid,
        RtcRole.PUBLISHER,
        TOKEN_TTL_SECONDS,
        TOKEN_TTL_SECONDS
      );

      return {
        appId: AGORA_APP_ID,
        channelName,
        uid,
        token,
        expiresIn: TOKEN_TTL_SECONDS,
      };
    } catch (error) {
      console.error("Agora RTC token generation failed", error);
      throw new HttpsError("internal", "تعذر إنشاء رمز دخول الغرفة الصوتية.");
    }
  }
);

const admin = require("firebase-admin");
if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();

function requireAuth(request) {
  if (!request.auth) throw new HttpsError("unauthenticated", "يجب تسجيل الدخول أولاً.");
  return request.auth.uid;
}

exports.ensureMemberId = onCall({ region: "us-central1" }, async (request) => {
  const uid = requireAuth(request);
  const userRef = db.collection("users").doc(uid);
  const publicRef = db.collection("publicProfiles").doc(uid);

  for (let attempt = 0; attempt < 30; attempt++) {
    const candidateId = String(crypto.randomInt(10000000, 100000000));
    const candidateRegistryRef = db.collection("memberIds").doc(candidateId);
    const allocated = await db.runTransaction(async (tx) => {
      const [candidateRegistry, user, profile] = await Promise.all([
        tx.get(candidateRegistryRef),
        tx.get(userRef),
        tx.get(publicRef),
      ]);
      const validId = (id) => typeof id === "string" && /^[0-9]{8}$/.test(id);
      const existingIds = [...new Set([profile.data()?.memberId, user.data()?.memberId].filter(validId))];
      const entries = await Promise.all(existingIds.map(async (id) => {
        const ref = db.collection("memberIds").doc(id);
        return { id, ref, snap: id === candidateId ? candidateRegistry : await tx.get(ref) };
      }));
      const existing = entries.find(({ snap }) => snap.exists && snap.data()?.uid === uid)
        || entries.find(({ snap }) => !snap.exists);
      if (existing) {
        if (!existing.snap.exists) {
          tx.create(existing.ref, { uid, createdAt: admin.firestore.FieldValue.serverTimestamp() });
        }
        const updatedAt = admin.firestore.FieldValue.serverTimestamp();
        if (user.data()?.memberId !== existing.id) {
          tx.set(userRef, { uid, memberId: existing.id, updatedAt }, { merge: true });
        }
        if (profile.data()?.memberId !== existing.id) {
          const displayName = profile.data()?.displayName || user.data()?.displayName || "عضو Roqksa";
          tx.set(publicRef, { uid, memberId: existing.id, displayName, updatedAt }, { merge: true });
        }
        return existing.id;
      }

      if (candidateRegistry.exists) return null;
      const displayName = profile.data()?.displayName || user.data()?.displayName || "عضو Roqksa";
      tx.create(candidateRegistryRef, {
        uid,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      tx.set(userRef, {
        uid,
        memberId: candidateId,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
      tx.set(publicRef, {
        uid,
        memberId: candidateId,
        displayName,
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
      return candidateId;
    });
    if (allocated) return { memberId: allocated };
  }

  throw new HttpsError("resource-exhausted", "تعذر إنشاء معرّف الآن. حاول مرة أخرى.");
});

exports.sendFriendRequest = onCall({ region: "us-central1" }, async (request) => {
  const senderUid = requireAuth(request);
  const memberId = request.data?.memberId;
  if (typeof memberId !== "string" || !/^\d{8}$/.test(memberId)) {
    throw new HttpsError("invalid-argument", "أدخل معرّفاً من 8 أرقام.");
  }
  const targetSnap = await db.collection("memberIds").doc(memberId).get();
  if (!targetSnap.exists) throw new HttpsError("not-found", "لم يتم العثور على هذا المعرّف.");
  const recipientUid = targetSnap.data().uid;
  if (!recipientUid || recipientUid === senderUid) throw new HttpsError("failed-precondition", "لا يمكنك إضافة حسابك صديقاً.");
  const requestId = senderUid + "_" + recipientUid;
  const requestRef = db.collection("friendRequests").doc(requestId);
  const senderFriendRef = db.collection("friendships").doc(senderUid).collection("friends").doc(recipientUid);
  const recipientFriendRef = db.collection("friendships").doc(recipientUid).collection("friends").doc(senderUid);

  const status = await db.runTransaction(async (tx) => {
    const [requestDoc, senderFriend, recipientFriend] = await Promise.all([tx.get(requestRef), tx.get(senderFriendRef), tx.get(recipientFriendRef)]);
    if (senderFriend.exists && senderFriend.data()?.status === "accepted" && recipientFriend.exists && recipientFriend.data()?.status === "accepted") return "accepted";
    if (requestDoc.exists && requestDoc.data()?.status === "pending") {
      if (requestDoc.data()?.recipientUid === senderUid) throw new HttpsError("failed-precondition", "لديك طلب وارد من هذا العضو؛ افتح الطلب لقبوله.");
      return "pending";
    }
    tx.set(requestRef, {
      senderUid, recipientUid, memberId, status: "pending",
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return "pending";
  });
  return { status, requestId };
});

exports.respondFriendRequest = onCall({ region: "us-central1" }, async (request) => {
  const uid = requireAuth(request);
  const requestId = request.data?.requestId;
  const accept = request.data?.accept;
  if (typeof requestId !== "string" || typeof accept !== "boolean") throw new HttpsError("invalid-argument", "بيانات الطلب غير صحيحة.");
  const requestRef = db.collection("friendRequests").doc(requestId);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(requestRef);
    if (!snap.exists) throw new HttpsError("not-found", "طلب الصداقة غير موجود.");
    const data = snap.data();
    if (data.recipientUid !== uid) throw new HttpsError("permission-denied", "هذا الطلب ليس موجهاً إليك.");
    if (data.status !== "pending") throw new HttpsError("failed-precondition", "تم التعامل مع هذا الطلب مسبقاً.");
    const nextStatus = accept ? "accepted" : "rejected";
    tx.update(requestRef, { status: nextStatus, updatedAt: admin.firestore.FieldValue.serverTimestamp() });
    if (accept) {
      const left = db.collection("friendships").doc(data.senderUid).collection("friends").doc(data.recipientUid);
      const right = db.collection("friendships").doc(data.recipientUid).collection("friends").doc(data.senderUid);
      const friendData = { status: "accepted", createdAt: admin.firestore.FieldValue.serverTimestamp() };
      tx.set(left, { ...friendData, friendUid: data.recipientUid });
      tx.set(right, { ...friendData, friendUid: data.senderUid });
    }
    return { status: nextStatus };
  });
});

exports.removeFriend = onCall({ region: "us-central1" }, async (request) => {
  const uid = requireAuth(request);
  const friendUid = request.data?.friendUid;
  if (typeof friendUid !== "string" || !friendUid || friendUid === uid) throw new HttpsError("invalid-argument", "الصديق غير صالح.");
  const left = db.collection("friendships").doc(uid).collection("friends").doc(friendUid);
  const right = db.collection("friendships").doc(friendUid).collection("friends").doc(uid);
  await db.runTransaction(async (tx) => {
    const [a, b] = await Promise.all([tx.get(left), tx.get(right)]);
    if (!a.exists || !b.exists || a.data()?.status !== "accepted" || b.data()?.status !== "accepted") throw new HttpsError("not-found", "الصداقة غير موجودة.");
    tx.delete(left);
    tx.delete(right);
  });
  return { success: true };
});
