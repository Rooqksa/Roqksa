const choices = ['lion', 'tomato', 'gazelle', 'pepper', 'shark', 'carrot', 'rabbit', 'corn'];
const amounts = [10, 500, 6000, 30000, 100000];
const dailyPoints = 100000;
const defaultConfig = { enabled: true, multiplier: 3 };

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

const integer = value => ({ integerValue: String(value) });
const numbers = (doc, field) => Number(doc?.fields?.[field]?.integerValue ?? 0);
const condition = doc => doc ? { updateTime: doc.updateTime } : { exists: false };

export async function handleFarmWheel(action, user, input, db, isOwner) {
  if (!['state', 'spin', 'admin', 'settings'].includes(action)) {
    fail('الطلب غير موجود.', 404);
  }
  if (['admin', 'settings'].includes(action) && !isOwner) {
    fail('هذه الصلاحية للمالك فقط.', 403);
  }

  const configPath = 'farmWheel/config';
  const configDoc = await db.read(configPath);
  const config = configDoc ? {
    enabled: configDoc.fields.enabled.booleanValue,
    multiplier: numbers(configDoc, 'multiplier'),
  } : defaultConfig;
  const revision = configDoc?.updateTime ?? '';

  if (action === 'settings') {
    if (typeof input?.enabled !== 'boolean' ||
        !Number.isInteger(input.multiplier) || input.multiplier < 1 || input.multiplier > 5) {
      fail('اختر مضاعفًا من ١ إلى ٥.', 400);
    }
    if (input.revision !== revision) fail('تغيّرت الإعدادات. حدّث الصفحة.', 409);
    await db.commit([{
      update: { name: db.name(configPath), fields: {
        enabled: { booleanValue: input.enabled }, multiplier: integer(input.multiplier),
      } },
      currentDocument: condition(configDoc),
    }]);
    return { ok: true };
  }

  if (action === 'admin') {
    const totals = await Promise.all(choices.map(async choice => {
      const doc = await db.read('farmWheelStats/' + choice);
      return { choice, picks: numbers(doc, 'picks') };
    }));
    return { ...config, revision, totals: totals.sort((a, b) => b.picks - a.picks) };
  }

  const playerPath = 'farmWheelPlayers/' + encodeURIComponent(user.sub);
  const player = await db.read(playerPath);
  const now = Date.now();
  const riyadhDay = new Date(now + 3 * 3600000).toISOString().slice(0, 10);
  const balance = player?.fields?.day?.stringValue === riyadhDay
    ? numbers(player, 'balance')
    : Math.max(dailyPoints, numbers(player, 'balance'));
  const history = (player?.fields?.history?.arrayValue?.values ?? []).map(value => value.stringValue);
  const state = { ...config, revision, balance, history };
  if (action === 'state') return state;
  if (numbers(player, 'pendingRound')) fail('افتح النسخة المحدثة لتسوية الجولة.', 409);

  const { choice, amount, requestId } = input ?? {};
  if (!choices.includes(choice) || !amounts.includes(amount) ||
      typeof requestId !== 'string' || !/^[a-f0-9-]{20,64}$/.test(requestId)) {
    fail('اختر رمزًا وفئة صحيحة.', 400);
  }
  if (player?.fields?.requestId?.stringValue === requestId) {
    return { ...state, result: history[0], won: numbers(player, 'won') };
  }
  if (!config.enabled) fail('العجلة متوقفة مؤقتًا.', 409);
  if (input.revision !== revision) fail('تغيّرت المكافأة. حدّث اللعبة قبل اللف.', 409);
  if (balance < amount) fail('نقاطك لا تكفي لهذه الفئة.', 400);
  if (now - numbers(player, 'lastSpin') < 1800) fail('انتظر لحظة بين اللفات.', 429);

  // Eight outcomes divide the entropy range evenly. The selected symbol and pick counts
  // are intentionally excluded from the draw.
  const result = choices[crypto.getRandomValues(new Uint8Array(1))[0] % choices.length];
  const won = result === choice ? amount * config.multiplier : 0;
  const next = { ...state, balance: balance - amount + won, history: [result, ...history].slice(0, 8) };
  await db.commit([
    { verify: db.name(configPath), currentDocument: condition(configDoc) },
    { update: { name: db.name(playerPath), fields: {
      day: { stringValue: riyadhDay },
      balance: integer(next.balance),
      history: { arrayValue: { values: next.history.map(value => ({ stringValue: value })) } },
      requestId: { stringValue: requestId },
      won: integer(won),
      lastSpin: integer(now),
    } }, currentDocument: condition(player) },
    { transform: { document: db.name('farmWheelStats/' + choice), fieldTransforms: [
      { fieldPath: 'picks', increment: integer(1) },
    ] } },
  ]);
  return { ...next, result, won };
}
