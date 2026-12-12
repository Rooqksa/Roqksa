import { roomGiftSymbols } from './room-gift-symbols.js';
import { spendWalletCoins } from './tribe-markets.js';

const validKey = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const validPrice = value => Number.isSafeInteger(value) && value >= 0 && value <= 1_000_000_000;
const integer = value => ({integerValue: String(value)});
const string = value => ({stringValue: value});
const field = (doc, key) => doc?.fields?.[key];
const txt = (doc, key) => field(doc, key)?.stringValue;
const num = (doc, key) => Number(field(doc, key)?.integerValue);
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
    const current = await db.read(listingPath);
    await db.commit([db.write(listingPath, current, {price: integer(input.price)})]);
    return {ok: true};
  }

  requireCondition(action === 'send', 'الإجراء غير متاح.', 404);
  const {roomId, recipient, requestId, price} = input;
  requireCondition(validKey(roomId) && validKey(recipient) && recipient !== uid &&
    typeof requestId === 'string' && /^[A-Za-z0-9]{20}$/.test(requestId) && validPrice(price),
    'اختر مستلمًا متاحًا وهدية ذات سعر صالح.', 400);
  const root = 'rooms/' + roomId;
  const eventId = uid + '_' + requestId;
  const eventPath = root + '/symbolicGifts/' + eventId;
  const previous = await db.read(eventPath);
  if (previous) {
    requireCondition(txt(previous, 'senderUid') === uid &&
      txt(previous, 'recipientUid') === recipient && num(previous, 'design') === id &&
      num(previous, 'price') === price, 'رقم عملية الهدية سبق استخدامه.', 409);
    return {ok: true};
  }

  const [room, sender, receiver, senderControl, recipientControl, listing] = await Promise.all([
    db.read(root),
    db.read(root + '/participants/' + uid),
    db.read(root + '/participants/' + recipient),
    db.read(root + '/moderation/' + uid),
    db.read(root + '/moderation/' + recipient),
    db.read(listingPath),
  ]);
  const listedPrice = num(listing, 'price');
  requireCondition(validPrice(listedPrice) && listedPrice === price,
    'تغيّر سعر الهدية أو لم يُحدّد بعد. افتح القائمة مرة ثانية.', 409);
  const members = field(room, 'memberIds')?.arrayValue?.values ?? [];
  const visibility = txt(room, 'visibility');
  const inside = user => visibility == null || visibility === 'public' ||
    txt(room, 'hostId') === user || members.some(entry => entry.stringValue === user);
  requireCondition(flag(room, 'active') === true && inside(uid) && inside(recipient) &&
    flag(senderControl, 'kicked') !== true && flag(recipientControl, 'kicked') !== true &&
    present(sender, now) && present(receiver, now),
    'تأكد أن المرسل والمستلم حاضران في الروم.', 403);

  const gift = roomGiftSymbols[id - 1];
  const receipt = {gift: string(gift), design: integer(id)};
  const writes = [
    db.write(eventPath, null, {
      ...receipt, senderUid: string(uid), recipientUid: string(recipient),
      senderName: string(nameFor(sender)), recipientName: string(nameFor(receiver)),
      price: integer(price),
    }, 'createdAt'),
    db.write('receivedProfileGifts/' + recipient + '/gifts/' + eventId, null, receipt, 'createdAt'),
    db.write(root + '/messages/' + eventId, null, {
      senderId: string(uid), senderName: string(nameFor(sender)), text: string(gift),
    }, 'createdAt'),
  ];
  if (price > 0) {
    writes.push(await spendWalletCoins(db, uid, price));
    writes.push(db.write('walletLedger/room-gift-' + eventId, null, {
      uid: string(uid), action: string('roomGiftPurchase'), coins: integer(price),
      design: integer(id), roomId: string(roomId),
    }, 'createdAt'));
  }
  await db.commit(writes);
  return {ok: true};
}
