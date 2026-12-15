import defaults from '../assets/tribes/castle-market-defaults.json' with { type: 'json' };
import { relocateCastle } from './castle-relocation.js';
import { spendWalletCoins } from './tribe-markets.js';

const catalogPath = 'appConfig/castleMarketPacks';
const quantityFields = ['food', 'wood', 'stone', 'speedup', 'shield8', 'shield24', 'randomTp', 'exactTp'];
const packFields = new Set(['id', 'title', 'price', 'currency', 'castleSkin', 'extras', 'offer', ...quantityFields]);
const validKey = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const string = value => ({stringValue: value});
const integer = value => ({integerValue: String(value)});
const text = (value, length, allowEmpty = false) =>
  typeof value === 'string' && value === value.trim() && value.length <= length &&
  (allowEmpty || value.length > 0);
const amount = (value, max) => Number.isSafeInteger(value) && value >= 0 && value <= max;

function requireCondition(condition, message, status) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

function validatePack(pack) {
  return pack && Object.keys(pack).every(key => packFields.has(key)) && validKey(pack.id) && text(pack.title, 80) &&
    (pack.currency === 'sar' || pack.currency === 'coins') &&
    amount(pack.price, pack.currency === 'sar' ? 9999999 : 1_000_000_000) &&
    pack.price > 0 &&
    quantityFields.every(key => amount(pack[key], 1_000_000_000)) &&
    text(pack.castleSkin, 100, true) && Array.isArray(pack.extras) &&
    pack.extras.length <= 12 && pack.extras.every(item =>
      item && Object.keys(item).length === 2 && text(item.name, 60) && text(item.qty, 60)) &&
    (quantityFields.some(key => pack[key] > 0) || pack.castleSkin || pack.extras.length);
}

const maxOfferMinutes = 30 * 24 * 60;

function configureOffer(pack, current, now) {
  const {offer, ...base} = pack;
  if (offer === undefined) return base;
  requireCondition(offer && Object.keys(offer).length === 2 &&
    amount(offer.percent, 99) && offer.percent > 0,
  'أدخل نسبة خصم صحيحة من ١ إلى ٩٩.', 400);
  const {percent, durationMinutes, endsAt} = offer;
  if (durationMinutes !== undefined) {
    requireCondition(amount(durationMinutes, maxOfferMinutes) && durationMinutes > 0,
      'مدة العرض من دقيقة إلى ٣٠ يومًا.', 400);
    return {...base, offer: {percent, endsAt: now + durationMinutes * 60_000}};
  }
  requireCondition(Number.isSafeInteger(endsAt) && current?.offer?.endsAt === endsAt &&
    (endsAt > now || current.offer.percent === percent),
  'أدخل مدة جديدة لتشغيل العرض.', 400);
  return {...base, offer: {percent, endsAt}};
}

function priceAt(pack, now) {
  if (!pack.offer || pack.offer.endsAt <= now) return pack.price;
  return Math.max(1, Math.floor((pack.price * (100 - pack.offer.percent) + 50) / 100));
}

export async function handleCastleMarketPack(action, uid, input, db, isOwner, now = Date.now()) {
  if (action === 'relocate') return relocateCastle(uid, input, db);
  requireCondition(validKey(uid), 'معرّف الحساب غير صالح.', 400);
  const catalog = await db.read(catalogPath);
  const revision = Number(catalog?.fields?.revision?.integerValue ?? 0);
  const packs = catalog ? JSON.parse(catalog.fields.payload.stringValue) : defaults;
  if (action === 'configure') {
    requireCondition(isOwner, 'تعديل الباقات متاح للمالك فقط.', 403);
    const {packs: next, revision: expected} = input ?? {};
    requireCondition(expected === revision, 'تم تحديث المتجر. أعد فتح التعديل.', 409);
    requireCondition(Array.isArray(next) && next.length <= 40 && next.every(validatePack) &&
      new Set(next.map(pack => pack.id)).size === next.length,
    'تحقّق من الأسعار والكميات وتفاصيل الباقات.', 400);
    const existing = new Map(packs.map(pack => [pack.id, pack]));
    const published = next.map(pack => configureOffer(pack, existing.get(pack.id), now));
    await db.commit([db.write(catalogPath, catalog, {
      revision: integer(revision + 1), payload: string(JSON.stringify(published)),
    }, 'updatedAt')]);
    return {ok: true};
  }
  requireCondition(action === 'buy', 'الإجراء غير متاح.', 404);
  const {id, tribeId, requestId} = input ?? {};
  requireCondition([id, tribeId, requestId].every(validKey) && typeof input.secondary === 'boolean',
    'بيانات طلب الشراء غير صالحة.', 400);
  const city = input.secondary ? 'secondCity' : 'city';
  const receiptPath = 'tribes/' + tribeId + '/castlePackReceipts/' + requestId;
  const [tribe, membership, castle, previous] = await Promise.all([
    db.read('tribes/' + tribeId),
    db.read('tribeMemberships/' + uid),
    db.read('tribes/' + tribeId + '/game/' + city),
    db.read(receiptPath),
  ]);
  requireCondition(tribe?.fields?.leaderUid?.stringValue === uid &&
    membership?.fields?.tribeId?.stringValue === tribeId && castle,
    'شراء الباقات متاح لقائد القلعة.', 403);
  if (previous) {
    requireCondition(previous.fields.uid.stringValue === uid &&
      previous.fields.packId.stringValue === id && previous.fields.city.stringValue === city,
    'رقم الطلب مستخدم.', 409);
    return {ok: true};
  }
  const pack = packs.find(entry => entry.id === id);
  requireCondition(pack?.currency === 'coins', 'هذه الباقة غير متاحة للشراء بالكونز.', 409);
  const price = priceAt(pack, now);
  requireCondition(input.revision === revision && input.price === price,
    'تغيّرت تفاصيل الباقة. راجعها قبل الشراء.', 409);
  const writes = [db.write(receiptPath, null, {
    uid: string(uid), city: string(city), packId: string(id), payload: string(JSON.stringify(pack)),
  }, 'createdAt')];
  writes.push(await spendWalletCoins(db, uid, price));
  writes.push(db.write('walletLedger/castle-pack-' + crypto.randomUUID(), null, {
    uid: string(uid), coins: integer(price), action: string('castlePackPurchase'),
    tribeId: string(tribeId), packId: string(id),
  }, 'createdAt'));
  await db.commit(writes);
  return {ok: true};
}
