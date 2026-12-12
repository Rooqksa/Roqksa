import { troopGroups } from './tribe-battles.js';

export const palaceSites = ['palace', 'north', 'east', 'south', 'west'];
const day = 86400000;
const battleTime = 120000;
const configPath = 'appConfig/palace';
const materials = ['food', 'wood', 'stone'];
const unitWeights = {infantry: 1, archers: 1, cavalry: 2, catapults: 3};
const giftKeys = ['coins', ...materials];
const validId = id => typeof id === 'string' && /^[a-zA-Z0-9_-]{1,128}$/.test(id);
const integer = number => ({integerValue: String(number)});
const string = text => ({stringValue: text});
const field = (doc, key) => doc?.fields?.[key];
const readJson = (doc, key) => JSON.parse(field(doc, key)?.stringValue ?? '{}');
const memberIds = doc => (field(doc, 'memberUids')?.arrayValue?.values ?? [])
  .map(item => item.stringValue).filter(validId);
const objectivePath = id => 'palaceObjectives/' + id;
const prizePath = id => 'palacePrizeStock/' + id;
const numbers = (fields, keys) => Object.fromEntries(keys.map(key =>
  [key, Number(fields?.[key]?.integerValue ?? 0)]));

function ensure(ok, message, status = 409) {
  if (!ok) throw Object.assign(new Error(message), {status});
}

function hold(state, now) {
  return state.heldUntil > now ? state : null;
}

function readConfig(doc) {
  const gifts = readJson(doc, 'gifts');
  return {
    enabled: field(doc, 'enabled')?.booleanValue === true,
    epoch: field(doc, 'epoch')?.stringValue ?? '',
    gifts: {
      ...Object.fromEntries(giftKeys.map(key => [key, gifts[key] ?? 0])),
      medal: gifts.medal === true,
    },
  };
}

function publicState(state, config, now) {
  const current = hold(state, now);
  if (current) return {
    owner: current.owner, ownerName: current.ownerName, heldUntil: current.heldUntil,
  };
  if (config.enabled && state.epoch === config.epoch && state.closesAt) {
    return {closesAt: state.closesAt, leading: state.leading?.name, score: state.leading?.score};
  }
  return {};
}

export function palaceSiteDue(doc, epoch, now) {
  const state = readJson(doc, 'state');
  return state.epoch === epoch && !!state.closesAt && state.closesAt <= now && !!state.leading;
}

export async function settlePalaceSite(site, db, now = Date.now()) {
  const [configDoc, doc] = await Promise.all([db.read(configPath), db.read(objectivePath(site))]);
  const config = readConfig(configDoc);
  if (!config.enabled || !palaceSiteDue(doc, config.epoch, now)) return false;
  const battle = readJson(doc, 'state');

  const {id, name} = battle.leading;
  const owner = {owner: id, ownerName: name,
    heldUntil: battle.closesAt + (site === 'palace' ? 3 : 1) * day};
  const writes = [db.write(objectivePath(site), doc, {state: string(JSON.stringify(owner))})];
  if (site === 'palace') {
    const tribe = await db.read('tribes/' + id);
    const members = [...new Set(memberIds(tribe))].slice(0, 50);
    const gifts = battle.gifts;
    const resources = Object.fromEntries(materials.filter(key => gifts[key] > 0)
      .map(key => [key, gifts[key]]));
    if (Object.keys(resources).length) writes.push(db.increment(prizePath(id), resources));
    for (const uid of members) {
      if (gifts.coins) {
        writes.push(
          db.increment('wallets/' + uid, {spaceCoinDelta: gifts.coins}),
          db.write('walletLedger/palace-' + battle.battleId + '-' + uid, null, {
            uid: string(uid), action: string('palaceCapture'), coins: integer(gifts.coins),
          }, 'createdAt'),
        );
      }
      if (gifts.medal) writes.push(db.increment('palaceHonors/' + uid, {medals: 1}));
    }
  }
  await db.commit(writes);
  return true;
}

export async function handlePalace(action, uid, input, db, isOwner, now = Date.now()) {
  ensure(validId(uid), 'معرف الحساب غير صالح.', 400);
  const configDoc = await db.read(configPath);
  const config = readConfig(configDoc);

  if (action === 'control' || action === 'gifts') {
    ensure(isOwner, 'هذه الصلاحية للمالك فقط.', 403);
    if (action === 'control') {
      ensure(typeof input?.enabled === 'boolean', 'الإعداد غير صالح.', 400);
      if (input.enabled !== config.enabled) {
        await db.commit([db.write(configPath, configDoc, {
          enabled: {booleanValue: input.enabled}, epoch: string(crypto.randomUUID()),
        })]);
      }
    } else {
      const gifts = input?.gifts;
      ensure(typeof gifts?.medal === 'boolean' && giftKeys.every(key =>
        Number.isSafeInteger(gifts[key]) && gifts[key] >= 0 && gifts[key] <= 1000000000),
        'أدخل كميات صحيحة للهدايا.', 400);
      await db.commit([db.write(configPath, configDoc, {gifts: string(JSON.stringify({
        ...Object.fromEntries(giftKeys.map(key => [key, gifts[key]])), medal: gifts.medal,
      }))})]);
    }
    return {ok: true};
  }

  const membership = await db.read('tribeMemberships/' + uid);
  const id = field(membership, 'tribeId')?.stringValue;
  if (action === 'status') {
    const honor = await db.read('palaceHonors/' + uid);
    const prize = validId(id) ? await db.read(prizePath(id)) : null;
    const docs = await Promise.all(palaceSites.map(site => db.read(objectivePath(site))));
    return {
      enabled: config.enabled, gifts: config.gifts, medals: Number(field(honor, 'medals')?.integerValue ?? 0),
      prizeStock: numbers(prize?.fields, materials),
      sites: Object.fromEntries(palaceSites.map((site, index) =>
        [site, publicState(readJson(docs[index], 'state'), config, now)])),
    };
  }

  ensure(['attack', 'claim'].includes(action), 'الإجراء غير متاح.', 404);
  if (action === 'attack') ensure(config.enabled, 'الهجوم على القصر والأبراج موقوف.', 403);
  ensure(validId(id), 'انضم إلى تحالف أولًا.', 403);
  const tribe = await db.read('tribes/' + id);
  ensure(field(tribe, 'leaderUid')?.stringValue === uid && memberIds(tribe).includes(uid),
    'هذا الإجراء لقائد التحالف.', 403);
  const cityPath = 'tribes/' + id + '/game/city';
  const city = await db.read(cityPath);
  ensure(city, 'أسّس قلعتك أولًا.');

  if (action === 'claim') {
    const prize = await db.read(prizePath(id));
    const saved = numbers(prize?.fields, materials);
    const stock = numbers(field(city, 'stock')?.mapValue?.fields, materials);
    const capacity = Number(field(city, 'levels')?.mapValue?.fields?.warehouse?.integerValue ?? 0) * 750;
    const claims = Object.fromEntries(materials.map(key =>
      [key, Math.min(saved[key], Math.max(0, capacity - stock[key]))]));
    ensure(materials.some(key => claims[key] > 0), 'لا تتوفر جوائز للاستلام أو أن المخزون ممتلئ.');
    await db.commit([
      db.write(prizePath(id), prize, Object.fromEntries(materials.map(key => [key, integer(saved[key] - claims[key])]))),
      db.write(cityPath, city, {stock: {mapValue: {fields: Object.fromEntries(materials.map(key =>
        [key, integer(stock[key] + claims[key])]))}}}),
    ]);
    return {ok: true};
  }

  const site = input?.site;
  ensure(palaceSites.includes(site), 'الموقع غير صالح.', 400);
  const path = objectivePath(site);
  const doc = await db.read(path);
  let battle = readJson(doc, 'state');
  ensure(!hold(battle, now), 'الموقع تحت السيطرة حتى انتهاء المدة.');
  if (battle.epoch === config.epoch && battle.closesAt) {
    ensure(battle.closesAt > now, 'انتهت الجولة وتُحسب نتيجتها.');
  } else {
    battle = {epoch: config.epoch, battleId: crypto.randomUUID(), closesAt: now + battleTime, gifts: config.gifts};
  }
  const fields = field(city, 'units')?.mapValue?.fields ?? {};
  const counts = troopGroups(numbers(fields, Object.keys(fields)));
  const score = Object.entries(unitWeights).reduce((total, [key, weight]) => total + counts[key] * weight, 0);
  ensure(Object.values(counts).every(n => Number.isSafeInteger(n) && n >= 0) &&
    Number.isSafeInteger(score) && score > 0, 'درّب جيشًا حتى تشارك بالهجوم.');
  const entry = 'palaceEntries/' + battle.battleId + '/tribes/' + id;
  if (await db.read(entry)) return {ok: true, alreadyEntered: true};
  if (!battle.leading || score > battle.leading.score) {
    battle.leading = {id, name: field(tribe, 'name')?.stringValue ?? id, score};
  }
  await db.commit([
    db.write(entry, null, {score: integer(score)}, 'enteredAt'),
    db.write(path, doc, {state: string(JSON.stringify(battle))}),
  ]);
  return {ok: true};
}
