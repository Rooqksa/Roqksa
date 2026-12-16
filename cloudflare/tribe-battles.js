import { activeCastleEffect, castleBagPath, castleMarchDuration } from './castle-bag-effects.js';

const resources = ['food', 'wood', 'stone'];
const validId = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const specs = {
  infantry: ['infantry', 1], spearmen: ['infantry', 2],
  armoredGuard: ['infantry', 6], royalGuard: ['infantry', 9],
  archers: ['archers', 2], crossbowmen: ['archers', 4], eliteArchers: ['archers', 8],
  cavalry: ['cavalry', 3], heavyCavalry: ['cavalry', 5], warElephants: ['cavalry', 7],
  catapults: ['catapults', 4], rams: ['catapults', 5],
};
const field = (doc, key) => doc?.fields?.[key];
const string = (doc, key) => field(doc, key)?.stringValue;
const integer = value => ({integerValue: String(value)});
const map = values => ({
  mapValue: {fields: Object.fromEntries(Object.entries(values).map(([key, value]) => [key, integer(value)]))},
});

function requireCondition(condition, message, status = 409) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

function numbers(value, keys) {
  return Object.fromEntries(keys.map(key => {
    const count = Number(value?.mapValue?.fields?.[key]?.integerValue ?? 0);
    requireCondition(Number.isSafeInteger(count) && count >= 0, 'بيانات المعركة غير متاحة.');
    return [key, count];
  }));
}

export function troopGroups(counts) {
  const groups = {infantry: 0, archers: 0, cavalry: 0, catapults: 0};
  for (const [key, [group]] of Object.entries(specs)) {
    groups[group] += counts[key] ?? 0;
  }
  return groups;
}

export function attackTravelSeconds(counts) {
  const groups = troopGroups(counts);
  const total = Object.values(groups).reduce((sum, count) => sum + count, 0);
  const speed = (counts.cavalry ?? 0) * 20 + (counts.heavyCavalry ?? 0) * 10;
  return total ? 60 - Math.round(speed / total) : 60;
}

function power(units, enemy, defending) {
  const base = Object.entries(specs).reduce((sum, [key, [, weight]]) => sum + units[key] * weight, 0);
  const counterCavalry = 3 * Math.min(units.spearmen, enemy.cavalry);
  const exposedArchers = Math.max(0, enemy.archers - enemy.infantry);
  const flank = 2 * Math.min(units.cavalry + units.heavyCavalry + units.warElephants, exposedArchers);
  const shield = defending ? Math.min(units.infantry + 2 * units.armoredGuard +
    3 * units.royalGuard, enemy.archers + enemy.cavalry) : 0;
  return base + counterCavalry + flank + shield;
}

function allocateLoot(attacker, defender, capacity, carry) {
  const available = resources.map(key => Math.max(0, Math.min(
    Math.floor(defender[key] / 10), capacity - attacker[key],
  )));
  const total = available.reduce((sum, n) => sum + n, 0);
  const budget = Math.min(total, carry);
  const amounts = available.map(n => total ? Math.floor(n * budget / total) : 0);
  let left = budget - amounts.reduce((sum, n) => sum + n, 0);
  for (let i = 0; left > 0 && i < amounts.length; i++) {
    if (amounts[i] < available[i]) {
      amounts[i]++;
      left--;
    }
  }
  return Object.fromEntries(resources.map((key, i) => [key, amounts[i]]));
}

export async function resolveTribeBattle(uid, input, db, now = Date.now()) {
  const origin = input?.origin;
  const expected = input?.sentAt;
  requireCondition(validId(origin) && Number.isSafeInteger(expected) && expected > 0, 'بيانات المسيرة غير صالحة.', 400);
  const [tribe, membership] = await Promise.all([
    db.read('tribes/' + origin), db.read('tribeMemberships/' + uid),
  ]);
  requireCondition(string(tribe, 'leaderUid') === uid && string(membership, 'tribeId') === origin,
    'قائد القبيلة هو من يعتمد نتيجة مسيرتها.', 403);
  const missionPath = 'tribes/' + origin + '/game/mission';
  const mission = await db.read(missionPath);
  const sentAt = field(mission, 'sentAt')?.timestampValue;
  const target = string(mission, 'target');
  const mode = string(mission, 'mode');
  requireCondition(['scout', 'attack'].includes(mode) && Date.parse(sentAt) === expected &&
    validId(target) && target !== origin, 'تغيّرت المسيرة. حدّث الخريطة.');
  if (string(mission, 'state') === 'resolved') return {ok: true};
  requireCondition(string(mission, 'state') === 'marching', 'المسيرة غير نشطة.');
  const originCity = 'tribes/' + origin + '/game/city';
  const targetCity = 'tribes/' + target + '/game/city';
  const firePath = 'castleFires/' + target;
  if (mode === 'scout') {
    requireCondition(now >= expected + 20_000 && now < expected + 600_000,
      'تقرير الاستطلاع غير متاح الآن.');
    const [enemy, bag] = await Promise.all([db.read(targetCity), db.read(castleBagPath(target))]);
    requireCondition(enemy, 'القلعة غير متاحة.');
    const blocked = activeCastleEffect(bag, 'antiScout', now);
    const concealed = activeCastleEffect(bag, 'camouflage', now);
    const units = numbers(field(enemy, 'units'), Object.keys(specs));
    const report = blocked ? {blocked: {booleanValue: true}} : {
      stock: field(enemy, 'stock'),
      ...(concealed ? {concealed: {booleanValue: true}} :
        {units: integer(Object.values(units).reduce((sum, count) => sum + count, 0))}),
    };
    await db.commit([db.write(missionPath, mission, {
      state: {stringValue: 'resolved'}, report: {mapValue: {fields: report}},
    })]);
    return {ok: true};
  }
  const dispatched = numbers(field(mission, 'units'), Object.keys(specs));
  const travel = castleMarchDuration(mission, attackTravelSeconds(dispatched));
  const arrived = expected + travel * 1000;
  requireCondition(now >= arrived, 'الجيش لا يزال في الطريق.');
  const [home, enemy, fire, homeBag, enemyBag] = await Promise.all([
    db.read(originCity), db.read(targetCity), db.read(firePath),
    db.read(castleBagPath(origin)), db.read(castleBagPath(target)),
  ]);
  requireCondition(home && enemy, 'تعذّر تحميل القلعتين.');
  const attackers = activeCastleEffect(homeBag, 'reinforcements', expected)
    ? Object.fromEntries(Object.entries(dispatched).map(([unit, count]) => [unit, count + Math.floor(count / 4)]))
    : dispatched;
  const defenders = numbers(field(enemy, 'units'), Object.keys(specs));
  const hall = numbers(field(enemy, 'levels'), ['hall']).hall;
  const wall = Math.max(0, hall * 10 - attackers.catapults - 2 * attackers.rams);
  const activeAttack = key => activeCastleEffect(homeBag, key, expected);
  const activeDefense = key => activeCastleEffect(enemyBag, key, arrived);
  const attackBonus = (activeAttack('attack') ? 20 : 0) +
    (activeAttack('arrows') ? 10 : 0) + (activeAttack('horn') ? 10 : 0);
  const defenseBonus = (activeDefense('defense') ? 20 : 0) + (activeDefense('shackle') ? 10 : 0);
  const shielded = activeDefense('shield');
  const victory = !shielded &&
    power(attackers, troopGroups(defenders), false) * (100 + attackBonus) >
    power(defenders, troopGroups(attackers), true) * (100 + defenseBonus) + wall * 100;
  const report = {food: 0, wood: 0, stone: 0};
  const writes = [];
  if (victory) {
    const homeStock = numbers(field(home, 'stock'), resources);
    const enemyStock = numbers(field(enemy, 'stock'), resources);
    const capacity = numbers(field(home, 'levels'), ['warehouse']).warehouse * 750;
    const carry = Math.min(25000, 15 + attackers.catapults * 4 + attackers.rams * 8);
    Object.assign(report, allocateLoot(homeStock, enemyStock, capacity, carry));
    if (Object.values(report).some(n => n > 0)) {
      const transferred = (stock, sign) => Object.fromEntries(resources.map(key => [key, stock[key] + report[key] * sign]));
      writes.push(db.write(originCity, home, {stock: map(transferred(homeStock, 1))}));
      writes.push(db.write(targetCity, enemy, {stock: map(transferred(enemyStock, -1))}));
    }
    const visibleAt = arrived + 5000;
    const expiresAt = visibleAt + 3 * 60 * 60 * 1000;
    writes.push(db.write(firePath, fire, {
      origin: {stringValue: origin}, sentAt: {timestampValue: sentAt},
      visibleAt: {timestampValue: new Date(visibleAt).toISOString()},
      expiresAt: {timestampValue: new Date(expiresAt).toISOString()},
    }, 'startedAt'));
  }
  writes.push(db.write(missionPath, mission, {
    state: {stringValue: 'resolved'}, victory: {booleanValue: victory}, report: map(report),
    ...(shielded && {shielded: {booleanValue: true}}),
  }));
  await db.commit(writes);
  return {ok: true};
}
