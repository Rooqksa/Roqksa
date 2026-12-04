const symbols = { lion: 45, tomato: 5, gazelle: 15, pepper: 5, shark: 25, carrot: 5, rabbit: 10, corn: 5 };
const choices = Object.keys(symbols);
const tiers = [10, 500, 6000, 30000, 100000];
const duration = 10000;
const configPath = 'farmWheel/roundSettings';
const roundPath = id => 'farmWheelRounds/' + id;
const statsPath = id => 'farmWheelRoundStats/' + id;
const number = (doc, key) => Number(doc?.fields?.[key]?.integerValue || 0);
const string = (doc, key) => doc?.fields?.[key]?.stringValue || '';
const list = (doc, key) => (doc?.fields?.[key]?.arrayValue?.values || []).map(v => v.stringValue);
const integer = value => ({ integerValue: String(value) });
const str = value => ({ stringValue: value });
const strings = items => ({ arrayValue: { values: items.map(str) } });
const check = doc => doc ? { updateTime: doc.updateTime } : { exists: false };

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

function update(db, path, doc, fields) {
  return {
    update: { name: db.name(path), fields },
    updateMask: { fieldPaths: Object.keys(fields) },
    currentDocument: check(doc),
  };
}

function shuffledChoice(pool) {
  let sample;
  const limit = 256 - (256 % pool.length);
  do { sample = crypto.getRandomValues(new Uint8Array(1))[0]; } while (sample >= limit);
  return pool[sample % pool.length];
}

function totals(doc) {
  return choices.map(choice => ({
    choice, picks: number(doc, choice + 'Count'),
    points: number(doc, choice + 'Points'),
  })).sort((a, b) => b.points - a.points);
}

async function currentRound(db, id, config, legacy) {
  const path = roundPath(id);
  const existing = await db.read(path);
  if (existing) return existing;
  const settings = string(config, 'settings')
    ? JSON.parse(string(config, 'settings'))
    : { enabled: legacy?.fields?.enabled?.booleanValue ?? true, pool: choices, cap: 45 };
  const effective = id >= settings.from ? settings : settings.previous || settings;
  if (!effective.enabled) return null;
  const fields = {
    pool: strings(effective.pool),
    cap: integer(effective.cap),
    result: str(shuffledChoice(effective.pool)),
  };
  try {
    await db.commit([update(db, path, null, fields)]);
    return { fields };
  } catch (error) {
    if (error.status !== 409) throw error;
    const winner = await db.read(path);
    if (!winner) throw error;
    return winner;
  }
}

async function resolvePlayer(db, uid, now, id) {
  const path = 'farmWheelPlayers/' + encodeURIComponent(uid);
  let doc = await db.read(path);
  const pending = number(doc, 'pendingRound');
  if (pending && pending < id) {
    const round = await db.read(roundPath(pending));
    if (!round || !string(round, 'result')) fail('تعذر تسوية الجولة السابقة.', 503);
    const result = string(round, 'result');
    const won = list(doc, 'selections').includes(result)
      ? number(doc, 'stake') * Math.min(symbols[result], number(round, 'cap')) : 0;
    const fields = {
      balance: integer(number(doc, 'balance') + won),
      won: integer(won),
      pendingRound: integer(0),
      selections: strings([]),
      history: strings([result, ...list(doc, 'history')].slice(0, 8)),
    };
    try {
      await db.commit([update(db, path, doc, fields)]);
    } catch (error) {
      if (error.status !== 409) throw error;
    }
    doc = await db.read(path);
    if (number(doc, 'pendingRound') === pending) fail('جاري تسوية الجولة السابقة.', 409);
  }
  const day = new Date(now + 10800000).toISOString().slice(0, 10);
  const balance = string(doc, 'day') === day
    ? number(doc, 'balance') : Math.max(100000, number(doc, 'balance'));
  return { path, doc, day, balance };
}

export async function handleFarmRounds(action, user, input, db, owner, clock = Date.now) {
  const now = clock();
  const id = Math.floor(now / duration);
  const [config, legacy] = await Promise.all([db.read(configPath), db.read('farmWheel/config')]);
  const saved = string(config, 'settings')
    ? JSON.parse(string(config, 'settings'))
    : { enabled: legacy?.fields?.enabled?.booleanValue ?? true, pool: choices, cap: 45 };
  const effective = id >= saved.from ? saved : saved.previous || saved;
  const monitor = owner || string(config, 'monitorUid') === user.sub;
  if (action === 'round-admin') {
    if (!monitor) fail('هذه الصلاحية لإدارة المزرعة فقط.', 403);
    const [live, closed, entries] = await Promise.all([
      db.read(statsPath(id)), db.read(statsPath(id - 1)), db.roundEntries(id - 1),
    ]);
    return { owner, id, current: totals(live), previous: totals(closed), entries,
      enabled: saved.enabled, pool: saved.pool, cap: saved.cap,
      monitorId: owner ? string(config, 'monitorId') : '', revision: config?.updateTime ?? '' };
  }

  if (action === 'round-settings') {
    if (!owner) fail('هذه الصلاحية للمالك فقط.', 403);
    const { enabled, pool, cap, monitorId, revision } = input ?? {};
    if (typeof enabled !== 'boolean' || !Array.isArray(pool) || pool.length < 2 ||
        new Set(pool).size !== pool.length || pool.some(choice => !choices.includes(choice)) ||
        !Number.isInteger(cap) || cap < 1 || cap > 45 ||
        typeof monitorId !== 'string' || (monitorId !== '' && !/^[0-9]{8}$/.test(monitorId))) {
      fail('تحقق من الإعدادات وأيدي المشرف المكوّن من ثمانية أرقام.', 400);
    }
    if (revision !== (config?.updateTime ?? '')) fail('تغيّرت الإعدادات. حدّث الصفحة.', 409);
    const monitorUid = monitorId ? string(await db.read('memberIds/' + monitorId), 'uid') : '';
    if (monitorId && !monitorUid) fail('لم يتم العثور على أيدي المشرف.', 404);
    const live = await db.read(roundPath(id));
    const previous = live
      ? { enabled: true, pool: list(live, 'pool'), cap: number(live, 'cap') }
      : { enabled: effective.enabled, pool: effective.pool, cap: effective.cap };
    await db.commit([update(db, configPath, config, {
      settings: str(JSON.stringify({ enabled, pool, cap, from: id + 1, previous })),
      monitorId: str(monitorId), monitorUid: str(monitorUid),
    })]);
    return { ok: true };
  }

  if (!['round-state', 'round-select'].includes(action)) fail('الطلب غير موجود.', 404);
  const [round, player, stats, ...recent] = await Promise.all([
    currentRound(db, id, config, legacy), resolvePlayer(db, user.sub, now, id),
    db.read(statsPath(id)),
    ...Array.from({ length: 8 }, (_, index) => db.read(roundPath(id - 1 - index))),
  ]);
  const { path, doc, balance, day } = player;
  const pool = list(round, 'pool');
  const cap = number(round, 'cap');
  const current = totals(stats);
  const state = {
    id, remainingMs: (id + 1) * duration - clock(), enabled: Boolean(round), balance,
    choices: pool, multipliers: Object.fromEntries(choices.map(choice => [choice, Math.min(cap, symbols[choice])])),
    totals: current, hot: current[0].points ? current[0].choice : null,
    selected: number(doc, 'pendingRound') === id ? list(doc, 'selections') : [],
    previousResult: string(recent[0], 'result'),
    history: recent.map(item => string(item, 'result')).filter(Boolean),
    won: number(doc, 'won'), monitor,
  };
  if (action === 'round-state') return state;

  const { choices: selected, amount } = input ?? {};
  if (!round || input?.id !== id || clock() >= (id + 1) * duration) fail('انتهى وقت الاختيار.', 409);
  if (state.selected.length) return state;
  if (!Array.isArray(selected) || selected.length < 1 || selected.length > 4 ||
      new Set(selected).size !== selected.length || selected.some(choice => !pool.includes(choice)) ||
      !tiers.includes(amount)) fail('اختر من رمز واحد إلى أربعة رموز متاحة.', 400);
  const cost = selected.length * amount;
  if (balance < cost) fail('نقاطك لا تكفي لهذه الاختيارات.', 400);
  const profile = await db.read('publicProfiles/' + encodeURIComponent(user.sub));
  if (clock() >= (id + 1) * duration) fail('انتهى وقت الاختيار.', 409);
  const statsFields = selected.flatMap(choice => [
    { fieldPath: choice + 'Points', increment: integer(amount) },
    { fieldPath: choice + 'Count', increment: integer(1) },
  ]);
  await db.commit([
    update(db, path, doc, {
      day: str(day), balance: integer(balance - cost), pendingRound: integer(id),
      stake: integer(amount), selections: strings(selected),
    }),
    update(db, roundPath(id) + '/entries/' + encodeURIComponent(user.sub), null, {
      memberId: str(string(profile, 'memberId') || '—'),
      choices: strings(selected), amount: integer(amount), total: integer(cost),
    }),
    { transform: { document: db.name(statsPath(id)), fieldTransforms: statsFields } },
  ]);
  return { ...state, selected, balance: balance - cost };
}
