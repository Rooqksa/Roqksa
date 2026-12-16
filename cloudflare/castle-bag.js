import defaults from '../assets/tribes/castle-bag-catalog.json' with { type: 'json' };
import { spendWalletCoins } from './tribe-markets.js';
import { attackTravelSeconds } from './tribe-battles.js';
import {
  activeCastleEffect, applyCastleEffect, castleBagPath, castleMarchDuration,
  relocationReceipt, timedCastleItems, useRandomCastleMove,
} from './castle-bag-effects.js';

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

const fixedItems = new Map(defaults.map(item => [item.id, item]));

const mainOnly = ['adv_tp', 'adv_tp_shard', 'rand_tp', 'march_speed', 'adv_march_speed',
    'adv_recall', 'shield_8h', 'shield_24h', 'atk_20_12h', 'def_20_12h',
    'anti_scout_24h', 'camouflage', 'march_cap_25', 'gold_arrows', 'war_horn', 'iron_shackle'];

function settingsOk(id, option, current) {
  if (!option || !Number.isSafeInteger(option.price) ||
      option.price < 0 || option.price > 1_000_000_000 ||
      typeof option.hidden !== 'boolean') return false;
  if (fixedItems.has(id)) return Object.keys(option).length === 2;
  return /^custom-[A-Za-z0-9_-]{1,80}$/.test(id) &&
    Object.keys(option).length === 4 && fixedItems.has(option.template) &&
    (!current[id] || current[id].template === option.template) &&
    typeof option.name === 'string' && option.name === option.name.trim() &&
    option.name.length > 0 && option.name.length <= 80;
}

function catalogItems(settings) {
  return [
    ...defaults.map(item => ({
      ...item, price: settings[item.id]?.price ?? item.price,
      hidden: settings[item.id]?.hidden ?? false,
    })),
    ...Object.entries(settings).filter(([id]) => !fixedItems.has(id))
      .map(([id, option]) => ({...fixedItems.get(option.template), ...option, id})),
  ];
}

export async function handleCastleBag(action, uid, input, db, isOwner, now = Date.now()) {
  check(validId(uid), 'معرّف الحساب غير صالح.', 400);
  check(['state', 'configure', 'buy', 'use', 'harvest'].includes(action), 'الإجراء غير متاح.', 404);
  const config = await db.read(configPath);
  const revision = intField(config, 'revision');
  const settings = json(config, 'payload');
  if (action === 'configure') {
    check(isOwner, 'تعديل المتجر متاح للمالك فقط.', 403);
    check(input?.revision === revision, 'تغيّرت إعدادات المتجر. حدّث الصفحة.', 409);
    const next = input?.settings;
    check(next && typeof next === 'object' && !Array.isArray(next) &&
      Object.keys(next).length <= 100 &&
      Object.entries(next).every(([id, value]) => settingsOk(id, value, settings)),
    'تحقّق من الأسعار وخيارات الإظهار.', 400);
    const retained = Object.fromEntries(Object.entries(settings)
      .filter(([id]) => !fixedItems.has(id) && !Object.hasOwn(next, id))
      .map(([id, option]) => [id, {...option, hidden: true}]));
    check(Object.keys(retained).length + Object.keys(next).length <= 100,
      'وصل المتجر إلى الحد الأقصى من العناصر المخصصة.', 409);
    await db.commit([db.write(configPath, config, {
      payload: string(JSON.stringify({...retained, ...next})), revision: integer(revision + 1),
    }, 'updatedAt')]);
    return {ok: true};
  }

  const {tribeId, secondary, id, requestId} = input ?? {};
  check(validId(tribeId) && typeof secondary === 'boolean', 'بيانات القلعة غير صالحة.', 400);
  const city = secondary ? 'secondCity' : 'city';
  const cityPath = 'tribes/' + tribeId + '/game/' + city;
  const bagPath = castleBagPath(tribeId, city);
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
  const catalog = catalogItems(settings)
    .map(item => ({...item, available: !secondary || !mainOnly.includes(item.template ?? item.id)}));
  const stock = field(castle, 'stock')?.mapValue?.fields ?? {};
  const capacity = Number(field(castle, 'levels')?.mapValue?.fields?.warehouse?.integerValue ?? 0) * 750;
  if (action === 'state') {
    const [wallet, credits] = await Promise.all([
      db.read('wallets/' + uid), db.freeCoinCredits(uid),
    ]);
    const effects = Object.fromEntries(Object.entries(field(bag, 'effects')?.mapValue?.fields ?? {})
      .map(([key, value]) => [key, Number(value.mapValue.fields.end.integerValue)])
      .filter(([, end]) => end > now));
    return {revision, owned, capacity, leader, isOwner, effects, copper: intField(bag, 'copper'),
      balance: Math.max(0, Math.min(Number.MAX_SAFE_INTEGER, credits + intField(wallet, 'spaceCoinDelta'))),
      catalog: isOwner ? catalog : catalog.filter(item => !item.hidden || owned[item.id] > 0),
      stock: Object.fromEntries(['food', 'wood', 'stone'].map(key => [key, Number(stock[key]?.integerValue ?? 0)])),
    };
  }

  check(leader, 'استخدام الحقيبة والشراء متاحان لقائد القلعة.', 403);
  if (action === 'harvest') {
    const previous = Date.parse(field(castle, 'lastHarvestAt')?.timestampValue ?? '');
    check(now >= previous + 60_000, 'انتظر حتى يجهز الحصاد التالي.', 409);
    const boosted = activeCastleEffect(bag, 'gather', now);
    const levels = field(castle, 'levels')?.mapValue?.fields ?? {};
    const next = {};
    for (const [key, building, rate] of [['food', 'farm', 65],
      ['wood', 'lumberyard', 55], ['stone', 'quarry', 45]]) {
      const gain = rate * Number(levels[building]?.integerValue ?? 0);
      next[key] = integer(Math.min(capacity, Number(stock[key]?.integerValue ?? 0) +
        (boosted ? Math.floor(gain * 1.5) : gain)));
    }
    await db.commit([db.write(cityPath, castle, {
      stock: {mapValue: {fields: next}}, action: string('harvest'), target: string(''),
    }, 'lastHarvestAt')]);
    return {ok: true};
  }
  check(validId(requestId) && validId(id), 'بيانات الطلب غير صالحة.', 400);
  const path = 'tribes/' + tribeId + '/castleBagOrders/' + requestId;
  const previous = await db.read(path);
  if (previous) {
    check(field(previous, 'uid')?.stringValue === uid &&
      field(previous, 'action')?.stringValue === action &&
      field(previous, 'item')?.stringValue === id &&
      field(previous, 'city')?.stringValue === city,
    'رقم الطلب مستخدم.', 409);
    return {ok: true, used: intField(previous, 'used'), ...(field(previous, 'notice')?.stringValue && {notice: field(previous, 'notice').stringValue})};
  }

  const item = catalog.find(entry => entry.id === id);
  check(item, 'الغرض غير موجود.', 404);
  const kind = item.template ?? item.id;
  check(item.available, 'هذا الغرض مخصص للقلعة الأولى.', 409);
  const current = owned[id] ?? 0;
  const writes = [];
  let used = 0;
  let consumed = 0;
  let notice = '';
  const bagChanges = {};
  if (action === 'buy') {
    check(!item.hidden && input.revision === revision && input.price === item.price,
      'تغيّر سعر الغرض أو توفره. حدّث المتجر.', 409);
    check(Number.isSafeInteger(current + (item.units ?? 1)), 'الحقيبة ممتلئة لهذا الغرض.', 409);
    owned[id] = current + (item.units ?? 1);
    if (item.price > 0) {
      writes.push(await spendWalletCoins(db, uid, item.price));
      writes.push(db.write('walletLedger/castle-bag-' + crypto.randomUUID(), null, {
        uid: string(uid), coins: integer(item.price), action: string('castleBagPurchase'),
        tribeId: string(tribeId), item: string(id),
      }, 'createdAt'));
    }
  } else {
    check(current > 0, 'الغرض غير موجود في الحقيبة.', 409);
    consumed = 1;
    if (item.resource) {
      const stockAmount = Number(stock[item.resource]?.integerValue ?? 0);
      used = Math.min(current, item.units, capacity - stockAmount);
      check(used > 0, 'مخزن القلعة ممتلئ. المتبقي محفوظ في الحقيبة.', 409);
      consumed = used;
      writes.push(db.write(cityPath, castle, {
        stock: {mapValue: {fields: {...stock, [item.resource]: integer(stockAmount + used)}}},
      }));
    } else if (kind.startsWith('copper_')) {
      used = Math.min(current, item.units);
      const updated = intField(bag, 'copper') + used;
      check(Number.isSafeInteger(updated), 'وصلت الخزينة إلى الحد الأقصى.', 409);
      consumed = used;
      bagChanges.copper = integer(updated);
      notice = 'أُضيفت ' + used + ' عملة نحاسية إلى الخزينة.';
    } else if (Object.hasOwn(timedCastleItems, kind)) {
      bagChanges.effects = applyCastleEffect(bag, kind, now);
      notice = 'تفعّل ' + item.name + '.';
    } else if (['adv_tp', 'adv_tp_shard', 'rand_tp'].includes(kind)) {
      if (kind === 'adv_tp_shard') {
        check(current >= 4, 'تحتاج إلى ٤ قطع لتجميع بطاقة النقل.', 409);
        consumed = 4;
      }
      writes.push(relocationReceipt(db, tribeId, requestId, uid, id, item.price));
      notice = kind === 'rand_tp' ? 'نُقلت القلعة إلى أرض فارغة.'
        : 'أُضيفت بطاقة نقل محدد. اختر أرضًا من خريطة القلاع.';
    } else {
      const missionPath = 'tribes/' + tribeId + '/game/mission';
      const worldPath = 'worldMarches/' + tribeId;
      const [mission, world] = await Promise.all([db.read(missionPath), db.read(worldPath)]);
      const sent = Date.parse(field(mission, 'sentAt')?.timestampValue ?? '');
      const units = Object.fromEntries(Object.entries(field(mission, 'units')?.mapValue?.fields ?? {})
        .map(([key, value]) => [key, Number(value.integerValue)]));
      const base = attackTravelSeconds(units);
      check(field(mission, 'mode')?.stringValue === 'attack' &&
        field(mission, 'state')?.stringValue === 'marching' && world &&
        now < sent + castleMarchDuration(mission, base) * 1000,
      'تحتاج إلى مسيرة هجوم ما زالت في الطريق.', 409);
      if (kind === 'adv_recall') {
        writes.push(db.write(missionPath, mission, {state: string('resolved'),
          recalled: {booleanValue: true}}), db.remove(world));
        notice = 'استُدعي الجيش إلى القلعة.';
      } else {
        const seconds = kind === 'adv_march_speed' ? 20 : 10;
        const saved = intField(mission, 'speedupSeconds');
        const elapsed = Math.ceil((now - sent) / 1000);
        const speedup = Math.min(base - Math.max(1, elapsed), saved + seconds);
        check(speedup > saved, 'المسيرة على وشك الوصول.', 409);
        const fields = {speedupSeconds: integer(speedup)};
        writes.push(db.write(missionPath, mission, fields), db.write(worldPath, world, fields));
        notice = 'تم تقديم وصول المسيرة.';
      }
    }
    if (consumed === current) delete owned[id];
    else owned[id] = current - consumed;
  }

  writes.push(db.write(bagPath, bag, {owned: string(JSON.stringify(owned)), ...bagChanges}));
  writes.push(db.write(path, null, {
    uid: string(uid), action: string(action), item: string(id), city: string(city), used: integer(used),
    ...(notice && {notice: string(notice)}),
  }, 'createdAt'));
  if (action === 'use' && kind === 'rand_tp') {
    await useRandomCastleMove(uid, tribeId, db, now, writes);
  } else {
    await db.commit(writes);
  }
  return {ok: true, used, ...(notice && {notice})};
}
