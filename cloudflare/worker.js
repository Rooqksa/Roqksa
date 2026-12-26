import {roomBaloot} from './room-baloot.js';
import { gameThemes, themeOwner } from './game-themes.js';
import { RoyalConvoyArena } from './royal-convoy.js';
import { awardRoyalConvoy } from './royal-prizes.js';
import { kingArmorAction } from './king-armor.js';
import { ConvoyDuelRoom as ConvoyArena } from './convoy-duel.js';
import { convoyPrisonAction, prisonState, recordConvoyCapture, settleConvoyCaptivity }
  from './convoy-prison.js';
import { handleCastleBag } from './castle-bag.js';
import { handleCastleMarketPack } from './castle-market-packs.js';
import { handleJackaroo } from './jackaroo.js';
import { handleRoomGift } from './room-gifts.js';
import { resolveTribeBattle } from './tribe-battles.js';
import { handleCastleSkin } from './castle-skins.js';
import { handlePalace, palaceSiteDue, palaceSites, settlePalaceSite } from './palace.js';
import { handleWheelWallet, readWalletRound } from './wheel-wallet.js';
import { sealSpaceWheelPool } from './space-wheel-pool.js';
import { handleCoinGift } from './coin-gifts.js';
import { handleCoinAgency } from './coin-agency.js';
import { activateProfilePhotoSubscription } from './profile-photo-subscription.js';
import { handleVoiceWave } from './voice-wave-store.js';
import { purchaseChatFrame } from './chat-frame-store.js';
import { handleMessageAudit } from './message-audit.js';
import { handlePremiumIdStore, normalizePremiumId, normalizePremiumStyle } from './premium-id-store.js';
export { normalizePremiumId } from './premium-id-store.js';
import { handleFarmRounds } from './farm-rounds.js';
import agoraToken from "agora-token";
import { handleFarmWheel } from './farm-wheel.js';
import { handleTribe } from './tribes.js';
import { defaultMarketLimit, handleTribeMarket, marketRentalDays } from './tribe-markets.js';
import { handleAlliance } from './alliances.js';
const { RtcTokenBuilder, RtcRole } = agoraToken;
const PROJECT_ID = "roqksa", TOKEN_TTL = 3600;
const JWKS_URL = "https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com";
let cachedKeys, keysExpireAt = 0;
const reply = (data, status, origin) => new Response(JSON.stringify(data), { status, headers: {
  "content-type":"application/json; charset=utf-8","cache-control":"no-store",
  "access-control-allow-origin":origin,"access-control-allow-methods":"POST, OPTIONS",
  "access-control-allow-headers":"authorization, content-type","vary":"Origin"
}});
function decode64(s) { const x=atob(s.replace(/-/g,"+").replace(/_/g,"/")+"=".repeat((4-s.length%4)%4)); return Uint8Array.from(x,c=>c.charCodeAt(0)); }
function part(s) { return JSON.parse(new TextDecoder().decode(decode64(s))); }
async function keys() {
  if(cachedKeys && Date.now()<keysExpireAt) return cachedKeys;
  const r=await fetch(JWKS_URL,{cf:{cacheTtl:3600,cacheEverything:true}});
  if(!r.ok) throw new Error("تعذر التحقق من تسجيل الدخول حالياً.");
  cachedKeys=(await r.json()).keys||[]; keysExpireAt=Date.now()+3000000; return cachedKeys;
}
async function verify(token) {
  const p=token.split("."); if(p.length!==3) throw new Error("رمز تسجيل الدخول غير صالح.");
  const h=part(p[0]), c=part(p[1]), now=Math.floor(Date.now()/1000);
  if(h.alg!=="RS256"||!h.kid||c.aud!==PROJECT_ID||
    c.iss!=="https://securetoken.google.com/"+PROJECT_ID||
    typeof c.sub!=="string"||!c.sub||!Number.isFinite(c.exp)||c.exp<=now||
    !Number.isFinite(c.iat)||c.iat>now+60||(c.nbf&&c.nbf>now))
    throw new Error("انتهت صلاحية تسجيل الدخول أو أن الحساب غير صالح.");
  let k=(await keys()).find(v=>v.kid===h.kid);
  if(!k){cachedKeys=null;keysExpireAt=0;k=(await keys()).find(v=>v.kid===h.kid);}
  if(!k) throw new Error("تعذر التحقق من توقيع تسجيل الدخول.");
  const pub=await crypto.subtle.importKey("jwk",k,{name:"RSASSA-PKCS1-v1_5",hash:"SHA-256"},false,["verify"]);
  const ok=await crypto.subtle.verify("RSASSA-PKCS1-v1_5",pub,decode64(p[2]),new TextEncoder().encode(p[0]+"."+p[1]));
  if(!ok) throw new Error("تعذر التحقق من هوية المستخدم.");
  return c;
}
function httpError(message, status = 403) {
  const error = new Error(message);
  error.status = status;
  return error;
}
async function firestoreDocument(path, idToken, fetchImpl = fetch) {
  const url = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents/${path}`;
  const response = await fetchImpl(url, {
    headers: { authorization: `Bearer ${idToken}` }
  });
  if (response.status === 404) return null;
  if (response.status === 401 || response.status === 403) {
    throw httpError("لا تملك صلاحية دخول هذه الغرفة.", 403);
  }
  if (!response.ok) {
    throw httpError("تعذر التحقق من صلاحيات الغرفة حالياً.", 503);
  }
  return response.json();
}
export async function authorizeRoom(channel, uid, idToken, fetchImpl = fetch, role = "speaker") {
  const roomPath = `rooms/${encodeURIComponent(channel)}`;
  const room = await firestoreDocument(roomPath, idToken, fetchImpl);
  // Old built-in rooms predate Firestore room documents and keep their legacy channel IDs.
  if (!room && channel.startsWith("roqksa_room_")) return true;
  if (!room) throw httpError("الغرفة غير موجودة أو لم تعد متاحة.", 404);

  const fields = room.fields || {};
  if (fields.active?.booleanValue === false) {
    throw httpError("هذه الغرفة غير نشطة حالياً.", 403);
  }
  const controls = await firestoreDocument(
    roomPath + "/moderation/" + encodeURIComponent(uid), idToken, fetchImpl,
  );
  if (controls?.fields?.kicked?.booleanValue === true) {
    throw httpError("لا تملك صلاحية دخول هذه الغرفة.");
  }
  if (role === "listener") return true;
  if (controls?.fields?.muted?.booleanValue === true) {
    throw httpError("المايك مكتوم من مشرف الغرفة.");
  }

  const hostId = fields.hostId?.stringValue;
  const micMode = fields.micMode?.stringValue || "open";
  const seatCount = Number(fields.seatCount?.integerValue);

  // New Firestore rooms require a live presence record with a claimed seat.
  // Older room documents without seatCount keep their previous open-room behavior.
  if (Number.isInteger(seatCount) && seatCount > 0) {
    const participantPath = `rooms/${encodeURIComponent(channel)}/participants/${encodeURIComponent(uid)}`;
    const participant = await firestoreDocument(participantPath, idToken, fetchImpl);
    const participantSeat = Number(participant?.fields?.seatIndex?.integerValue);
    if (!participant || !Number.isInteger(participantSeat) ||
        participantSeat < 0 || participantSeat >= seatCount) {
      throw httpError("اختر مقعداً متاحاً في الغرفة أولاً.", 403);
    }
    if (micMode === "open" || hostId === uid) return true;
    if (micMode !== "approval") {
      throw httpError("إعدادات المايك في الغرفة غير صالحة.", 403);
    }

    const grantPath = `rooms/${encodeURIComponent(channel)}/micGrants/${encodeURIComponent(uid)}`;
    const grant = await firestoreDocument(grantPath, idToken, fetchImpl);
    const grantFields = grant?.fields || {};
    const grantedSeat = Number(grantFields.seatIndex?.integerValue);
    if (grantFields.active?.booleanValue !== true || grantedSeat !== participantSeat) {
      throw httpError("لم يمنحك مضيف الغرفة صلاحية الصعود إلى المايك.", 403);
    }
    return true;
  }

  if (micMode === "open" || hostId === uid) return true;
  throw httpError("إعدادات الغرفة لا تسمح بالصعود إلى المايك.", 403);
}
// Prepare a grant for a trusted transactional persistence layer.
export function preparePremiumGrant(actor, targetUid, value) {
  if (!actor || actor.roqksaOwner !== true || typeof actor.sub !== "string" || !actor.sub)
    throw httpError("هذه الصلاحية للمالك فقط.", 403);
  if (typeof targetUid !== "string" || !targetUid.trim() || targetUid.length > 128 || targetUid.includes("/"))
    throw httpError("معرف العضو غير صالح.", 400);
  const alias = normalizePremiumId(value);
  return {
    registryKey: alias.key,
    asset: { type: "premiumId", ownerUid: targetUid, displayId: alias.display,
      normalizedId: alias.key, acquisition: "ownerGrant", resaleEligible: false },
    audit: { action: "grantPremiumId", actorUid: actor.sub, targetUid, normalizedId: alias.key }
  };
}
// Firestore atomic commit: all documents are created together or none are.
export function premiumGrantWrites(actor, targetUid, value, auditId, style) {
  const grant = preparePremiumGrant(actor, targetUid, value);
  if (typeof auditId !== "string" || !/^[a-zA-Z0-9-]{1,128}$/.test(auditId))
    throw httpError("معرف العملية غير صالح.", 400);
  const root = `projects/${PROJECT_ID}/databases/(default)/documents/`;
  const create = (path, data) => ({
    update: { name: root + path, fields: Object.fromEntries(Object.entries(data).map(([k,v]) =>
      [k, typeof v === "boolean" ? {booleanValue:v} : {stringValue:v}])) },
    currentDocument: { exists: false }
  });
  return [
    create("premiumMemberIds/" + grant.registryKey, grant.asset),
    create("premiumAssets/" + grant.registryKey, grant.asset),
    create("memberAliases/" + targetUid, {
      displayId: grant.asset.displayId,
      normalizedId: grant.registryKey,
      style: normalizePremiumStyle(style),
    }),
    {...create("ownerAudit/" + auditId, grant.audit),
      updateTransforms:[{fieldPath:"createdAt",setToServerValue:"REQUEST_TIME"}]}
  ];
}
async function importFirestorePrivateKey(secret) {
  try {
    let pem = secret.trim();
    if (pem.startsWith('"') || pem.startsWith('{')) {
      const parsed = JSON.parse(pem);
      pem = typeof parsed === 'string' ? parsed : parsed.private_key;
    }
    const encoded = pem.replace(/\\r\\n|\\n|\\r/g, '\n')
      .replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, '');
    return await crypto.subtle.importKey('pkcs8', Uint8Array.from(atob(encoded), c => c.charCodeAt(0)),
      { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['sign']);
  } catch {
    throw httpError('صيغة مفتاح خادم Firestore غير صالحة.', 503);
  }
}

// Service account credentials must be configured as Worker secrets.
async function firestoreAccessToken(env) {
  if (!env.FIRESTORE_CLIENT_EMAIL || !env.FIRESTORE_PRIVATE_KEY)
    throw httpError("إعدادات خادم البيانات غير مكتملة.", 503);
  const enc = new TextEncoder();
  const b64 = bytes => btoa(String.fromCharCode(...bytes)).replace(/\+/g,"-").replace(/\//g,"_").replace(/=+$/,"");
  const json = obj => b64(enc.encode(JSON.stringify(obj)));
  const now = Math.floor(Date.now()/1000);
  const unsigned = json({alg:"RS256",typ:"JWT"}) + "." + json({
    iss:env.FIRESTORE_CLIENT_EMAIL, scope:"https://www.googleapis.com/auth/datastore",
    aud:"https://oauth2.googleapis.com/token", iat:now, exp:now+3600
  });
  const key = await importFirestorePrivateKey(env.FIRESTORE_PRIVATE_KEY);
  const signature = await crypto.subtle.sign("RSASSA-PKCS1-v1_5",key,enc.encode(unsigned));
  const response = await fetch("https://oauth2.googleapis.com/token",{
    method:"POST",headers:{"content-type":"application/x-www-form-urlencoded"},
    body:new URLSearchParams({grant_type:"urn:ietf:params:oauth:grant-type:jwt-bearer",assertion:unsigned+"."+b64(new Uint8Array(signature))})
  });
  if (!response.ok) throw httpError("تعذر اعتماد خادم البيانات.",503);
  const data = await response.json();
  if (typeof data.access_token !== "string") throw httpError("تعذر اعتماد خادم البيانات.",503);
  return data.access_token;
}
const cachedFarmRounds = new Map();
let farmToken;
async function farmWheelStore(env) {
  if (!farmToken || Date.now() >= farmToken.expiresAt) {
    const entry = { value: firestoreAccessToken(env), expiresAt: Date.now() + 3000000 };
    farmToken = entry;
    entry.value.catch(() => {
      if (farmToken === entry) farmToken = undefined;
    });
  }
  const token = await farmToken.value;
  const prefix = `projects/${PROJECT_ID}/databases/(default)/documents`;
  const root = 'https://firestore.googleapis.com/v1/' + prefix;
  const headers = { authorization: 'Bearer ' + token, 'content-type': 'application/json' };
  return {
    name: path => prefix + '/' + path,
    async read(path) {
      const immutableRound = /^farmWheelRounds\/\d+$/.test(path);
      if (immutableRound && cachedFarmRounds.has(path)) return cachedFarmRounds.get(path);
      const response = await fetch(root + '/' + path, { headers });
      if (response.status === 404) return null;
      if (!response.ok) throw httpError('تعذر قراءة بيانات العجلة.', 503);
      const result = await response.json();
      if (immutableRound) {
        if (cachedFarmRounds.size >= 24) cachedFarmRounds.delete(cachedFarmRounds.keys().next().value);
        cachedFarmRounds.set(path, result);
      }
      return result;
    },
    async roundEntries(round) {
      const response = await fetch(root + '/farmWheelRounds/' + round + ':runQuery', {
        method: 'POST', headers,
        body: JSON.stringify({ structuredQuery: {
          from: [{ collectionId: 'entries' }],
          orderBy: [{ field: { fieldPath: 'total' }, direction: 'DESCENDING' }],
          limit: 25,
        } }),
      });
      if (!response.ok) throw httpError('تعذر قراءة اختيارات الجولة.', 503);
      return (await response.json()).filter(row => row.document).map(({ document: { fields } }) => ({
        memberId: fields.memberId.stringValue,
        choices: fields.choices.arrayValue.values.map(value => value.stringValue),
        amount: Number(fields.amount.integerValue),
        total: Number(fields.total.integerValue),
      }));
    },
    async commit(writes) {
      const response = await fetch(root + ':commit', {
        method: 'POST', headers, body: JSON.stringify({ writes }),
      });
      if (!response.ok) {
        const error = await response.json().catch(() => ({}));
        if (['ALREADY_EXISTS', 'FAILED_PRECONDITION', 'ABORTED'].includes(error.error?.status)) {
          throw httpError('تغيّرت بيانات العجلة. حدّث الصفحة.', 409);
        }
        throw httpError('تعذر حفظ بيانات العجلة.', 503);
      }
    },
  };
}

async function grantPremiumId(actor, body, env) {
  const writes = premiumGrantWrites(actor, body?.targetUid, body?.premiumId, crypto.randomUUID(), body?.style);
  const token = await firestoreAccessToken(env);
  const root = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const headers = {authorization:"Bearer "+token,"content-type":"application/json"};
  const profile = await fetch(root+"/users/"+encodeURIComponent(body.targetUid),{headers});
  if (profile.status === 404) throw httpError("العضو غير موجود.",404);
  if (!profile.ok) throw httpError("تعذر التحقق من العضو.",503);
  const alias = normalizePremiumId(body.premiumId);
  writes.push({
    verify: `projects/${PROJECT_ID}/databases/(default)/documents/premiumIdListings/${alias.key}`,
    currentDocument: { exists: false },
  });
  const result = await fetch(root+":commit",{method:"POST",headers,body:JSON.stringify({writes})});
  if (!result.ok) {
    const failure = await result.json().catch(()=>({}));
    if (["ALREADY_EXISTS","FAILED_PRECONDITION"].includes(failure.error?.status))
      throw httpError("الأيدي محجوز أو العضو لديه أيدي مميز.",409);
    throw httpError("تعذر حفظ الأيدي المميز.",503);
  }
  return {ok:true,displayId:normalizePremiumId(body.premiumId).display};
}
async function revokePremiumId(actor, body, env) {
  const uid = body?.targetUid;
  if(typeof uid !== "string" || !uid.trim() || uid.length > 128 || uid.includes("/") || uid === "." || uid === "..")
    throw httpError("معرف العضو غير صالح.",400);
  const token = await firestoreAccessToken(env);
  const root = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const headers = {authorization:"Bearer "+token,"content-type":"application/json"};
  async function read(path) {
    const response = await fetch(root+"/"+path,{headers});
    if(response.status===404) throw httpError("الأيدي المميز غير موجود.",404);
    if(!response.ok) throw httpError("تعذر قراءة الملكية.",503);
    return response.json();
  }
  const alias = await read("memberAliases/"+encodeURIComponent(uid));
  const key = alias.fields?.normalizedId?.stringValue;
  if(!key || normalizePremiumId(key).key !== key) throw httpError("سجل الملكية غير صالح.",409);
  const [registry,asset] = await Promise.all([read("premiumMemberIds/"+encodeURIComponent(key)),read("premiumAssets/"+encodeURIComponent(key))]);
  for(const doc of [registry,asset]) {
    if(doc.fields?.ownerUid?.stringValue !== uid || doc.fields?.acquisition?.stringValue !== "ownerGrant" || doc.fields?.resaleEligible?.booleanValue !== false)
      throw httpError("لا يمكن سحب أصل مشترى أو ملكية غير متطابقة بهذه العملية.",409);
  }
  const writes = [alias,registry,asset].map(doc=>({delete:doc.name,currentDocument:{updateTime:doc.updateTime}}));
  const auditName = `projects/${PROJECT_ID}/databases/(default)/documents/ownerAudit/${crypto.randomUUID()}`;
  writes.push({update:{name:auditName,fields:{action:{stringValue:"revokePremiumId"},actorUid:{stringValue:actor.sub},targetUid:{stringValue:uid},normalizedId:{stringValue:key}}},currentDocument:{exists:false},updateTransforms:[{fieldPath:"createdAt",setToServerValue:"REQUEST_TIME"}]});
  const response = await fetch(root+":commit",{method:"POST",headers,body:JSON.stringify({writes})});
  if(!response.ok) throw httpError("تعذر السحب؛ ربما تغيرت الملكية. أعد المحاولة.",409);
  return {ok:true};
}
async function ensureMemberId(actor, env) {
  const uid = actor.sub;
  if (!uid || uid.includes("/") || uid === "." || uid === "..") throw httpError("معرف غير صالح.",400);
  const token = await firestoreAccessToken(env);
  const root = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const name = path => `projects/${PROJECT_ID}/databases/(default)/documents/`+path;
  const headers = {authorization:"Bearer "+token,"content-type":"application/json"};
  async function read(path) {
    const res = await fetch(root+"/"+path,{headers});
    if(res.status===404) return null;
    if(!res.ok) throw httpError("تعذر قراءة الحساب.",503);
    return res.json();
  }
  const field = (doc,k) => doc?.fields?.[k]?.stringValue;
  const userPath="users/"+uid, publicPath="publicProfiles/"+uid;
  for(let attempt=0;attempt<8;attempt++) {
    const [user,profile]=await Promise.all([read(userPath),read(publicPath)]);
    const ids=[...new Set([field(profile,"memberId"),field(user,"memberId")].filter(id=>typeof id==="string" && /^[0-9]{8}$/.test(id)))];
    const entries=await Promise.all(ids.map(async id=>({id,doc:await read("memberIds/"+id)})));
    let chosen=entries.find(e=>field(e.doc,"uid")===uid)||entries.find(e=>!e.doc);
    if(!chosen) {
      let n; do { n=crypto.getRandomValues(new Uint32Array(1))[0]; } while(n>=4230000000);
      const id=String(10000000+n%90000000);
      const doc=await read("memberIds/"+id);
      if(doc) continue;
      chosen={id,doc:null};
    }
    const id=chosen.id;
    if(chosen.doc && field(user,"memberId")===id && field(profile,"memberId")===id) return {memberId:id};
    const write=(path,doc,data,stamp)=>({update:{name:name(path),fields:Object.fromEntries(Object.entries(data).map(([k,v])=>[k,{stringValue:v}]))},updateMask:{fieldPaths:Object.keys(data)},currentDocument:doc?{updateTime:doc.updateTime}:{exists:false},updateTransforms:[{fieldPath:stamp,setToServerValue:"REQUEST_TIME"}]});
    const writes=[];
    if(!chosen.doc) writes.push(write("memberIds/"+id,null,{uid},"createdAt"));
    else writes.push({verify:chosen.doc.name,currentDocument:{updateTime:chosen.doc.updateTime}});
    const displayName = field(profile,"displayName") || field(user,"displayName") ||
      (typeof actor.name === "string" && actor.name.trim().slice(0, 80)) || "عضو Roqksa";
    const userFields = user ? {uid,memberId:id} : {uid,memberId:id,displayName};
    writes.push(write(userPath,user,userFields,"updatedAt"));
    writes.push(write(publicPath,profile,{uid,memberId:id,displayName},"updatedAt"));
    const res=await fetch(root+":commit",{method:"POST",headers,body:JSON.stringify({writes})});
    if(res.ok) return {memberId:id};
    const err=await res.json().catch(()=>({}));
    if(!["ALREADY_EXISTS","FAILED_PRECONDITION","ABORTED"].includes(err.error?.status)) throw httpError("تعذر حفظ الأيدي.",503);
  }
  throw httpError("تعذر إنشاء الأيدي الآن. حاول مرة أخرى.",503);
}
async function lookupMemberId(actor, body, env, store) {
  const raw = body?.memberId;
  if(typeof raw !== "string") throw httpError("الأيدي غير صالح.",400);
  const input = raw.normalize("NFKC").trim().replace(/[\u0660-\u0669]/g,c=>String(c.charCodeAt(0)-0x660)).replace(/[\u06f0-\u06f9]/g,c=>String(c.charCodeAt(0)-0x6f0));
  const base = /^[0-9]{8}$/.test(input);
  const key = base ? input : normalizePremiumId(input).key;
  const path = (base ? "memberIds/" : "premiumMemberIds/") + encodeURIComponent(key);
  let document;
  if (store) {
    document = await store.read(path);
  } else {
    const token = await firestoreAccessToken(env);
    const root = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents/`;
    const response = await fetch(root + path, {headers: {authorization: "Bearer " + token}});
    if (response.status !== 404) {
      if (!response.ok) throw httpError("تعذر البحث حالياً.", 503);
      document = await response.json();
    }
  }
  const fields = document?.fields;
  const uid=fields?.[base?"uid":"ownerUid"]?.stringValue;
  if(!uid || uid.includes("/") || uid==="." || uid==="..") throw httpError("لم يتم العثور على العضو.",404);
  // Return only the identifier; public profile reads remain subject to client rules.
  return {uid};
}
async function sendFriendRequest(actor, body, env) {
  const {uid:recipientUid}=await lookupMemberId(actor,body,env);
  const senderUid=actor.sub;
  if(senderUid===recipientUid) throw httpError("لا يمكنك إضافة حسابك صديقاً.",400);
  if([senderUid,recipientUid].some(v=>!v || v.includes("/") || v==="." || v==="..")) throw httpError("معرف غير صالح.",400);
  const token=await firestoreAccessToken(env);
  const prefix=`projects/${PROJECT_ID}/databases/(default)/documents`;
  const root="https://firestore.googleapis.com/v1/"+prefix;
  const headers={authorization:"Bearer "+token,"content-type":"application/json"};
  async function read(path) {
    const res=await fetch(root+"/"+path,{headers});
    if(res.status===404)return null;
    if(!res.ok)throw httpError("تعذر قراءة الطلب.",503);
    return res.json();
  }
  const requestId=senderUid+"_"+recipientUid;
  const reverseId=recipientUid+"_"+senderUid;
  const paths=["friendRequests/"+requestId,"friendRequests/"+reverseId,
    "friendships/"+senderUid+"/friends/"+recipientUid,"friendships/"+recipientUid+"/friends/"+senderUid,
    "publicProfiles/"+recipientUid];
  const docs=await Promise.all(paths.map(read));
  const status=d=>d?.fields?.status?.stringValue;
  if(!docs[4])throw httpError("العضو غير موجود.",404);
  if(status(docs[2])==="accepted" && status(docs[3])==="accepted")return {status:"accepted",requestId};
  if(status(docs[0])==="pending")return {status:"pending",requestId};
  if(status(docs[1])==="pending")throw httpError("لديك طلب وارد من هذا العضو.",409);
  const pre=d=>d?{updateTime:d.updateTime}:{exists:false};
  const fields=Object.fromEntries(Object.entries({senderUid,recipientUid,memberId:body.memberId,status:"pending"}).map(([k,v])=>[k,{stringValue:v}]));
  const writes=[{update:{name:prefix+"/"+paths[0],fields},currentDocument:pre(docs[0]),updateTransforms:["createdAt","updatedAt"].map(fieldPath=>({fieldPath,setToServerValue:"REQUEST_TIME"}))},
    ...paths.slice(1).map((path,i)=>({verify:prefix+"/"+path,currentDocument:pre(docs[i+1])}))];
  const res=await fetch(root+":commit",{method:"POST",headers,body:JSON.stringify({writes})});
  if(!res.ok)throw httpError("تعذر إرسال الطلب. أعد المحاولة.",409);
  return {status:"pending",requestId};
}
async function listFriendRequests(actor, env, includeHistory) {
  const uid = actor.sub;
  const token = await firestoreAccessToken(env);
  const root = `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}/databases/(default)/documents`;
  const headers = {authorization: 'Bearer ' + token, 'content-type': 'application/json'};

  async function query(ownerField, peerField) {
    const response = await fetch(root + ':runQuery', {
      method: 'POST',
      headers,
      body: JSON.stringify({
        structuredQuery: {
          from: [{collectionId: 'friendRequests'}],
          where: {fieldFilter: {
            field: {fieldPath: ownerField},
            op: 'EQUAL',
            value: {stringValue: uid},
          }},
        },
      }),
    });
    if (!response.ok) throw httpError('تعذر تحميل طلبات الصداقة.', 503);
    const requests = [];
    for (const {document} of await response.json()) {
      const fields = document?.fields;
      const peerUid = fields?.[peerField]?.stringValue;
      const id = document?.name?.split('/').at(-1);
      const status = fields?.status?.stringValue;
      if (fields?.[ownerField]?.stringValue === uid &&
          (status === 'pending' || (includeHistory && ['accepted', 'rejected'].includes(status))) &&
          id && peerUid && peerUid !== uid && !peerUid.includes('/')) {
        const updatedAt = fields.updatedAt?.timestampValue ?? '';
        requests.push({id, uid: peerUid, status, updatedAt, createdAt: fields.createdAt?.timestampValue ?? updatedAt});
      }
    }
    requests.sort((first, second) => Date.parse(second.updatedAt) - Date.parse(first.updatedAt) ||
      second.updatedAt.localeCompare(first.updatedAt));
    return includeHistory ? requests : requests.map(({id, uid}) => ({id, uid}));
  }

  const [incoming, outgoing] = await Promise.all([
    query('recipientUid', 'senderUid'),
    query('senderUid', 'recipientUid'),
  ]);
  return {incoming, outgoing};
}

async function cancelFriendRequest(actor, body, env) {
  const id = body?.requestId;
  if (typeof id !== 'string' || !id || id.length > 300 || id.includes('/') || id === '.' || id === '..') {
    throw httpError('بيانات الطلب غير صحيحة.', 400);
  }
  const prefix = `projects/${PROJECT_ID}/databases/(default)/documents`;
  const root = 'https://firestore.googleapis.com/v1/' + prefix;
  const headers = {authorization: 'Bearer ' + await firestoreAccessToken(env), 'content-type': 'application/json'};
  const name = prefix + '/friendRequests/' + id;
  const read = await fetch(root + '/friendRequests/' + encodeURIComponent(id), {headers});
  if (read.status === 404) return {success: true};
  if (!read.ok) throw httpError('تعذر قراءة الطلب.', 503);
  const doc = await read.json();
  if (doc.fields?.senderUid?.stringValue !== actor.sub) throw httpError('يمكن للمرسل فقط سحب الطلب.', 403);
  if (doc.fields?.status?.stringValue !== 'pending') throw httpError('تم التعامل مع الطلب مسبقاً.', 409);
  const response = await fetch(root + ':commit', {
    method: 'POST',
    headers,
    body: JSON.stringify({writes: [{delete: name, currentDocument: {updateTime: doc.updateTime}}]}),
  });
  if (!response.ok) throw httpError('تعذر سحب الطلب. أعد المحاولة.', 409);
  return {success: true};
}

async function changeFriendship(actor, body, env, remove=false) {
  const valid=v=>typeof v==="string" && v.length>0 && v.length<=300 && !v.includes("/") && v!=="." && v!=="..";
  const uid=actor.sub;
  if(!valid(uid))throw httpError("معرف غير صالح.",400);
  const token=await firestoreAccessToken(env);
  const prefix=`projects/${PROJECT_ID}/databases/(default)/documents`;
  const root="https://firestore.googleapis.com/v1/"+prefix;
  const headers={authorization:"Bearer "+token,"content-type":"application/json"};
  async function read(path) {
    const res=await fetch(root+"/"+path,{headers});
    if(res.status===404)return null;
    if(!res.ok)throw httpError("تعذر قراءة البيانات.",503);
    return res.json();
  }
  const pre=d=>d?{updateTime:d.updateTime}:{exists:false};
  const status=d=>d?.fields?.status?.stringValue;
  let other, writes=[];
  if(remove) {
    other=body?.friendUid;
    if(!valid(other)||other===uid)throw httpError("الصديق غير صالح.",400);
  } else {
    if(!valid(body?.requestId)||typeof body?.accept!=="boolean")throw httpError("بيانات الطلب غير صحيحة.",400);
    const path="friendRequests/"+body.requestId;
    const doc=await read(path);
    if(!doc)throw httpError("الطلب غير موجود.",404);
    if(doc.fields?.recipientUid?.stringValue!==uid)throw httpError("هذا الطلب ليس موجهاً إليك.",403);
    if(status(doc)!=="pending")throw httpError("تم التعامل مع الطلب مسبقاً.",409);
    other=doc.fields?.senderUid?.stringValue;
    if(!valid(other)||other===uid)throw httpError("معرف غير صالح.",400);
    writes.push({update:{name:prefix+"/"+path,fields:{status:{stringValue:body.accept?"accepted":"rejected"}}},updateMask:{fieldPaths:["status"]},currentDocument:pre(doc),updateTransforms:[{fieldPath:"updatedAt",setToServerValue:"REQUEST_TIME"}]});
  }
  if(remove||body.accept) {
    const paths=["friendships/"+uid+"/friends/"+other,"friendships/"+other+"/friends/"+uid];
    const docs=await Promise.all(paths.map(read));
    if(remove && docs.some(d=>status(d)!=="accepted"))throw httpError("الصداقة غير موجودة.",404);
    for(let i=0;i<2;i++){
      const name=prefix+"/"+paths[i];
      if(remove)writes.push({delete:name,currentDocument:pre(docs[i])});
      else writes.push({update:{name,fields:{status:{stringValue:"accepted"},friendUid:{stringValue:i===0?other:uid}}},currentDocument:pre(docs[i]),updateTransforms:[{fieldPath:"createdAt",setToServerValue:"REQUEST_TIME"}]});
    }
  }
  const res=await fetch(root+":commit",{method:"POST",headers,body:JSON.stringify({writes})});
  if(!res.ok)throw httpError("تعذر تحديث الصداقة. أعد المحاولة.",409);
  return remove?{success:true}:{status:body.accept?"accepted":"rejected"};
}
async function uidFor(uid) { const h=await crypto.subtle.digest("SHA-256",new TextEncoder().encode(uid)); return (new DataView(h).getUint32(0,false)&0x7fffffff)||1; }
const wheelPoolTokens = new WeakMap();

function wheelPoolToken(env) {
  const cached = wheelPoolTokens.get(env);
  if (cached && cached.expires > Date.now()) return cached.value;
  const entry = { value: firestoreAccessToken(env), expires: Date.now() + 3000000 };
  wheelPoolTokens.set(env, entry);
  entry.value.catch(() => {
    if (wheelPoolTokens.get(env) === entry) wheelPoolTokens.delete(env);
  });
  return entry.value;
}

async function tribeStore(env, transactional = false, pool = false) {
  const prefix = `projects/${PROJECT_ID}/databases/(default)/documents`;
  const root = 'https://firestore.googleapis.com/v1/' + prefix;
  const headers = {authorization: 'Bearer ' + await (pool ? wheelPoolToken(env) : firestoreAccessToken(env)), 'content-type': 'application/json'};
  let transaction;
  if (transactional) {
    const response = await fetch(root + ':beginTransaction', {
      method: 'POST', headers, body: JSON.stringify({options: {readWrite: {}}}),
    });
    if (!response.ok) throw httpError('تعذر بدء حفظ تحدي الحلفاء.', 503);
    ({transaction} = await response.json());
  }
  return {
    documentName: path => prefix + '/' + path,
    async auditQuery(parent, structuredQuery) {
      const response = await fetch(root + (parent ? '/' + parent : '') + ':runQuery', {
        method: 'POST', headers, body: JSON.stringify({structuredQuery, transaction}),
      });
      if (!response.ok) throw httpError('تعذّر تحميل بيانات الفحص.', 503);
      return (await response.json()).flatMap(row => row.document ? [row.document] : []);
    },
    async auditProfiles(uids) {
      const profiles = new Map();
      for (let offset = 0; offset < uids.length; offset += 50) {
        const response = await fetch(root + ':batchGet', {
          method: 'POST',
          headers,
          body: JSON.stringify({
            documents: uids.slice(offset, offset + 50).map(uid => prefix + '/publicProfiles/' + uid),
            mask: {fieldPaths: ['displayName', 'memberId']},
          }),
        });
        if (!response.ok) throw httpError('تعذّر تحميل أسماء أطراف المحادثة.', 503);
        for (const {found} of await response.json()) {
          if (found) profiles.set(found.name.split('/').at(-1), found);
        }
      }
      return profiles;
    },
    async readMany(paths) {
      const documents = new Map();
      for (let offset = 0; offset < paths.length; offset += 100) {
        const response = await fetch(root + ':batchGet', {
          method: 'POST', headers, body: JSON.stringify({
            documents: paths.slice(offset, offset + 100).map(path => prefix + '/' + path),
            transaction,
          }),
        });
        if (!response.ok) throw httpError('تعذر التحقق من أعضاء الغرفة.', 503);
        for (const {found} of await response.json()) {
          if (found) documents.set(found.name.slice(prefix.length + 1), found);
        }
      }
      return documents;
    },
    async read(path) {
      const query = transaction ? '?transaction=' + encodeURIComponent(transaction) : '';
      const response = await fetch(root + '/' + path + query, {headers});
      if (response.status === 404) return null;
      if (!response.ok) throw httpError('تعذر تحميل القبيلة.', 503);
      return response.json();
    },
    increment(path, gains) {
      return {transform: {
        document: prefix + '/' + path,
        fieldTransforms: Object.entries(gains).map(([fieldPath, value]) =>
          ({fieldPath, increment: {integerValue: String(value)}})),
      }};
    },
    async profileCount(parent, collectionId, accepted) {
      const structuredQuery = {from: [{collectionId}]};
      if (accepted) structuredQuery.where = {fieldFilter: {
        field: {fieldPath: 'status'}, op: 'EQUAL', value: {stringValue: 'accepted'},
      }};
      const response = await fetch(root + '/' + parent + ':runAggregationQuery', {
        method: 'POST', headers, body: JSON.stringify({structuredAggregationQuery: {
          structuredQuery, aggregations: [{alias: 'total', count: {}}],
        }}),
      });
      if (!response.ok) throw httpError('تعذر تحميل الأعداد', 503);
      const rows = await response.json();
      const total = Number(rows.find(row => row.result)?.result?.aggregateFields?.total?.integerValue);
      if (!Number.isSafeInteger(total) || total < 0) throw httpError('تعذر تحميل الأعداد', 503);
      return total;
    },
    async countActiveTribeMarkets(now, limit) {
      const response = await fetch(root + ':runQuery', {
        method: 'POST', headers,
        body: JSON.stringify({
          transaction,
          structuredQuery: {
            from: [{collectionId: 'tribeMarkets'}],
            select: {fields: [{fieldPath: 'endsAt'}]},
            where: {fieldFilter: {
              field: {fieldPath: 'endsAt'}, op: 'GREATER_THAN',
              value: {timestampValue: new Date(now).toISOString()},
            }},
            limit,
          },
        }),
      });
      if (!response.ok) throw httpError('تعذر التحقق من توفر الأسواق.', 503);
      return (await response.json()).filter(row => row.document).length;
    },
    async freeCoinCredits(uid) {
      const response = await fetch(root + ':runQuery', {
        method: 'POST', headers,
        body: JSON.stringify({ transaction, structuredQuery: {
          from: [{ collectionId: 'coinTopUpOrders' }],
          select: { fields: ['coins', 'status', 'purchaseMode', 'priceHalalas']
            .map(fieldPath => ({ fieldPath })) },
          where: { fieldFilter: {
            field: { fieldPath: 'uid' }, op: 'EQUAL', value: { stringValue: uid },
          } },
        } }),
      });
      if (!response.ok) throw httpError('تعذر قراءة رصيد المحفظة.', 503);
      return (await response.json()).reduce((sum, row) => {
        const fields = row.document?.fields;
        if (fields?.status?.stringValue !== 'approved' ||
            !['free', 'ownerGift', 'agencyTransfer'].includes(fields.purchaseMode?.stringValue) ||
            fields.priceHalalas?.integerValue !== '0') return sum;
        return Math.min(Number.MAX_SAFE_INTEGER, sum + Number(fields.coins.integerValue));
      }, 0);
    },
    async memberPage(after, limit) {
      const response = await fetch(root + ':runQuery', {
        method: 'POST', headers,
        body: JSON.stringify({ structuredQuery: {
          from: [{ collectionId: 'users' }],
          select: { fields: [{ fieldPath: '__name__' }] },
          orderBy: [{ field: { fieldPath: '__name__' }, direction: 'ASCENDING' }],
          ...(after && { startAt: { values: [{ referenceValue: after }], before: false } }),
          limit,
        } }),
      });
      if (!response.ok) throw httpError('تعذر قراءة قائمة الأعضاء.', 503);
      return (await response.json()).flatMap(row => row.document ? [row.document.name] : []);
    },
    write(path, previous, fields, timestamp) {
      return {
        update: {name: prefix + '/' + path, fields},
        updateMask: {fieldPaths: Object.keys(fields)},
        currentDocument: previous ? {updateTime: previous.updateTime} : {exists: false},
        ...(timestamp && {updateTransforms: [{fieldPath: timestamp, setToServerValue: 'REQUEST_TIME'}]}),
      };
    },
    remove(doc) {
      return {delete: doc.name, currentDocument: {updateTime: doc.updateTime}};
    },
    async rollback() {
      if (transaction) await fetch(root + ':rollback', {
        method: 'POST', headers, body: JSON.stringify({transaction}),
      });
    },
    async commit(writes) {
      const response = await fetch(root + ':commit', {
        method: 'POST', headers, body: JSON.stringify({writes, transaction}),
      });
      if (response.ok) {
        transaction = undefined;
        return;
      }
      const body = await response.json().catch(() => ({}));
      if (['ALREADY_EXISTS', 'FAILED_PRECONDITION', 'ABORTED'].includes(body.error?.status)) {
        throw httpError('تغيّرت بيانات القبيلة. أعد المحاولة.', 409);
      }
      throw httpError('تعذر حفظ بيانات القبيلة.', 503);
    },
  };
}
export async function sealWheelPool(env, id, closesAt) {
  return sealSpaceWheelPool(await tribeStore(env, false, true), id, closesAt);
}

async function withConvoyTransaction(env, action) {
  const db = await tribeStore(env, true);
  try {
    return await action(db);
  } finally {
    await db.rollback().catch(() => {});
  }
}

export class RoyalConvoyRoom extends RoyalConvoyArena {
  capture(event) {
    return withConvoyTransaction(this.env, db => recordConvoyCapture(db, event));
  }

  award(raid) {
    return withConvoyTransaction(this.env, db => awardRoyalConvoy(db, raid));
  }
}

function worldConvoy(env) {
  if (!env.ROYAL_CONVOY) throw httpError('قافلة المملكة غير متاحة حاليًا.', 503);
  return env.ROYAL_CONVOY.get(env.ROYAL_CONVOY.idFromName('world'));
}

export class ConvoyDuelRoom extends ConvoyArena {
  recordCapture(event) {
    return withConvoyTransaction(this.env, db => recordConvoyCapture(db, event));
  }
}

const convoyCaseFilter = (fieldPath, op, value) => ({ fieldFilter: {
  field: { fieldPath }, op, value,
} });

async function settleConvoyPrison(env) {
  const now = Date.now();
  const lookup = await tribeStore(env);
  const matches = await lookup.auditQuery('', {
    from: [{ collectionId: 'convoyCaptivities' }],
    select: { fields: [{ fieldPath: '__name__' }] },
    where: { compositeFilter: { op: 'AND', filters: [
      convoyCaseFilter('settleAt', 'GREATER_THAN', { integerValue: '0' }),
      convoyCaseFilter('settleAt', 'LESS_THAN_OR_EQUAL', { integerValue: String(now) }),
    ] } },
    limit: 25,
  });
  for (const match of matches) {
    const id = match.name.split('/').at(-1);
    try {
      await withConvoyTransaction(env, db => settleConvoyCaptivity(db, id, now));
    } catch (error) {
      console.error('Convoy prison settlement:', error.message);
    }
  }
}

export default {
  async scheduled(_event, env, context) {
    if (env.CONVOY_DUELS) context.waitUntil(settleConvoyPrison(env).catch(error => {
      console.error('Convoy prison:', error.message);
    }));
    context.waitUntil((async () => {
      const lookup = await tribeStore(env);
      const state = await lookup.read('appConfig/palace');
      if (state?.fields?.enabled?.booleanValue !== true) return;
      const epoch = state.fields.epoch?.stringValue;
      const now = Date.now();
      const results = await Promise.allSettled(palaceSites.map(async site => {
        if (!palaceSiteDue(await lookup.read('palaceObjectives/' + site), epoch, now)) return;
        const store = await tribeStore(env, true);
        try {
          await settlePalaceSite(site, store, now);
        } finally {
          await store.rollback().catch(() => {});
        }
      }));
      for (const result of results) {
        if (result.status === 'rejected') console.error('Palace settlement:', result.reason?.message);
      }
    })());
  },
  async fetch(request,env) {
  const origin=request.headers.get("Origin")||"*";
  if(request.method==="OPTIONS") return new Response(null,{status:204,headers:{
    "access-control-allow-origin":origin,"access-control-allow-methods":"POST, OPTIONS",
    "access-control-allow-headers":"authorization, content-type","access-control-max-age":"86400","vary":"Origin"}});
  if (request.method === "GET" && new URL(request.url).pathname === "/rtc/capabilities")
    return reply({listenerTokens:true,accountBans:true},200,origin);
  if (request.method === "GET" && new URL(request.url).pathname === "/alliances/capabilities")
    return reply({allianceChallenges:true},200,origin);
  if (request.method === "GET" && new URL(request.url).pathname === "/tribe-markets/capabilities")
    return reply({resourceMarkets: true, defaultMarketLimit, marketRentalDays}, 200, origin);
  if (request.method === 'GET' && new URL(request.url).pathname === '/palace/capabilities')
    return reply({palaceCapture: true, palaceDays: 3, towerDays: 1}, 200, origin);
  const path = new URL(request.url).pathname;
  if (request.method === 'GET' && path === '/royal-convoy/announcement') {
    try {
      const result = await worldConvoy(env).fetch('https://royal.internal/announcement');
      return reply(await result.json(), result.status, origin);
    } catch (error) {
      return reply({error: error.message}, error.status ?? 503, origin);
    }
  }
  if (request.method === 'GET' && path === '/royal-convoy/play') {
    try {
      const target = new URL('https://royal.internal/play');
      target.search = new URL(request.url).search;
      return await worldConvoy(env).fetch(new Request(target, request));
    } catch (error) {
      return reply({error: error.message}, error.status ?? 503, origin);
    }
  }
  if (request.method === 'GET' && path === '/convoy-duel/play') {
    if (!env.CONVOY_DUELS) return reply({error: 'المبارزة غير متاحة حاليًا.'}, 503, origin);
    const from = new URL(request.url);
    const destination = new URL('https://convoy.internal/play');
    destination.searchParams.set('ticket', from.searchParams.get('ticket') || '');
    const room = env.CONVOY_DUELS.get(env.CONVOY_DUELS.idFromName('kingdom-road'));
    return room.fetch(new Request(destination, request));
  }
  if(request.method!=="POST") return reply({error:"استخدم POST فقط."},405,origin);
  try {
    const m=(request.headers.get("Authorization")||"").match(/^Bearer\s+(.+)$/i);
    if(!m) return reply({error:"يجب تسجيل الدخول أولاً."},401,origin);
    const user=await verify(m[1]);
    const ban = await firestoreDocument(`accountBans/${encodeURIComponent(user.sub)}`, m[1]);
    if (ban) throw httpError("هذا الحساب موقوف من روقكسا.");
    const body=await request.json();
    if (path.startsWith('/royal-convoy/')) {
      const action = path.slice('/royal-convoy/'.length);
      const room = worldConvoy(env);
      const isOwner = user.roqksaOwner === true && Boolean(env.ROQKSA_OWNER_UID) &&
        user.sub === env.ROQKSA_OWNER_UID;
      if (['owner-state', 'settings', 'start'].includes(action)) {
        if (!isOwner) throw httpError('إدارة القافلة للمالك فقط.', 403);
        const result = await room.fetch('https://royal.internal/' + (action === 'start' ? 'start' : 'settings'),
          action === 'owner-state' ? undefined : {method: 'POST', body: JSON.stringify(body)});
        return reply(await result.json(), result.status, origin);
      }
      const db = await tribeStore(env);
      const [membership, prison] = await Promise.all([
        db.read('tribeMemberships/' + user.sub), db.read('convoyPrisonerLocks/' + user.sub),
      ]);
      const tribe = membership?.fields?.tribeId?.stringValue;
      if (!tribe) throw httpError('انضم إلى قبيلة أولًا.', 403);
      const [tribeDoc, city] = await Promise.all([
        db.read('tribes/' + tribe), db.read('tribes/' + tribe + '/game/city'),
      ]);
      if (!city) throw httpError('يجب تأسيس القلعة أولًا.', 403);
      const leader = tribeDoc?.fields?.leaderUid?.stringValue === user.sub;
      const tribeName = tribeDoc?.fields?.name?.stringValue || 'القبيلة';
      if (action === 'context') return reply({tribe, tribeName, leader}, 200, origin);
      if (prison) throw httpError('ملكك في الأسر.', 409);
      if (action === 'ticket') {
        if (body.tribeId !== tribe) throw httpError('هذه الخريطة لقبيلة أخرى.', 403);
        const spawn = Number.isFinite(body.x) && Number.isFinite(body.y) &&
          body.x >= 0 && body.x <= 1000 && body.y >= 0 && body.y <= 1000
          ? {x: body.x, y: body.y} : null;
        const result = await room.fetch('https://royal.internal/ticket', {method: 'POST',
          body: JSON.stringify({uid: user.sub, tribe, leader, name: tribeName, spawn})});
        return reply(await result.json(), result.status, origin);
      }
      if (action === 'voice') {
        const response = await room.fetch('https://royal.internal/participant', {
          method: 'POST', body: JSON.stringify({uid: user.sub}),
        });
        const {raid, playing} = await response.json();
        if (!playing || raid?.phase !== 'open' || raid.id !== body.raidId) {
          throw httpError('الصوت متاح أثناء هجوم القافلة للمشاركين.', 403);
        }
        if (!env.AGORA_APP_ID || !env.AGORA_APP_CERTIFICATE) throw httpError('الصوت غير متاح حاليًا.', 503);
        const uid = await uidFor(user.sub);
        const channel = 'royal_' + raid.id.replaceAll('-', '');
        if (body.channelName !== channel) throw httpError('قناة القافلة غير صالحة.', 400);
        const role = body.role === 'speaker' ? 'speaker' : 'listener';
        const rtc = role === 'speaker' ? RtcRole.PUBLISHER : RtcRole.SUBSCRIBER;
        const ttl = 90;
        const token = RtcTokenBuilder.buildTokenWithUid(env.AGORA_APP_ID, env.AGORA_APP_CERTIFICATE,
          channel, uid, rtc, ttl, ttl);
        return reply({appId: env.AGORA_APP_ID, channelName: channel, role, uid, token, expiresIn: ttl}, 200, origin);
      }
      throw httpError('إجراء القافلة غير متاح.', 404);
    }
    if (path.startsWith('/king-armor/')) {
      const action = path.slice('/king-armor/'.length);
      const now = Date.now();
      const isOwner = user.roqksaOwner === true && Boolean(env.ROQKSA_OWNER_UID) &&
        user.sub === env.ROQKSA_OWNER_UID;
      const state = await withConvoyTransaction(env, async db => {
        const member = await db.read('tribeMemberships/' + user.sub);
        if (!member && !isOwner) throw httpError('الدروع متاحة لأعضاء القلاع.', 403);
        return kingArmorAction(db, user.sub, action, body, now, isOwner);
      });
      return reply(state, 200, origin);
    }
    if (path.startsWith('/convoy-prison/')) {
      const action = path.slice('/convoy-prison/'.length);
      const now = Date.now();
      if (action === 'list') {
        const db = await tribeStore(env);
        const lock = await db.read('convoyPrisonerLocks/' + user.sub);
        const id = lock?.fields?.caseId?.stringValue;
        const [ownCase, captives] = await Promise.all([
          id ? db.read('convoyCaptivities/' + id) : null,
          db.auditQuery('', {
            from: [{ collectionId: 'convoyCaptivities' }],
            where: convoyCaseFilter('activeCaptor', 'EQUAL', { stringValue: user.sub }),
            limit: 25,
          }),
        ]);
        return reply({ ownCase: prisonState(ownCase), captives: captives.map(prisonState) }, 200, origin);
      }
      const state = await withConvoyTransaction(env,
        db => convoyPrisonAction(db, user.sub, action, body, now));
      return reply(state, 200, origin);
    }
    if (path === '/convoy-duel/ticket') {
      if (env.ROYAL_CONVOY) {
        const response = await worldConvoy(env).fetch('https://royal.internal/announcement');
        const {raid} = await response.json();
        if (raid?.phase === 'protected') throw httpError('الهجوم مقفول حتى تنتهي حماية القافلة.', 409);
      }
      if (!env.CONVOY_DUELS) throw httpError('المبارزة غير متاحة حاليًا.', 503);
      const db = await tribeStore(env);
      const [membership, prisonLock] = await Promise.all([
        db.read('tribeMemberships/' + user.sub),
        db.read('convoyPrisonerLocks/' + user.sub),
      ]);
      if (prisonLock) throw httpError('ملكك في السجن. راجع شاشة الأسر والفدية.', 409);
      const tribe = membership?.fields?.tribeId?.stringValue;
      if (!tribe || tribe !== body?.tribeId) throw httpError('المبارزة متاحة لأعضاء القلعة.', 403);
      if (!await db.read('tribes/' + tribe + '/game/city')) {
        throw httpError('يجب إنشاء القلعة أولًا.', 403);
      }
      const room = env.CONVOY_DUELS.get(env.CONVOY_DUELS.idFromName('kingdom-road'));
      const ambush = body.ambush === true;
      let friendEscorts = [];
      if (ambush) {
        const esc = await room.fetch('https://convoy.internal/escorts');
        const candidates = (await esc.json()).filter(candidate => candidate.tribe !== tribe);
        const verified = await Promise.all(candidates.map(async candidate => {
          const friend = await db.read('friendships/' + user.sub + '/friends/' + candidate.uid);
          return friend?.fields?.status?.stringValue === 'accepted' ? candidate.matchId : null;
        }));
        friendEscorts = verified.filter(Boolean);
      }
      const ticket = await room.fetch('https://convoy.internal/ticket', {
        method: 'POST',
        body: JSON.stringify({ uid: user.sub, tribe, ambush, friendEscorts }),
      });
      return reply(await ticket.json(), ticket.status, origin);
    }
    if (path.startsWith('/owner/message-audit/')) {
      const isOwner = user.roqksaOwner === true &&
        Boolean(env.ROQKSA_OWNER_UID) && user.sub === env.ROQKSA_OWNER_UID;
      if (!isOwner) throw httpError('شاشة فحص الرسائل مخصصة للمالك.', 403);
      const action = path.slice('/owner/message-audit/'.length);
      const db = await tribeStore(env);
      return reply(await handleMessageAudit(action, user.sub, body, db,
        memberId => lookupMemberId(user, {memberId}, env), isOwner), 200, origin);
    }
    if (path.startsWith('/premium-ids/')) {
      const action = path.slice('/premium-ids/'.length);
      const isOwner = user.roqksaOwner === true &&
        Boolean(env.ROQKSA_OWNER_UID) && user.sub === env.ROQKSA_OWNER_UID;
      if (action !== 'purchase' && !isOwner)
        throw httpError('هذه الصلاحية للمالك فقط.', 403);
      const store = await tribeStore(env, true);
      try {
        return reply(await handlePremiumIdStore(action, user.sub, body, store, isOwner), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path === '/chat-frames/purchase') {
      const store = await tribeStore(env, true);
      try {
        return reply(await purchaseChatFrame(user.sub, body, store), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path.startsWith('/voice-waves/')) {
      const store = await tribeStore(env, true);
      try {
        const action = path.slice('/voice-waves/'.length);
        return reply(await handleVoiceWave(action, user.sub, body, store), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path === '/profile-photos/subscribe') {
      const store = await tribeStore(env, true);
      try {
        return reply(await activateProfilePhotoSubscription(user.sub, body, store), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path === '/wheel-wallet/owner-preview') {
      if (user.roqksaOwner !== true || (env.ROQKSA_OWNER_UID && user.sub !== env.ROQKSA_OWNER_UID))
        throw httpError('هذه الصلاحية للمالك فقط.', 403);
      if (!Number.isSafeInteger(body?.id) || body.id < 1)
        throw httpError('رقم الجولة غير صالح.', 400);
      const preview = await env.SPACE_WHEEL_SERVICE?.preview(body.id);
      return reply(preview ?? {}, 200, origin);
    }
    if (path === '/wheel-wallet/admin') {
      if (user.roqksaOwner !== true || (env.ROQKSA_OWNER_UID && user.sub !== env.ROQKSA_OWNER_UID))
        throw httpError('هذه الصلاحية للمالك فقط.', 403);
      if (!env.SPACE_WHEEL_SERVICE) throw httpError('إدارة العجلة غير متاحة حاليًا.', 503);
      const input = body?.settings;
      if (input !== undefined && (typeof input?.autoConfirm !== 'boolean' ||
          (input.reserve !== undefined && (typeof input.reserve !== 'string' ||
            !/^[0-9]{1,16}$/.test(input.reserve) || BigInt(input.reserve) > BigInt(Number.MAX_SAFE_INTEGER))))) {
        throw httpError('تحقق من طريقة التثبيت ومبلغ الاحتياطي.', 400);
      }
      const settings = await env.SPACE_WHEEL_SERVICE.settings(input && {
        autoConfirm: input.autoConfirm,
        ...(input.reserve === undefined ? {} : { reserve: String(BigInt(input.reserve)) }),
      });
      return reply(settings, 200, origin);
    }
    if (path.startsWith('/wheel-wallet/')) {
      const action = path.slice('/wheel-wallet/'.length);
      const result = await handleWheelWallet(action, user.sub, body, await tribeStore(env),
        path => readWalletRound(env.SPACE_WHEEL_SERVICE, path));
      return reply(result, 200, origin);
    }
    if (path.startsWith('/coin-agency/')) {
      const action = path.slice('/coin-agency/'.length);
      const isOwner = user.roqksaOwner === true &&
        (!env.ROQKSA_OWNER_UID || user.sub === env.ROQKSA_OWNER_UID);
      const store = await tribeStore(env, !['status', 'dashboard', 'owner-dashboard'].includes(action));
      try {
        return reply(await handleCoinAgency(action, user.sub, body ?? {}, store,
          async (memberId, transaction) =>
            (await lookupMemberId(user, {memberId}, env, transaction)).uid,
          isOwner), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path.startsWith('/owner/coin-gifts/')) {
      if (user.roqksaOwner !== true || (env.ROQKSA_OWNER_UID && user.sub !== env.ROQKSA_OWNER_UID))
        throw httpError('هذه الصلاحية للمالك فقط.', 403);
      const action = path.slice('/owner/coin-gifts/'.length);
      const store = await tribeStore(env);
      const result = await handleCoinGift(action, user.sub, body, store, async memberId =>
        (await lookupMemberId(user, { memberId }, env)).uid);
      return reply(result, 200, origin);
    }
    if (path.startsWith('/farm-wheel/')) {
      const isOwner = user.roqksaOwner === true && user.sub === env.ROQKSA_OWNER_UID;
      const action = path.slice('/farm-wheel/'.length);
      const handler = action.startsWith('round-') ? handleFarmRounds : handleFarmWheel;
      const result = await handler(action, user, body, await farmWheelStore(env), isOwner);
      return reply(result, 200, origin);
    }
    if (path.startsWith('/alliances/')) {
      const action = path.slice('/alliances/'.length);
      const isOwner = user.roqksaOwner === true && user.sub === env.ROQKSA_OWNER_UID;
      const store = await tribeStore(env, !['status', 'visibility', 'voice'].includes(action));
      let result;
      try {
        result = await handleAlliance(action, user, body, store, isOwner);
      } finally {
        await store.rollback().catch(() => {});
      }
      if (action !== 'voice') return reply(result, 200, origin);
      if (!env.AGORA_APP_ID || !env.AGORA_APP_CERTIFICATE)
        throw httpError('إعدادات Agora غير مكتملة.', 503);
      const uid = await uidFor(user.sub);
      const role = result.role === 'speaker' ? RtcRole.PUBLISHER : RtcRole.SUBSCRIBER;
      const ttl = 180;
      const token = RtcTokenBuilder.buildTokenWithUid(env.AGORA_APP_ID, env.AGORA_APP_CERTIFICATE,
        result.channel, uid, role, ttl, ttl);
      return reply({appId: env.AGORA_APP_ID, channelName: result.channel, role: result.role,
        token, uid, expiresIn: ttl}, 200, origin);
    }
    if (path.startsWith('/palace/')) {
      const action = path.slice('/palace/'.length);
      const isOwner = user.roqksaOwner === true &&
        (!env.ROQKSA_OWNER_UID || user.sub === env.ROQKSA_OWNER_UID);
      const store = await tribeStore(env, action !== 'status');
      try {
        return reply(await handlePalace(action, user.sub, body, store, isOwner), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path === '/tribe-battles/resolve') {
      const store = await tribeStore(env, true);
      try {
        return reply(await resolveTribeBattle(user.sub, body, store), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if(path==='/room-baloot'){
      const db=await tribeStore(env,true);
      try{return reply(await roomBaloot(user.sub,body,db),200,origin);}
      finally{await db.rollback().catch(()=>{});}
    }
    if (path.startsWith('/jackaroo/')) {
      const store = await tribeStore(env, true);
      try {
        return reply(await handleJackaroo(path.slice('/jackaroo/'.length), user.sub, body, store), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path.startsWith('/room-gifts/')) {
      const action = path.slice('/room-gifts/'.length);
      const isOwner = user.roqksaOwner === true &&
        (!env.ROQKSA_OWNER_UID || user.sub === env.ROQKSA_OWNER_UID);
      const store = await tribeStore(env, true);
      try {
        return reply(await handleRoomGift(action, user.sub, body, store, isOwner), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path.startsWith('/castle-bag/')) {
      const action = path.slice('/castle-bag/'.length);
      const isOwner = user.roqksaOwner === true &&
        (!env.ROQKSA_OWNER_UID || user.sub === env.ROQKSA_OWNER_UID);
      const store = await tribeStore(env, action !== 'state');
      try {
        return reply(await handleCastleBag(action, user.sub, body, store, isOwner), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path.startsWith('/castle-market-packs/')) {
      const action = path.slice('/castle-market-packs/'.length);
      const isOwner = user.roqksaOwner === true &&
        (!env.ROQKSA_OWNER_UID || user.sub === env.ROQKSA_OWNER_UID);
      const store = await tribeStore(env, true);
      try {
        return reply(await handleCastleMarketPack(action, user.sub, body, store, isOwner), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path.startsWith('/castle-skins/')) {
      const action = path.slice('/castle-skins/'.length);
      const isOwner = user.roqksaOwner === true &&
        (!env.ROQKSA_OWNER_UID || user.sub === env.ROQKSA_OWNER_UID);
      const store = await tribeStore(env, true);
      try {
        return reply(await handleCastleSkin(action, user.sub, body, store, isOwner), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path.startsWith('/tribe-markets/')) {
      const action = path.slice('/tribe-markets/'.length);
      const isOwner = user.roqksaOwner === true &&
        (!env.ROQKSA_OWNER_UID || user.sub === env.ROQKSA_OWNER_UID);
      const store = await tribeStore(env, true);
      try {
        return reply(await handleTribeMarket(action, user.sub, body, store, isOwner), 200, origin);
      } finally {
        await store.rollback().catch(() => {});
      }
    }
    if (path.startsWith('/tribes/')) {
      return reply(await handleTribe(path.slice('/tribes/'.length), user, body, await tribeStore(env)), 200, origin);
    }
    if (path === '/improv' || path === '/truth-mic') {
      const db=await tribeStore(env,body?.action==='start'||body?.action==='volunteer');
      try { return reply(await improvAction(user,body,env,db,path==='/truth-mic'),200,origin); }
      finally { await db.rollback(); }
    }
    if (path === '/hidden-game') {
      const {action,roomId,target,seat,effect,enabled} = body || {};
      const owner = user.roqksaOwner === true && (!env.ROQKSA_OWNER_UID || user.sub === env.ROQKSA_OWNER_UID);
      const valid = id => typeof id==='string' && /^[A-Za-z0-9_-]{1,128}$/.test(id);
      if(!valid(roomId) || !['lookup','toggle','invite'].includes(action)) throw httpError('رقم غرفة غير صالح',400);
      if(action!=='invite' && !owner) throw httpError('للمالك فقط',403);
      const db=await tribeStore(env);
      const key=action==='lookup' ? (await db.read('roomPublicIds/'+roomId))?.fields?.roomId?.stringValue ?? roomId : roomId;
      if(!valid(key)) throw httpError('غرفة غير صالحة',400);
      const base='rooms/'+key;
      const doc=await db.read(base);
      if(!doc) throw httpError('الغرفة غير موجودة',404);
      const r=doc.fields;
      if(action==='invite'){
        if(r.hostId?.stringValue!==user.sub || !r.active?.booleanValue || !r.hiddenGameEnabled?.booleanValue)
          throw httpError('الدعوة غير متاحة',403);
        if(!valid(target)||target===user.sub||!Number.isInteger(seat)||seat<0||
           seat>=Number(r.seatCount?.integerValue??12)||!['robot','deep','echo'].includes(effect)||
           ['lockedSeats','mutedSeats'].some(k=>r[k]?.arrayValue?.values?.some(x=>Number(x.integerValue)===seat)))
          throw httpError('تعذّر استخدام المقعد',400);
        const invite=base+'/seatInvitations/'+target;
        const [guest,prior,moderation,ban]=await Promise.all([db.read(base+'/participants/'+target),db.read(invite),db.read(base+'/moderation/'+target),db.read('accountBans/'+target)]);
        if(!guest||guest.fields.seatIndex?.integerValue!=null||ban||moderation?.fields?.muted?.booleanValue||
           moderation?.fields?.kicked?.booleanValue||!(Date.parse(guest.fields.lastSeenAt?.timestampValue)>Date.now()-100000))
          throw httpError('الضيف غير متاح',409);
        await db.commit([{verify:doc.name,currentDocument:{updateTime:doc.updateTime}},
          db.write(invite,prior,{seatIndex:{integerValue:String(seat)},hiddenEffect:{stringValue:effect}},'createdAt')]);
        return reply({ok:true},200,origin);
      }
      if(action==='toggle'){
        if(typeof enabled!=='boolean') throw httpError('اختيار غير صالح',400);
        await db.commit([db.write(base,doc,{hiddenGameEnabled:{booleanValue:enabled}})]);
      }
      return reply({roomId:key,title:r.title?.stringValue||key,enabled:action==='toggle'?enabled:r.hiddenGameEnabled?.booleanValue===true},200,origin);
    }
    if (path === '/game-themes') {
      const owner = await themeOwner(user,env);
      const db = await tribeStore(env,body?.action==='buy');
      try {
        return reply(await gameThemes(db,user.sub,owner,body),200,origin);
      } finally {
        await db.rollback().catch(()=>{});
      }
    }
    if (path === '/vip/labels') {
      const owner=user.roqksaOwner===true && !!user.sub && (!env.ROQKSA_OWNER_UID || user.sub===env.ROQKSA_OWNER_UID);
      const {action,key,value,previous}=body||{};
      if(action!=='read' && !owner) throw httpError('التعديل للمالك فقط',403);
      if(!['read','save'].includes(action)) throw httpError('طلب غير صالح',400);
      const db=await tribeStore(env);
      const id='appConfig/vipLabels';
      const doc=await db.read(id);
      const labels=JSON.parse(doc?.fields?.labels?.stringValue||'{}');
      if(action==='save'){
        const regular=/^(title|rules|ruleButton|support|current|inactive|points|growth|paused|complete|remaining|setup|instant|history|upgrade|decor|equip|remove|available|equipped|allBadges|freeNotice|freeDetail|frameInfo|approved|left|reached|towards)$/;
        const perLevel=/^l(?:[1-9]|1[0-9])_(name|heading|preview|seat|sample|speaker|waveGift|giftInfo|arrival|empty|soundWave|royalFrame|rankBadge|specialId|entranceEffect|chatBubble|vipSupport|roomImmunity|giftBox)$/;
        if(typeof key!=='string'||!(regular.test(key)||perLevel.test(key))||
           (value!==null&&(typeof value!=='string'||!value.trim()||value.length>(key==='rules'?1600:100)||/[\u0000-\u0008\u000b-\u001f\u202a-\u202e]/.test(value))))
          throw httpError('نص غير صالح',400);
        if((labels[key]??null)!==previous)throw httpError('تغير النص. أعد فتح الصفحة قبل الحفظ',409);
        if(value===null)delete labels[key];else labels[key]=value.trim();
        await db.commit([db.write(id,doc,{labels:{stringValue:JSON.stringify(labels)}})]);
      }
      return reply({owner,labels},200,origin);
    }
    if (path === '/owner/dashboard') {
      if (user.roqksaOwner !== true || !user.sub || (env.ROQKSA_OWNER_UID && user.sub !== env.ROQKSA_OWNER_UID))
        throw httpError('للمالك فقط', 403);
      const db = await tribeStore(env);
      const now = Date.now(), day = 86400000, zone = 10800000;
      const today = Math.floor((now + zone) / day) * day - zone;
      const start = today - 6 * day;
      const root = 'https://firestore.googleapis.com/v1/projects/' + PROJECT_ID + '/databases/(default)/documents';
      const headers = {authorization:'Bearer ' + await firestoreAccessToken(env), 'content-type':'application/json'};
      const filter = (fieldPath,value,op='EQUAL') => ({fieldFilter:{field:{fieldPath},op,value}});
      const since = (key,time) => filter(key,{timestampValue:new Date(time).toISOString()},'GREATER_THAN_OR_EQUAL');
      async function query(collectionId,where,keys) {
        const q = {from:[{collectionId}],where};
        if(keys) q.select = {fields:keys.map(fieldPath=>({fieldPath}))};
        const res = await fetch(root+(keys?':runQuery':':runAggregationQuery'),{method:'POST',headers,
          body:JSON.stringify(keys?{structuredQuery:q}:{structuredAggregationQuery:{structuredQuery:q,aggregations:[{alias:'total',count:{}}]}})});
        if(!res.ok) throw httpError('تعذرت قراءة الإحصائيات',503);
        const rows = await res.json();
        if(!keys) return Number(rows[0].result.aggregateFields.total.integerValue);
        return rows.filter(row=>row.document).map(row=>row.document);
      }
      const fields = ['status','purchaseMode','coins','priceHalalas','reviewedAt','createdAt'];
      const [presence,rooms,registered,reports,paid,transfers] = await Promise.all([
        query('memberPresence',since('lastSeenAt',now-240000),['online','lastSeenAt']),
        query('rooms',filter('active',{booleanValue:true})),
        query('users',since('createdAt',today)),
        query('safetyReports',filter('status',{stringValue:'open'})),
        query('coinTopUpOrders',since('reviewedAt',start),fields),
        query('coinTopUpOrders',since('createdAt',start),fields)
      ]);
      const revenue = Array(7).fill(0), agency = Array(7).fill(0);
      function add(docs,series,kind,key,date) {
        for(const {fields:f} of docs) {
          if(f.status?.stringValue !== 'approved' || (f.purchaseMode?.stringValue ?? 'paid') !== kind) continue;
          const time = Date.parse(f[date]?.timestampValue);
          if(time>=start && time<=now) series[Math.floor((time-start)/day)] += Number(f[key]?.integerValue || 0);
        }
      }
      add(paid,revenue,'paid','priceHalalas','reviewedAt');
      add(transfers,agency,'agencyTransfer','coins','createdAt');
      const live = presence.filter(p=>p.fields?.online?.booleanValue === true &&
        Date.parse(p.fields.lastSeenAt.timestampValue)<=now).sort((a,b)=>b.fields.lastSeenAt.timestampValue.localeCompare(a.fields.lastSeenAt.timestampValue))
        .map(p=>p.name.split('/').pop());
      const offset = Number.isSafeInteger(body?.offset) && body.offset>=0 ? body.offset : 0;
      const ids = live.slice(offset,offset+5);
      const members = await Promise.all(ids.map(async uid=>{
        const id = encodeURIComponent(uid);
        const [profile,location,wallet,credits] = await Promise.all([
          db.read('publicProfiles/'+id),db.read('roomLocations/'+id),db.read('wallets/'+id),db.freeCoinCredits(uid)]);
        const p = profile?.fields || {};
        const roomId = location?.fields?.roomId?.stringValue;
        const room = roomId && Date.parse(location.fields.updatedAt?.timestampValue)>now-240000
          ? (await db.read('rooms/'+encodeURIComponent(roomId)))?.fields : null;
        const visible = room?.active?.booleanValue && room.visibility?.stringValue==='public';
        return {uid,name:p.displayName?.stringValue || 'عضو',memberId:p.memberId?.stringValue || '',
          photo:p.photoUrl?.stringValue || '',vipLevel:Number(p.vipLevel?.integerValue||0),
          chargeVipLevel:Number(p.chargeVipLevel?.integerValue||0),officialVipLevel:p.officialVipLevel?Number(p.officialVipLevel.integerValue):null,
          coins:Math.max(0,credits+Number(wallet?.fields?.spaceCoinDelta?.integerValue||0)),
          roomId:visible?roomId:'',room:visible?room.title?.stringValue || 'غرفة عامة':''};
      }));
      return reply({online:live.length,rooms,registered,reports,revenue,agency,members,start,offset},200,origin);
    }
    if (path === '/profile/stats') {
      const target = body?.target;
      const valid = value => typeof value === 'string' && /^[a-zA-Z0-9_-]{1,128}$/.test(value);
      if (!valid(target) || !valid(user.sub)) throw httpError('معرف غير صالح', 400);
      const desired = body.liked;
      if (desired !== undefined && (typeof desired !== 'boolean' || target === user.sub)) {
        throw httpError('إعجاب غير متاح', 400);
      }
      const db = await tribeStore(env);
      const parent = 'publicProfiles/' + target;
      const reaction = parent + '/profileLikes/' + user.sub;
      const [profile, previous] = await Promise.all([db.read(parent), db.read(reaction)]);
      if (!profile) throw httpError('الملف غير موجود', 404);
      if (desired !== undefined && desired !== Boolean(previous)) {
        const name = db.documentName(reaction);
        await db.commit([desired
          ? {update: {name, fields: {liked: {booleanValue: true}}}, currentDocument: {exists: false}}
          : {delete: name, currentDocument: {updateTime: previous.updateTime}}]);
      }
      const [friends, likes] = await Promise.all([
        db.profileCount('friendships/' + target, 'friends', true),
        db.profileCount(parent, 'profileLikes', false),
      ]);
      return reply({friends, likes, liked: desired ?? Boolean(previous)}, 200, origin);
    }
    if (path === '/friends/cancel') {
      return reply(await cancelFriendRequest(user, body, env), 200, origin);
    }
    if (path === '/friends/requests') {
      return reply(await listFriendRequests(user, env, body?.includeHistory === true), 200, origin);
    }
    if(new URL(request.url).pathname === "/friends/respond") {
      return reply(await changeFriendship(user,body,env),200,origin);
    }
    if(new URL(request.url).pathname === "/friends/remove") {
      return reply(await changeFriendship(user,body,env,true),200,origin);
    }
    if(new URL(request.url).pathname === "/friends/send") {
      return reply(await sendFriendRequest(user,body,env),200,origin);
    }
    if(new URL(request.url).pathname === "/member-id/lookup") {
      return reply(await lookupMemberId(user,body,env),200,origin);
    }
    if(new URL(request.url).pathname === "/member-id/ensure") {
      return reply(await ensureMemberId(user,env),200,origin);
    }
    if(new URL(request.url).pathname === "/owner/premium-id/revoke") {
      if(user.roqksaOwner !== true || !env.ROQKSA_OWNER_UID || user.sub !== env.ROQKSA_OWNER_UID)
        throw httpError("هذه الصلاحية للمالك فقط.",403);
      return reply(await revokePremiumId(user,body,env),200,origin);
    }
    if(new URL(request.url).pathname === "/owner/premium-id/grant") {
      if(user.roqksaOwner !== true || !env.ROQKSA_OWNER_UID || user.sub !== env.ROQKSA_OWNER_UID)
        throw httpError("هذه الصلاحية للمالك فقط.",403);
      return reply(await grantPremiumId(user,body,env),200,origin);
    }
    const channel=body?.channelName;
    if(typeof channel!=="string"||!channel.length||new TextEncoder().encode(channel).length>64||
      !/^[A-Za-z0-9 _!#$%&()+,:;=?@^{}|~.-]+$/.test(channel))
      return reply({error:"اسم الغرفة غير صالح."},400,origin);
    const role = body?.role ?? "speaker";
    if (role !== "speaker" && role !== "listener")
      return reply({error:"نوع اتصال الصوت غير صالح."},400,origin);
    await authorizeRoom(channel,user.sub,m[1],fetch,role);
    if(!env.AGORA_APP_ID||!env.AGORA_APP_CERTIFICATE)
      return reply({error:"إعدادات Agora غير مكتملة في Cloudflare."},500,origin);
    const uid=await uidFor(user.sub);
    const rtcRole = role === "listener" ? RtcRole.SUBSCRIBER : RtcRole.PUBLISHER;
    const token=RtcTokenBuilder.buildTokenWithUid(env.AGORA_APP_ID,env.AGORA_APP_CERTIFICATE,channel,uid,rtcRole,TOKEN_TTL,TOKEN_TTL);
    return reply({appId:env.AGORA_APP_ID,channelName:channel,uid,token,role,expiresIn:TOKEN_TTL},200,origin);
  } catch(e) {
    console.error("Agora token error:",e?.message||e);
    const message=e?.message||"تعذر إنشاء رمز الغرفة الصوتية.";
    const status=e?.status || (/تسجيل الدخول|رمز|توقيع|هوية المستخدم|الحساب غير صالح|انتهت صلاحية/.test(message)?401:500);
    return reply({error:message},status,origin);
  }
}};

async function improvAction(user, body, env, db, truth=false) {
  const {action,roomId,scenario,session} = body || {};
  const owner = user.roqksaOwner === true && (!env.ROQKSA_OWNER_UID || user.sub===env.ROQKSA_OWNER_UID);
  const valid = v => typeof v==='string' && /^[a-zA-Z0-9_-]{1,128}$/.test(v);
  const configKey=truth?'appConfig/truthMic':'appConfig/improv';
  const config=await db.read(configKey);
  const state=config ? JSON.parse(config.fields.policy.stringValue) : {mode:'off',rooms:[]};
  if(['settings','policy','add','remove'].includes(action)){
    if(!owner) throw httpError('هذه الخيارات للمالك فقط');
    if(action==='settings') return state;
    if(action==='policy'){
      if(!['off','all','selected'].includes(body.mode)) throw httpError('خيار غير صالح',400);
      state.mode=body.mode;
    } else {
      if(!valid(roomId)) throw httpError('أدخل رقم الغرفة',400);
      if(action==='add'){
        const id=(await db.read('roomPublicIds/'+roomId))?.fields?.roomId?.stringValue ?? roomId;
        if(!valid(id)) throw httpError('معرّف غير صالح',400);
        const room=await db.read('rooms/'+id);
        if(!room) throw httpError('لم نجد الغرفة',404);
        state.rooms=state.rooms.filter(r=>r.id!==id);
        state.rooms.push({id,title:room.fields.title?.stringValue||id,number:room.fields.publicRoomId?.stringValue||id});
      } else state.rooms=state.rooms.filter(r=>r.id!==roomId);
    }
    await db.commit([db.write(configKey,config,{policy:{stringValue:JSON.stringify(state)}})]);
    return state;
  }
  if(!valid(roomId)||!(truth?['available','start','stop','volunteer']:['available','start','stop','part']).includes(action)) throw httpError('طلب غير صالح',400);
  const allowed=state.mode==='all'||(state.mode==='selected'&&state.rooms.some(r=>r.id===roomId));
  if(action==='available') return {allowed};
  const base='rooms/'+roomId, key='improvPrivate/'+roomId;
  const room=await db.read(base);
  const fields=room?.fields;
  if(!fields?.active?.booleanValue) throw httpError('الغرفة مغلقة',403);
  const host=fields.hostId?.stringValue===user.sub;
  const now=Date.now();

  if(truth){
    const active=fields.truthSession?.stringValue;
    const actor=fields.truthActor?.stringValue||'';
    const live=active && Number(fields.truthUntil?.integerValue)>now;
    if(action==='stop'){
      if(!active || active!==session || (!host && actor!==user.sub)) throw httpError('لا يمكنك إنهاء هذه الجولة',403);
      await db.commit([db.write(base,room,{truthSession:{stringValue:''},truthActor:{stringValue:''},
        truthEntry:{stringValue:''},truthUntil:{integerValue:'0'}})]);
      return {ok:true};
    }
    if(!allowed) throw httpError('اللعبة مخفية في هذه الغرفة',403);
    if(action==='start'){
      if(!host) throw httpError('صاحب الغرفة فقط');
      if(live) throw httpError('هناك جولة جارية',409);
      await db.commit([db.write(base,room,{truthSession:{stringValue:crypto.randomUUID()},
        truthActor:{stringValue:''},truthEntry:{stringValue:''},truthUntil:{integerValue:String(now+60000)}})]);
      return {ok:true};
    }
    if(action!=='volunteer'||!live||active!==session||actor) throw httpError('انتهت الدعوة أو انضم متحدث آخر',409);
    const uid=encodeURIComponent(user.sub);
    const guest=await db.read(base+'/participants/'+uid);
    const moderation=await db.read(base+'/moderation/'+uid);
    const seat=guest?.fields?.seatIndex?.integerValue;
    const position=guest?.fields?.displaySeatIndex?.integerValue??seat;
    const entry=guest?.fields?.entryId?.stringValue;
    if(!entry||seat==null||moderation?.fields?.muted?.booleanValue||moderation?.fields?.kicked?.booleanValue||
       fields.mutedSeats?.arrayValue?.values?.some(x=>x.integerValue===position)||
       !(Date.parse(guest.fields.lastSeenAt?.timestampValue)>now-100000))throw httpError('اجلس على مايك متاح أولاً',403);
    await db.commit([db.write(base,room,{truthActor:{stringValue:user.sub},truthEntry:{stringValue:entry},
      truthUntil:{integerValue:String(now+90000)}})]);
    return {ok:true};
  }
  const current=fields.improvSession?.stringValue;
  const live=current && Number(fields.improvEnd?.integerValue)>now;
  if(action==='part'){
    if(!allowed || !live || current!==session) return {ended:true};
    const [privateDoc,person,control]=await Promise.all([db.read(key),db.read(base+'/participants/'+encodeURIComponent(user.sub)),db.read(base+'/moderation/'+encodeURIComponent(user.sub))]);
    if(!privateDoc || privateDoc.fields.session.stringValue!==current) return {ended:true};
    const cast=JSON.parse(privateDoc.fields.cast.stringValue);
    const part=cast.find(x=>x.uid===user.sub);
    const seated=person?.fields?.seatIndex?.integerValue!=null &&
      Date.parse(person.fields.lastSeenAt?.timestampValue)>now-100000 &&
      !control?.fields?.kicked?.booleanValue;
    return {role:seated && part ? part.role:null,ended:false};
  }
  if(!host) throw httpError('صاحب الغرفة فقط');
  const previous=await db.read(key);
  if(action==='stop'){
    if(!current || session!==current) throw httpError('انتهت هذه الجولة',409);
    await db.commit([db.write(base,room,{improvSession:{stringValue:''},improvEnd:{integerValue:'0'}}),
      ...(previous?[db.remove(previous)]:[])]);
    return {ok:true};
  }
  if(!allowed) throw httpError('المسرحية غير متاحة لهذه الغرفة');
  if(!['jewel','desert'].includes(scenario)) throw httpError('اختر السيناريو',400);
  if(live) throw httpError('أنهِ الجولة الحالية أولاً',409);
  const people=await db.auditQuery(base,{from:[{collectionId:'participants'}],
    select:{fields:['seatIndex','lastSeenAt'].map(fieldPath=>({fieldPath}))},
    where:{fieldFilter:{field:{fieldPath:'lastSeenAt'},op:'GREATER_THAN',value:{timestampValue:new Date(now-100000).toISOString()}}}});
  const actors=people.filter(d=>d.fields?.seatIndex?.integerValue!=null).map(d=>d.name.split('/').pop());
  if(actors.length<2) throw httpError('يلزم متحدثان على المايكات على الأقل',400);
  for(let i=actors.length-1;i>0;i--){
    const j=Math.floor(Math.random()*(i+1));
    [actors[i],actors[j]]=[actors[j],actors[i]];
  }
  const id=crypto.randomUUID();
  const cast=actors.map((uid,role)=>({uid,role}));
  await db.commit([
    db.write(key,previous,{session:{stringValue:id},cast:{stringValue:JSON.stringify(cast)}}),
    db.write(base,room,{improvSession:{stringValue:id},improvScenario:{stringValue:scenario},
      improvEnd:{integerValue:String(now+300000)}})
  ]);
  return {ok:true};
}
