import { roomGiftSymbols } from './room-gift-symbols.js';
import { spendWalletCoins } from './tribe-markets.js';

const validKey = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const validPrice = value => Number.isSafeInteger(value) && value >= 0 && value <= 1_000_000_000;
const integer = value => ({integerValue: String(value)});
const string = value => ({stringValue: value});
const field = (doc, key) => doc?.fields?.[key];
const txt = (doc, key) => field(doc, key)?.stringValue;
const num = (doc, key) => Number(field(doc, key)?.integerValue);
const strings = (doc, key) => field(doc, key)?.arrayValue?.values?.map(value => value.stringValue);
const flag = (doc, key) => field(doc, key)?.booleanValue;
const present = (doc, now) => Date.parse(field(doc, 'lastSeenAt')?.timestampValue) > now - 100000;
const nameFor = doc => (txt(doc, 'displayName') || 'عضو روكسا').slice(0, 80);

function requireCondition(condition, message, status) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

export async function handleRoomGift(action, uid, input, db, isOwner, now = Date.now()) {
  const id = input?.id;
  requireCondition(Number.isInteger(id) && id >= 1 && id <= roomGiftSymbols.length,
    'رقم الهدية غير صالح.', 400);
  const listingPath = 'roomGiftListings/' + id;
  if (action === 'configure') {
    requireCondition(isOwner, 'تحديد السعر لصاحب التطبيق فقط.', 403);
    requireCondition(validPrice(input.price), 'أدخل سعرًا صالحًا بالكونز.', 400);
    if (id >= 50) {
      const manifest = await db.read('vipEntranceClips/gift' + id);
      requireCondition(txt(manifest, 'format') === 'svga', 'استورد ملف الهدية أولًا.', 409);
    }
    const current = await db.read(listingPath);
    await db.commit([db.write(listingPath, current, {price: integer(input.price)})]);
    return {ok: true};
  }

  requireCondition(action === 'send', 'الإجراء غير متاح.', 404);
  const {roomId, recipient, recipients, requestId, price} = input;
  const targets = recipients === undefined ? [recipient] : recipients;
  requireCondition(validKey(roomId) && Array.isArray(targets) &&
    targets.length > 0 && targets.length <= 450 &&
    new Set(targets).size === targets.length &&
    targets.every(target => validKey(target) && target !== uid) &&
    typeof requestId === 'string' && /^[A-Za-z0-9]{20}$/.test(requestId) && validPrice(price),
    'اختر مستلمًا متاحًا وهدية ذات سعر صالح.', 400);
  const targetIds = [...targets].sort();
  const total = price * targetIds.length;
  const root = 'rooms/' + roomId;
  const eventId = uid + '_' + requestId;
  const eventPath = root + '/symbolicGifts/' + eventId;
  const previous = await db.read(eventPath);
  if (previous) {
    const savedTargets = strings(previous, 'recipientUids') ?? [txt(previous, 'recipientUid')];
    requireCondition(txt(previous, 'senderUid') === uid &&
      savedTargets.length === targetIds.length &&
      savedTargets.every((target, index) => target === targetIds[index]) &&
      num(previous, 'design') === id &&
      num(previous, 'price') === price, 'رقم عملية الهدية سبق استخدامه.', 409);
    return {ok: true};
  }

  const users = [uid, ...targetIds];
  const participants = users.map(user => root + '/participants/' + user);
  const moderation = users.map(user => root + '/moderation/' + user);
  const documents = await db.readMany([root, listingPath, ...participants, ...moderation]);
  const room = documents.get(root);
  const listing = documents.get(listingPath);
  const sender = documents.get(participants[0]);
  const listedPrice = num(listing, 'price');
  requireCondition(validPrice(listedPrice) && listedPrice === price,
    'تغيّر سعر الهدية أو لم يُحدّد بعد. افتح القائمة مرة ثانية.', 409);
  const members = field(room, 'memberIds')?.arrayValue?.values ?? [];
  const visibility = txt(room, 'visibility');
  const inside = user => visibility == null || visibility === 'public' ||
    txt(room, 'hostId') === user || members.some(entry => entry.stringValue === user);
  requireCondition(flag(room, 'active') === true &&
    users.every((user, index) => inside(user) && present(documents.get(participants[index]), now) &&
      flag(documents.get(moderation[index]), 'kicked') !== true),
    'تغيّرت قائمة الحاضرين أو غادر أحد المستلمين. افتح الهدايا وحاول مرة ثانية.', 403);

  const gift = roomGiftSymbols[id - 1];
  const receipt = {gift: string(gift), design: integer(id)};
  const supportReceipt = price > 0 ? {
    ...receipt,
    supporterUid: string(uid),
    supporterName: string(nameFor(sender)),
    supportCoins: integer(price),
  } : receipt;
  const group = targetIds.length > 1;
  const writes = [
    db.write(eventPath, null, {
      ...receipt, senderUid: string(uid), recipientUid: string(targetIds[0]),
      senderName: string(nameFor(sender)),
      recipientName: string(group ? 'الجميع (' + targetIds.length + ')' : nameFor(documents.get(participants[1]))),
      ...(group && {recipientUids: {arrayValue: {values: targetIds.map(string)}}}),
      price: integer(price),
    }, 'createdAt'),
    ...targetIds.map(user =>
      db.write('receivedProfileGifts/' + user + '/gifts/' + eventId, null, supportReceipt, 'createdAt')),
    db.write(root + '/messages/' + eventId, null, {
      senderId: string(uid), senderName: string(nameFor(sender)), text: string(gift),
    }, 'createdAt'),
  ];
  if (total > 0) {
    writes.push(await spendWalletCoins(db, uid, total));
    writes.push(db.write('walletLedger/room-gift-' + eventId, null, {
      uid: string(uid), action: string('roomGiftPurchase'), coins: integer(total),
      design: integer(id), roomId: string(roomId),
    }, 'createdAt'));
  }
  await db.commit(writes);
  return {ok: true};
}
