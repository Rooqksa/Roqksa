import { spendWalletCoins } from './tribe-markets.js';
import { convoyArmorRewardWrites } from './king-armor.js';

const fourHours = 4 * 60 * 60 * 1000;
export const ransomLimits = Object.freeze({ food: 150000, wood: 30000, coins: 6000 });
export const prisonPenalty = Object.freeze({ food: 40000, wood: 30000, stone: 30000 });
const field = (doc, key) => doc?.fields?.[key];
const integer = value => ({ integerValue: String(value) });
const string = value => ({ stringValue: value });
const stockFields = city => field(city, 'stock')?.mapValue?.fields ?? {};
const stockAmount = (city, key) => Number(stockFields(city)[key]?.integerValue ?? 0);
const cityPath = tribe => 'tribes/' + tribe + '/game/city';
const casePath = id => 'convoyCaptivities/' + id;
const prisonerPath = uid => 'convoyPrisonerLocks/' + uid;
const active = state => state?.status === 'held' || state?.status === 'awaiting_support';

function check(condition, message, status = 409) {
  if (!condition) throw Object.assign(new Error(message), { status });
}

export function prisonState(doc) {
  const value = field(doc, 'state')?.stringValue;
  return value ? JSON.parse(value) : null;
}

function prisonWrite(db, state, previous) {
  return db.write(casePath(state.id), previous, {
    state: string(JSON.stringify(state)),
    activeCaptor: string(active(state) ? state.captor.uid : ''),
    subjectUid: string(state.captive.uid),
    settleAt: integer(state.settleAt),
    status: string(state.status),
  });
}

export async function recordConvoyCapture(db, event) {
  const [previous, lock] = await Promise.all([
    db.read(casePath(event.id)), db.read(prisonerPath(event.captive.uid)),
  ]);
  if (previous) return prisonState(previous);
  check(!lock, 'هذا الملك في الأسر بالفعل.');
  const deadline = event.capturedAt + fourHours;
  const state = { ...event, status: 'held', deadline, settleAt: deadline, ransom: null };
  await db.commit([
    ...await convoyArmorRewardWrites(db, event.captor.uid),
    prisonWrite(db, state, null),
    db.write(prisonerPath(event.captive.uid), null, { caseId: string(event.id) }),
  ]);
  return state;
}

function stockChange(db, tribe, city, delta, direction) {
  const next = { ...stockFields(city) };
  for (const [key, amount] of Object.entries(delta)) {
    if (key !== 'coins' && amount > 0) next[key] = integer(stockAmount(city, key) + direction * amount);
  }
  return db.write(cityPath(tribe), city, { stock: { mapValue: { fields: next } } });
}

function shortages(city, required) {
  return Object.fromEntries(Object.entries(required)
    .filter(([key, amount]) => key !== 'coins' && amount > stockAmount(city, key))
    .map(([key, amount]) => [key, amount - stockAmount(city, key)]));
}

async function release(db, previous, state, status, now, writes = []) {
  const lock = await db.read(prisonerPath(state.captive.uid));
  check(field(lock, 'caseId')?.stringValue === state.id, 'تغيّرت حالة الأسر. حدّث الصفحة.');
  const next = { ...state, status, releasedAt: now, settleAt: 0, missing: {} };
  await db.commit([...writes, prisonWrite(db, next, previous), db.remove(lock)]);
  return next;
}

export async function settleConvoyCaptivity(db, id, now) {
  const previous = await db.read(casePath(id));
  const state = prisonState(previous);
  if (!active(state) || state.settleAt > now) return state;
  const city = await db.read(cityPath(state.captive.tribe));
  check(city, 'تعذّر قراءة موارد قلعة الملك.', 503);
  const missing = shortages(city, prisonPenalty);
  if (Object.keys(missing).length) {
    const next = { ...state, status: 'awaiting_support', missing, settleAt: now + 60000 };
    await db.commit([prisonWrite(db, next, previous)]);
    return next;
  }
  return release(db, previous, state, 'penalty_paid', now, [
    stockChange(db, state.captive.tribe, city, prisonPenalty, -1),
  ]);
}

async function sendSupportBox(db, uid, state, input, now) {
  check(active(state) && uid !== state.captive.uid && uid !== state.captor.uid,
    'هذا الملك غير متاح للدعم.', 403);
  const [member, friendship] = await Promise.all([
    db.read('tribeMemberships/' + uid),
    db.read('friendships/' + uid + '/friends/' + state.captive.uid),
  ]);
  const senderTribe = field(member, 'tribeId')?.stringValue;
  check(senderTribe === state.captive.tribe || field(friendship, 'status')?.stringValue === 'accepted',
    'إرسال الصناديق متاح لأفراد القبيلة والأصدقاء.', 403);

  const resources = { food: 150000, wood: 30000, stone: 30000, coins: 6000 };
  const amount = input?.amount;
  const type = input?.resource;
  check(Object.hasOwn(resources, type) && Number.isSafeInteger(amount) && amount > 0 && amount <= resources[type],
    'حدد نوع الصندوق وكميته ضمن الحد المسموح.', 400);
  check(typeof input?.requestId === 'string' && /^[a-zA-Z0-9-]{16,80}$/.test(input.requestId),
    'معرف صندوق الدعم غير صالح.', 400);
  const receiptPath = 'convoySupportBoxes/' + uid + '_' + input.requestId;
  const past = await db.read(receiptPath);
  if (past) {
    check(field(past, 'caseId')?.stringValue === state.id &&
      field(past, 'resource')?.stringValue === type &&
      Number(field(past, 'amount')?.integerValue) === amount, 'هذا الطلب مستخدم بالفعل.');
    return { sent: true };
  }
  const writes = [];
  if (type === 'coins') {
    const walletPath = 'wallets/' + state.captive.uid;
    const [debit, wallet] = await Promise.all([spendWalletCoins(db, uid, amount), db.read(walletPath)]);
    const delta = Number(field(wallet, 'spaceCoinDelta')?.integerValue ?? 0);
    writes.push(debit, db.write(walletPath, wallet, { spaceCoinDelta: integer(delta + amount) }));
  } else {
    check(senderTribe && senderTribe !== state.captive.tribe,
      'موارد القلعة مشتركة بين أفراد القبيلة. يمكنك دعم ملكك بالكوينز من محفظتك.');
    const [tribe, source, target] = await Promise.all([
      db.read('tribes/' + senderTribe), db.read(cityPath(senderTribe)),
      db.read(cityPath(state.captive.tribe)),
    ]);
    check(field(tribe, 'leaderUid')?.stringValue === uid, 'صناديق الموارد من صلاحيات قائد القلعة.', 403);
    check(source && target && stockAmount(source, type) >= amount, 'رصيد الموارد غير كافٍ.');
    const delta = { [type]: amount };
    writes.push(
      stockChange(db, senderTribe, source, delta, -1),
      stockChange(db, state.captive.tribe, target, delta, 1),
    );
  }
  writes.push(db.write(receiptPath, null, {
    caseId: string(state.id), senderUid: string(uid), captiveUid: string(state.captive.uid),
    resource: string(type), amount: integer(amount), sentAt: integer(now),
  }));
  await db.commit(writes);
  return { sent: true };
}

export async function convoyPrisonAction(db, uid, action, input, now) {
  check(typeof input?.id === 'string' && /^[a-f0-9-]{36}$/.test(input.id), 'معرّف الأسر غير صالح.', 400);
  const previous = await db.read(casePath(input.id));
  const state = prisonState(previous);
  check(state, 'حالة الأسر غير موجودة.', 404);
  if (action === 'support') return sendSupportBox(db, uid, state, input, now);
  const isCaptor = state.captor.uid === uid;
  check(isCaptor || state.captive.uid === uid, 'هذه المبارزة تخص لاعبين آخرين.', 403);
  if (action === 'status') return state;
  check(active(state), 'أُطلق الملك بالفعل.');
  if (action === 'release') {
    check(isCaptor, 'الإطلاق من صلاحيات الملك الآسر.', 403);
    return release(db, previous, state, 'released', now);
  }
  check(now < state.deadline, 'انتهت مهلة الفدية.');
  if (action === 'set-ransom') {
    check(isCaptor, 'الملك الآسر هو الذي يحدد الفدية.', 403);
    check(!state.ransom, 'سبق تحديد الفدية.');
    const ransom = Object.fromEntries(Object.entries(ransomLimits).map(([key, max]) => {
      const amount = input[key];
      check(Number.isSafeInteger(amount) && amount >= 0 && amount <= max, 'تجاوز مبلغ الفدية الحد المسموح.', 400);
      return [key, amount];
    }));
    check(Object.values(ransom).some(amount => amount > 0), 'استخدم الإطلاق المجاني لإلغاء الفدية.', 400);
    const next = { ...state, ransom };
    await db.commit([prisonWrite(db, next, previous)]);
    return next;
  }
  check(action === 'pay', 'إجراء الأسر غير متاح.', 404);
  check(!isCaptor && state.ransom, 'تُدفع الفدية من حساب الملك الأسير بعد تحديدها.', 403);
  const [prisonerCity, captorCity] = await Promise.all([
    db.read(cityPath(state.captive.tribe)), db.read(cityPath(state.captor.tribe)),
  ]);
  check(prisonerCity && captorCity, 'تعذّر تحميل موارد القلعتين.', 503);
  check(!Object.keys(shortages(prisonerCity, state.ransom)).length, 'موارد قلعتك غير كافية لدفع الفدية.');
  const writes = [
    stockChange(db, state.captive.tribe, prisonerCity, state.ransom, -1),
    stockChange(db, state.captor.tribe, captorCity, state.ransom, 1),
  ];
  if (state.ransom.coins > 0) {
    const path = 'wallets/' + state.captor.uid;
    const [debit, wallet] = await Promise.all([spendWalletCoins(db, uid, state.ransom.coins), db.read(path)]);
    const balance = Number(field(wallet, 'spaceCoinDelta')?.integerValue ?? 0);
    writes.push(debit, db.write(path, wallet, { spaceCoinDelta: integer(balance + state.ransom.coins) }));
  }
  return release(db, previous, state, 'ransom_paid', now, writes);
}
