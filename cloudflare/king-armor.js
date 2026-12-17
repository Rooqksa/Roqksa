const hour = 60 * 60 * 1000;
const slots = Object.freeze({
  chest: ['chest'],
  headHands: ['helmet', 'gloves'],
  legsFeet: ['trousers', 'boots'],
});
const tiers = ['white', 'green', 'blue', 'gold', 'red'];
const limits = {
  green: { wallet: 'mine', any: 30 },
  blue: { wallet: 'mine', any: 40 },
  gold: { wallet: 'gold', chest: 200 },
  red: { wallet: 'red', any: 500 },
};
const configPath = 'appConfig/kingArmor';
const json = doc => JSON.parse(doc?.fields?.payload?.stringValue ?? '{}');
const payload = state => ({ payload: { stringValue: JSON.stringify(state) } });

function check(condition, message, status = 409) {
  if (!condition) throw Object.assign(new Error(message), { status });
}

function view(state, config, now) {
  return {
    ...state,
    slots,
    nextCollectionAt: state.mineAt === null ? null : state.mineAt + hour,
    serverAt: now,
    costs: {
      green: { mine: limits.green.any },
      blue: { mine: limits.blue.any },
      gold: {
        chest: limits.gold.chest,
        headHands: config.goldHeadHands ?? null,
        legsFeet: config.goldLegsFeet ?? null,
      },
      red: { red: limits.red.any },
    },
  };
}

function playerState(doc) {
  return {
    armor: { chest: 'white', headHands: 'white', legsFeet: 'white' },
    crystals: { mine: 0, gold: 0, red: 0 },
    mineAt: null,
    ...json(doc),
  };
}

export async function kingArmorAction(db, uid, action, input, now, isOwner = false) {
  const path = 'kingArmor/' + uid;
  const [previous, settings] = await Promise.all([db.read(path), db.read(configPath)]);
  const config = json(settings);
  if (action === 'configure') {
    check(isOwner, 'تعديل صناعة الدروع من صلاحيات المالك.', 403);
    const keys = ['goldHeadHands', 'goldLegsFeet', 'rewardGold', 'rewardRed'];
    const next = Object.fromEntries(keys.map(key => {
      const value = input?.[key] ?? null;
      check(value === null || (Number.isSafeInteger(value) && value > 0 && value <= 1000000),
        'قيمة الكرستال غير صالحة.', 400);
      return [key, value];
    }));
    await db.commit([db.write(configPath, settings, payload(next))]);
    return next;
  }
  const state = playerState(previous);
  if (action === 'status') return view(state, config, now);
  if (action === 'start-mine') {
    check(state.mineAt === null, 'بدأ جمع المادة في المنجم بالفعل.');
    state.mineAt = now;
  } else if (action === 'collect') {
    const hours = state.mineAt === null ? 0 : Math.floor((now - state.mineAt) / hour);
    check(hours >= 1, 'لم تكتمل أول ساعة جمع.');
    state.mineAt += hours * hour;
    state.crystals.mine += hours * 6;
  } else if (action === 'merge') {
    const group = input?.group;
    check(Object.hasOwn(slots, group), 'مجموعة الدروع غير صالحة.', 400);
    const tier = tiers[tiers.indexOf(state.armor[group]) + 1];
    check(tier, 'هذه المجموعة في أعلى رتبة.');
    const recipe = limits[tier];
    const cost = tier !== 'gold'
      ? recipe.any
      : group === 'chest' ? recipe.chest
        : group === 'headHands' ? config.goldHeadHands : config.goldLegsFeet;
    check(cost, 'تكلفة هذه المجموعة الذهبية لم تُحدد بعد.');
    check(state.crystals[recipe.wallet] >= cost, 'المادة أو الكرستال غير كافٍ للدمج.');
    state.crystals[recipe.wallet] -= cost;
    state.armor[group] = tier;
  } else {
    check(false, 'إجراء الدروع غير متاح.', 404);
  }
  await db.commit([db.write(path, previous, payload(state))]);
  return view(state, config, now);
}

export async function convoyArmorRewardWrites(db, uid) {
  const path = 'kingArmor/' + uid;
  const config = json(await db.read(configPath));
  if (!config.rewardGold && !config.rewardRed) return [];
  const doc = await db.read(path);
  const state = playerState(doc);
  state.crystals.gold += config.rewardGold ?? 0;
  state.crystals.red += config.rewardRed ?? 0;
  return [db.write(path, doc, payload(state))];
}
