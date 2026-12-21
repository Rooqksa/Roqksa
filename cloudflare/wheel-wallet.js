const roundHost = 'https://roqksa-space-wheel.j222j2222.workers.dev';
import { multipliers } from './space-wheel-draw.js';
import { poolStakeWrite } from './space-wheel-pool.js';
const max = Number.MAX_SAFE_INTEGER;
const retries = 8;
const integer = value => ({ integerValue: String(value) });
const number = (doc, field) => Number(doc?.fields?.[field]?.integerValue ?? 0);
const text = value => ({ stringValue: value });

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

export async function readWalletRound(service, path) {
  if (!service) fail('خادم جولات العجلة غير جاهز.', 503);
  const response = await service.fetch(roundHost + path, { headers: { 'x-space-wheel-pool': '1' } });
  if (response.status === 404) return null;
  if (!response.ok) fail('تعذر الاتصال بالعجلة.', 503);
  return response.json();
}

export async function handleWheelWallet(action, uid, input, db, round, clock = Date.now) {
  if (action === 'result') {
    if (!Number.isSafeInteger(input?.id) || input.id < 1) fail('رقم الجولة غير صالح.', 400);
    const result = await round('/wallet-result/' + input.id);
    if (result?.id !== input.id || !Number.isInteger(result.winner) ||
        multipliers[result.winner] === undefined) fail('النتيجة قيد التحضير.', 404);
    const parent = 'spaceWheelEntries/' + input.id;
    const field = 'cabin' + result.winner;
    const [entry, leaders, wallet] = await Promise.all([
      db.read(parent + '/entries/' + encodeURIComponent(uid)),
      db.auditQuery(parent, {
        from: [{collectionId: 'entries'}],
        select: {fields: [{fieldPath: field}]},
        where: {fieldFilter: {field: {fieldPath: field}, op: 'GREATER_THAN', value: integer(0)}},
        orderBy: [{field: {fieldPath: field}, direction: 'DESCENDING'}],
        limit: 3,
      }),
      db.read('wallets/' + encodeURIComponent(uid)),
    ]);
    const profilePaths = leaders.map(doc => 'publicProfiles/' + doc.name.split('/').at(-1));
    const playerPath = 'publicProfiles/' + encodeURIComponent(uid);
    const profiles = await db.readMany([...new Set([playerPath, ...profilePaths])]);
    const payout = amount => Math.min(max, amount * multipliers[result.winner]);
    const oldPending = number(wallet, 'spaceRoundId') === result.id;
    const oldSettled = number(wallet, 'spaceSettledRound') === result.id;
    return {
      id: result.id,
      winner: result.winner,
      name: profiles.get(playerPath)?.fields?.displayName?.stringValue?.trim().slice(0, 64) || null,
      bet: entry ? number(entry, 'bet') : oldPending ? number(wallet, 'spaceReserved') : oldSettled ? null : 0,
      won: entry ? payout(number(entry, field)) : oldPending
        ? payout(JSON.parse(wallet.fields.spacePicks?.stringValue ?? '{}')[result.winner] ?? 0)
        : oldSettled ? number(wallet, 'spaceLastPrize') : 0,
      leaders: leaders.map((doc, index) => {
        const profile = profiles.get(profilePaths[index])?.fields;
        const photo = profile?.photoUrl?.stringValue ?? '';
        return {
          name: profile?.displayName?.stringValue?.trim().slice(0, 64) || 'عضو',
          photo: /^https:\/\//i.test(photo) ? photo : '',
          won: payout(number(doc, field)),
        };
      }),
    };
  }
  if (action !== 'state' && action !== 'pick') fail('طلب غير معروف.', 404);
  const path = 'wallets/' + encodeURIComponent(uid);
  const entries = action === 'pick' && input?.picks && typeof input.picks === 'object' &&
    !Array.isArray(input.picks) ? Object.entries(input.picks) : null;
  const cost = entries?.reduce((sum, [, amount]) =>
    sum + (Number.isSafeInteger(amount) ? amount : 0), 0) ?? 0;
  if (action === 'pick' && (!entries || entries.length > 4 ||
      entries.some(([key, value]) => !/^[0-7]$/.test(key) ||
        !Number.isSafeInteger(value) || value <= 0) || !Number.isSafeInteger(cost))) {
    fail('تحقق من مبالغ الكبائن المختارة.', 400);
  }
  const credits = await db.freeCoinCredits(uid);
  for (let attempt = 0; attempt < retries; attempt++) {
    const doc = await db.read(path);
    let delta = number(doc, 'spaceCoinDelta');
    let pending = number(doc, 'spaceRoundId');
    let reserved = number(doc, 'spaceReserved');
    let prize = number(doc, 'spaceLastPrize');
    let settledRound = number(doc, 'spaceSettledRound');
    let picks = JSON.parse(doc?.fields?.spacePicks?.stringValue ?? '{}');
    let changed = false;

    if (pending && clock() >= number(doc, 'spaceClosesAt')) {
      const result = await round('/wallet-result/' + pending);
      if (result && result.id === pending && Number.isInteger(result.winner) &&
          result.winner >= 0 && result.winner < multipliers.length) {
        prize = Math.min(max, (picks[result.winner] ?? 0) * multipliers[result.winner]);
        delta = Math.min(max, delta + prize);
        settledRound = pending;
        pending = 0;
        reserved = 0;
        picks = {};
        changed = true;
      }
    }

    const balance = Math.max(0, Math.min(max, credits + delta));
    if (action === 'state') {
      if (!changed) return { balance, reserved, roundId: pending, picks, prize, settledRound };
      try {
        await db.commit([db.write(path, doc, {
          spaceCoinDelta: integer(delta), spaceRoundId: integer(0),
          spaceReserved: integer(0), spacePicks: text('{}'),
          spaceLastPrize: integer(prize), spaceSettledRound: integer(settledRound),
        })]);
        return { balance, reserved, roundId: pending, picks, prize, settledRound };
      } catch (error) {
        if (error.status !== 409 || attempt === retries - 1) throw error;
        continue;
      }
    }

    const active = await round('/wallet-round');
    if (!active || active.id !== input.id || clock() < active.opensAt || clock() >= active.closesAt)
      fail('انتهى وقت الاختيار. جرّب في الجولة التالية.', 409);
    if (pending && pending !== active.id)
      fail('بانتظار تسوية الجولة السابقة.', 409);
    if (pending === active.id) {
      if (entries.length === Object.keys(picks).length &&
          entries.every(([index, amount]) => picks[index] === amount)) {
        return { balance, reserved, roundId: pending, picks, prize, settledRound };
      }
      fail('اختيارات هذه الجولة مثبتة بالفعل.', 409);
    }
    if (cost > balance + reserved) fail('رصيد الكونز لا يكفي.', 400);

    const previousCost = reserved;
    delta += previousCost - cost;
    try {
      const writes = [db.write(path, doc, {
        spaceCoinDelta: integer(delta),
        spaceRoundId: integer(cost ? active.id : 0),
        spaceClosesAt: integer(active.closesAt),
        spaceReserved: integer(cost),
        spacePicks: text(JSON.stringify(input.picks)),
        spaceLastPrize: integer(prize),
        spaceSettledRound: integer(settledRound),
      })];
      if (cost) {
        if (active.pool) writes.push(await poolStakeWrite(db, active, entries));
        writes.push(db.write('spaceWheelEntries/' + active.id + '/entries/' + encodeURIComponent(uid),
          null, { bet: integer(cost), ...Object.fromEntries(
            entries.map(([index, amount]) => ['cabin' + index, integer(amount)])),
          }));
      }
      if (clock() >= active.closesAt) fail('انتهى وقت الاختيار. جرّب في الجولة التالية.', 409);
      await db.commit(writes);
      return { balance: balance + previousCost - cost, reserved: cost,
        roundId: cost ? active.id : 0, picks: input.picks, prize, settledRound };
    } catch (error) {
      if (error.status !== 409 || attempt === retries - 1) throw error;
    }
  }
}
