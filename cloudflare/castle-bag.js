import defaults from '../assets/tribes/castle-bag-catalog.json' with { type: 'json' };
import { spendWalletCoins } from './tribe-markets.js';

const configPath = 'appConfig/castleBag';
const validId = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const field = (doc, key) => doc?.fields?.[key];
const string = value => ({stringValue: value});
const integer = value => ({integerValue: String(value)});
const json = (doc, key) => JSON.parse(field(doc, key)?.stringValue ?? '{}');
const intField = (doc, key) => Number(field(doc, key)?.integerValue ?? 0);

function check(condition, message, status) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

export async function handleCastleBag(action, uid, input, db, isOwner) {
  check(validId(uid), 'معرّف الحساب غير صالح.', 400);
  check(['state', 'configure', 'buy', 'use'].includes(action), 'الإجراء غير متاح.', 404);
  const config = await db.read(configPath);
  const revision = intField(config, 'revision');
  const settings = json(config, 'payload');
  if (action === 'configure') {
    check(isOwner, 'تعديل المتجر متاح للمالك فقط.', 403);
    check(input?.revision === revision, 'تغيّرت إعدادات المتجر. حدّث الصفحة.', 409);
    const next = input?.settings;
    check(next && typeof next === 'object' && !Array.isArray(next) &&
      Object.entries(next).every(([id, option]) =>
        defaults.some(item => item.id === id) && option &&
        Number.isSafeInteger(option.price) && option.price >= 0 &&
        option.price <= 1_000_000_000 && typeof option.hidden === 'boolean'),
    'تحقّق من الأسعار وخيارات الإظهار.', 400);
    await db.commit([db.write(configPath, config, {
      payload: string(JSON.stringify(next)), revision: integer(revision + 1),
    }, 'updatedAt')]);
    return {ok: true};
  }

  const {tribeId, secondary, id, requestId} = input ?? {};
  check(validId(tribeId) && typeof secondary === 'boolean', 'بيانات القلعة غير صالحة.', 400);
  const city = secondary ? 'secondCity' : 'city';
  const cityPath = 'tribes/' + tribeId + '/game/' + city;
  const bagPath = 'tribes/' + tribeId + '/castleBags/' + city;
  const [member, tribe, castle, bag] = await Promise.all([
    db.read('tribeMemberships/' + uid),
    db.read('tribes/' + tribeId),
    db.read(cityPath),
    db.read(bagPath),
  ]);
  check(castle && field(member, 'tribeId')?.stringValue === tribeId,
    'الحقيبة متاحة لأعضاء القلعة.', 403);
  const leader = field(tribe, 'leaderUid')?.stringValue === uid;
  const owned = json(bag, 'owned');
  const catalog = defaults.map(item => ({...item, hidden: false, ...settings[item.id]}));
  const stock = field(castle, 'stock')?.mapValue?.fields ?? {};
  const capacity = Number(field(castle, 'levels')?.mapValue?.fields?.warehouse?.integerValue ?? 0) * 750;
  if (action === 'state') {
    const [wallet, credits] = await Promise.all([
      db.read('wallets/' + uid), db.freeCoinCredits(uid),
    ]);
    return {revision, owned, capacity, leader, isOwner,
      balance: Math.max(0, Math.min(Number.MAX_SAFE_INTEGER, credits + intField(wallet, 'spaceCoinDelta'))),
      catalog: isOwner ? catalog : catalog.filter(item => !item.hidden || owned[item.id] > 0),
      stock: Object.fromEntries(['food', 'wood', 'stone'].map(key => [key, Number(stock[key]?.integerValue ?? 0)])),
    };
  }

  check(leader, 'استخدام الحقيبة والشراء متاحان لقائد القلعة.', 403);
  check(validId(requestId) && validId(id), 'بيانات الطلب غير صالحة.', 400);
  const path = 'tribes/' + tribeId + '/castleBagOrders/' + requestId;
  const previous = await db.read(path);
  if (previous) {
    check(field(previous, 'uid')?.stringValue === uid &&
      field(previous, 'action')?.stringValue === action &&
      field(previous, 'item')?.stringValue === id &&
      field(previous, 'city')?.stringValue === city,
    'رقم الطلب مستخدم.', 409);
    return {ok: true, used: intField(previous, 'used')};
  }

  const item = catalog.find(entry => entry.id === id);
  check(item?.resource, 'هذا الغرض غير متاح للاستخدام حاليًا.', 409);
  const current = owned[id] ?? 0;
  const writes = [];
  let used = 0;
  if (action === 'buy') {
    check(!item.hidden && input.revision === revision && input.price === item.price,
      'تغيّر سعر الغرض أو توفره. حدّث المتجر.', 409);
    check(Number.isSafeInteger(current + item.units), 'الحقيبة ممتلئة لهذا الغرض.', 409);
    owned[id] = current + item.units;
    if (item.price > 0) {
      writes.push(await spendWalletCoins(db, uid, item.price));
      writes.push(db.write('walletLedger/castle-bag-' + crypto.randomUUID(), null, {
        uid: string(uid), coins: integer(item.price), action: string('castleBagPurchase'),
        tribeId: string(tribeId), item: string(id),
      }, 'createdAt'));
    }
  } else {
    check(current > 0, 'الغرض غير موجود في الحقيبة.', 409);
    const stockAmount = Number(stock[item.resource]?.integerValue ?? 0);
    used = Math.min(current, item.units, capacity - stockAmount);
    check(used > 0, 'مخزن القلعة ممتلئ. المتبقي محفوظ في الحقيبة.', 409);
    if (used === current) delete owned[id];
    else owned[id] = current - used;
    writes.push(db.write(cityPath, castle, {
      stock: {mapValue: {fields: {...stock, [item.resource]: integer(stockAmount + used)}}},
    }));
  }

  writes.push(db.write(bagPath, bag, {owned: string(JSON.stringify(owned))}));
  writes.push(db.write(path, null, {
    uid: string(uid), action: string(action), item: string(id), city: string(city), used: integer(used),
  }, 'createdAt'));
  await db.commit(writes);
  return {ok: true, used};
}
