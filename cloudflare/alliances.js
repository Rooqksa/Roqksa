import { troopGroups } from './tribe-battles.js';

const units = ['archers', 'infantry', 'cavalry', 'catapults'];
const configPath = 'allianceControl/visibility';
const validId = (value) => typeof value === 'string' && /^[a-zA-Z0-9_-]{1,128}$/.test(value);
const string = (doc, key) => doc?.fields?.[key]?.stringValue;
const member = (doc, uid) => doc?.fields?.memberUids?.arrayValue?.values?.some(
  (value) => value.stringValue === uid,
);
const slotPath = (id) => 'allianceSlots/' + id;
const challengePath = (id) => 'allianceChallenges/' + id;
const tribePath = (id) => 'tribes/' + id;
const idField = (id) => ({challengeId: {stringValue: id}});
const dataField = (data) => ({state: {stringValue: JSON.stringify(data)}});

function requireCondition(condition, message, status = 409) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

async function activeChallenge(store, tribeId) {
  const slot = await store.read(slotPath(tribeId));
  const id = string(slot, 'challengeId');
  const doc = id ? await store.read(challengePath(id)) : null;
  return {slot, doc, id, state: doc ? JSON.parse(string(doc, 'state')) : null};
}

async function army(store, id) {
  const doc = await store.read(tribePath(id) + '/game/city');
  const fields = doc?.fields?.units?.mapValue?.fields;
  const counts = troopGroups(Object.fromEntries(Object.entries(fields ?? {})
    .map(([unit, value]) => [unit, Number(value.integerValue)])));
  requireCondition(
    Object.values(counts).every((count) => Number.isSafeInteger(count) && count >= 0) &&
      Number.isSafeInteger(total(counts)),
    'تعذر قراءة أعداد الجيش.',
  );
  return counts;
}

const total = (counts) => Object.values(counts).reduce((sum, count) => sum + count, 0);
const makeSide = (doc, id) => ({
  id, name: string(doc, 'name') ?? id, army: {}, sent: [], order: null,
  delegate: null, voice: crypto.randomUUID().replaceAll('-', ''),
});

function view(state, id, index, tribe, uid, epoch) {
  const side = state.sides[index];
  const rival = state.sides[1 - index];
  const leader = uid === string(tribe, 'leaderUid');
  const delegate = side.delegate && member(tribe, side.delegate) ? side.delegate : null;
  return {
    id, phase: state.phase, side: {
      id: side.id, name: side.name, army: side.army, sent: side.sent, order: side.order, delegate,
    }, rival: {
      id: rival.id, name: rival.name, army: rival.army, sent: rival.sent,
    },
    leader, canCommand: uid === (delegate ?? string(tribe, 'leaderUid')),
    members: leader ? tribe.fields.memberUids.arrayValue.values.map((value) => value.stringValue) : [],
    incoming: index === 1,
    outcome: state.phase === 'finished' ? (state.winner === null ? 'draw' :
      state.winner === side.id ? 'win' : 'loss') : null,
    channel: state.phase === 'active' ? 'ac_' + epoch + '_' + side.voice : null,
  };
}

export async function handleAlliance(action, user, body, store, isOwner) {
  const config = await store.read(configPath);
  const enabled = config?.fields?.enabled?.booleanValue === true;
  if (action === 'visibility') return {enabled};
  if (action === 'set-visibility') {
    requireCondition(isOwner, 'هذه الصلاحية للمالك فقط.', 403);
    requireCondition(typeof body?.enabled === 'boolean', 'الإعداد غير صالح.', 400);
    if (enabled !== body.enabled) {
      const epoch = crypto.randomUUID().replaceAll('-', '').slice(0, 20);
      await store.commit([store.write(configPath, config, {
        enabled: {booleanValue: body.enabled}, epoch: {stringValue: epoch},
      })]);
    }
    return {enabled: body.enabled};
  }
  if (!enabled && action === 'status') return {enabled, challenge: null};
  requireCondition(enabled, 'تحدي الحلفاء غير متاح حالياً.', 403);

  const uid = user.sub;
  requireCondition(validId(uid), 'معرّف الحساب غير صالح.', 400);
  const membership = await store.read('tribeMemberships/' + uid);
  const tribeId = string(membership, 'tribeId');
  const tribe = validId(tribeId) ? await store.read(tribePath(tribeId)) : null;
  if (!member(tribe, uid) && action === 'status') return {enabled, challenge: null};
  requireCondition(member(tribe, uid), 'هذا التحدي لأعضاء القبيلة.', 403);

  const leader = uid === string(tribe, 'leaderUid');
  const current = await activeChallenge(store, tribeId);
  const {id, doc, state, slot} = current;
  const index = state?.sides.findIndex((side) => side.id === tribeId) ?? -1;
  const epoch = string(config, 'epoch');
  if (action === 'status') {
    return {enabled, challenge: index < 0 ? null : view(state, id, index, tribe, uid, epoch)};
  }
  if (action === 'invite') {
    const target = body?.target;
    requireCondition(leader, 'الدعوة لقائد القبيلة فقط.', 403);
    requireCondition(validId(target) && target !== tribeId, 'اختر قبيلة أخرى.', 400);
    const [rival, other] = await Promise.all([
      store.read(tribePath(target)), activeChallenge(store, target),
    ]);
    requireCondition(rival, 'القبيلة غير موجودة.', 404);
    const busy = (challenge) => ['waiting', 'active'].includes(challenge.state?.phase);
    requireCondition(!busy(current) && !busy(other), 'إحدى القبيلتين لديها تحدٍ جارٍ.');
    const nextId = crypto.randomUUID();
    const next = {phase: 'waiting', sides: [makeSide(tribe, tribeId), makeSide(rival, target)]};
    await store.commit([
      store.write(challengePath(nextId), null, dataField(next)),
      store.write(slotPath(tribeId), slot, idField(nextId)),
      store.write(slotPath(target), other.slot, idField(nextId)),
    ]);
    return {enabled, challenge: view(next, nextId, 0, tribe, uid, epoch)};
  }

  requireCondition(index >= 0 && id === body?.id, 'التحدي لم يعد متاحاً.', 404);
  const side = state.sides[index];
  const access = view(state, id, index, tribe, uid, epoch);
  if (action === 'voice') {
    requireCondition(access.channel === body?.channelName && access.channel, 'قناة الصوت تغيّرت.', 403);
    requireCondition(['listener', 'speaker'].includes(body?.role), 'نوع اتصال الصوت غير صالح.', 400);
    requireCondition(body.role !== 'speaker' || access.canCommand, 'المايك لقائد التحدي.', 403);
    return {channel: access.channel, role: body.role};
  }

  if (action === 'dismiss') {
    requireCondition(state.phase === 'finished' || state.phase === 'cancelled', 'التحدي ما زال جارياً.');
    requireCondition(leader, 'إغلاق النتيجة لقائد القبيلة.', 403);
    await store.commit([store.remove(slot)]);
    return {enabled, challenge: null};
  }
  if (action === 'accept') {
    requireCondition(leader && index === 1, 'القبول لقائد القبيلة المدعوة.', 403);
    requireCondition(state.phase === 'waiting', 'سبق الرد على الدعوة.');
    const armies = await Promise.all(state.sides.map((entry) => army(store, entry.id)));
    for (const [i, counts] of armies.entries()) {
      requireCondition(total(counts) > 0, 'تحتاج كل قبيلة إلى جيش مدرّب.');
      state.sides[i].army = counts;
    }
    state.phase = 'active';
  } else if (action === 'cancel') {
    requireCondition(leader && state.phase === 'waiting', 'هذه الدعوة لم تعد قابلة للإلغاء.', 403);
    state.phase = 'cancelled';
  } else {
    requireCondition(state.phase === 'active', 'التحدي غير نشط.');
    const unit = body?.unit;
    switch (action) {
      case 'delegate':
        requireCondition(leader, 'تفويض القيادة والمايك لقائد القبيلة فقط.', 403);
        requireCondition(body.uid === null || (validId(body.uid) && member(tribe, body.uid)),
          'اختر عضواً من قبيلتك.', 400);
        side.delegate = body.uid === uid ? null : body.uid;
        side.voice = makeSide(tribe, tribeId).voice;
        break;
      case 'order':
        requireCondition(access.canCommand, 'إصدار الأمر لقائد التحدي.', 403);
        requireCondition(units.includes(unit) && side.army[unit] > 0 && !side.sent.includes(unit),
          'هذه الوحدة غير متاحة.');
        side.order = unit;
        break;
      case 'advance':
        requireCondition(units.includes(unit) && side.order === unit && !side.sent.includes(unit),
          'الأمر تغيّر أو تم تنفيذ الهجوم.');
        side.sent.push(unit);
        side.order = null;
        break;
      case 'full':
        requireCondition(access.canCommand, 'الهجوم الكامل لقائد التحدي.', 403);
        side.sent = units.filter((key) => side.army[key] > 0);
        side.order = null;
        break;
      default:
        requireCondition(false, 'العملية غير معروفة.', 404);
    }
    if (state.sides.every((entry) => units.every((key) => !entry.army[key] || entry.sent.includes(key)))) {
      state.phase = 'finished';
      const [first, second] = state.sides.map((entry) => total(entry.army));
      state.winner = first === second ? null : state.sides[first > second ? 0 : 1].id;
    }
  }
  await store.commit([store.write(challengePath(id), doc, dataField(state))]);
  return {enabled, challenge: view(state, id, index, tribe, uid, epoch)};
}
