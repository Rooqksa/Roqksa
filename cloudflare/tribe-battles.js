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
  requireCondition(string(mission, 'mode') === 'attack' && Date.parse(sentAt) === expected &&
    validId(target) && target !== origin, 'تغيّرت المسيرة. حدّث الخريطة.');
  if (string(mission, 'state') === 'resolved') return {ok: true};
  requireCondition(string(mission, 'state') === 'marching', 'المسيرة غير نشطة.');
  const attackers = numbers(field(mission, 'units'), Object.keys(specs));
  requireCondition(now >= expected + attackTravelSeconds(attackers) * 1000, 'الجيش لا يزال في الطريق.');
  const originCity = 'tribes/' + origin + '/game/city';
  const targetCity = 'tribes/' + target + '/game/city';
  const firePath = 'castleFires/' + target;
  const [home, enemy, fire] = await Promise.all([db.read(originCity), db.read(targetCity), db.read(firePath)]);
  requireCondition(home && enemy, 'تعذّر تحميل القلعتين.');
  const defenders = numbers(field(enemy, 'units'), Object.keys(specs));
  const hall = numbers(field(enemy, 'levels'), ['hall']).hall;
  const wall = Math.max(0, hall * 10 - attackers.catapults - 2 * attackers.rams);
  const victory = power(attackers, troopGroups(defenders), false) >
    power(defenders, troopGroups(attackers), true) + wall;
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
    const visibleAt = expected + (attackTravelSeconds(attackers) + 5) * 1000;
    const expiresAt = visibleAt + 3 * 60 * 60 * 1000;
    writes.push(db.write(firePath, fire, {
      origin: {stringValue: origin}, sentAt: {timestampValue: sentAt},
      visibleAt: {timestampValue: new Date(visibleAt).toISOString()},
      expiresAt: {timestampValue: new Date(expiresAt).toISOString()},
    }, 'startedAt'));
  }
  writes.push(db.write(missionPath, mission, {
    state: {stringValue: 'resolved'}, victory: {booleanValue: victory}, report: map(report),
  }));
  await db.commit(writes);
  return {ok: true};
}
