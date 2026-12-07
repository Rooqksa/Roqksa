const roundHost = 'https://roqksa-space-wheel.j222j2222.workers.dev';
const multipliers = [40, 5, 15, 5, 25, 5, 10, 7];
const max = Number.MAX_SAFE_INTEGER;
const integer = value => ({ integerValue: String(value) });
const number = (doc, field) => Number(doc?.fields?.[field]?.integerValue ?? 0);
const text = value => ({ stringValue: value });

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

export async function readWalletRound(service, path) {
  if (!service) fail('خادم جولات العجلة غير جاهز.', 503);
  const response = await service.fetch(roundHost + path);
  if (response.status === 404) return null;
  if (!response.ok) fail('تعذر الاتصال بالعجلة.', 503);
  return response.json();
}

export async function handleWheelWallet(action, uid, input, db, round, clock = Date.now) {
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
  for (let attempt = 0; attempt < 3; attempt++) {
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
        if (error.status !== 409 || attempt === 2) throw error;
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
      await db.commit([db.write(path, doc, {
        spaceCoinDelta: integer(delta),
        spaceRoundId: integer(cost ? active.id : 0),
        spaceClosesAt: integer(active.closesAt),
        spaceReserved: integer(cost),
        spacePicks: text(JSON.stringify(input.picks)),
        spaceLastPrize: integer(prize),
        spaceSettledRound: integer(settledRound),
      })]);
      return { balance: balance + previousCost - cost, reserved: cost,
        roundId: cost ? active.id : 0, picks: input.picks, prize, settledRound };
    } catch (error) {
      if (error.status !== 409 || attempt === 2) throw error;
    }
  }
}
