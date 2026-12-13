const maxMembers = 50;
const maxLevel = 15;
const validUid = (value) => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const tribePath = (id) => 'tribes/' + id;
const membershipPath = (uid) => 'tribeMemberships/' + uid;
const field = (doc, key) => doc?.fields?.[key]?.stringValue;
const string = (value) => ({stringValue: value});
const integer = (value) => ({integerValue: String(value)});
const ids = (doc, key) => (doc?.fields?.[key]?.arrayValue?.values ?? [])
  .map((value) => value.stringValue).filter(validUid);
const array = (values) => ({arrayValue: {values: values.map(string)}});

function fail(message, status) {
  throw Object.assign(new Error(message), {status});
}

function text(value, max, required = false) {
  const trimmed = typeof value === 'string' ? value.trim() : '';
  if (trimmed.length > max || (required && !trimmed)) fail('تحقق من الاسم والوصف.', 400);
  return trimmed;
}

function view(id, doc, includeMembers = false) {
  return {
    id,
    name: field(doc, 'name'),
    description: field(doc, 'description') ?? '',
    leaderUid: field(doc, 'leaderUid'),
    level: Math.min(maxLevel, Math.max(1, Number(doc.fields.level?.integerValue) || 1)),
    createdAt: doc.fields.createdAt?.timestampValue ?? null,
    maxMembers,
    memberUids: includeMembers ? ids(doc, 'memberUids') : [],
  };
}

export async function handleTribe(action, actor, body, store) {
  const uid = actor.sub;
  if (!validUid(uid)) fail('معرّف الحساب غير صالح.', 400);
  if (action === 'profile') {
    const target = body?.uid;
    if (!validUid(target)) fail('معرّف الحساب غير صالح.', 400);
    const targetMembership = await store.read(membershipPath(target));
    const id = field(targetMembership, 'tribeId');
    const doc = validUid(id) ? await store.read(tribePath(id)) : null;
    return {tribe: doc ? view(id, doc) : null};
  }

  const membership = await store.read(membershipPath(uid));
  const currentId = field(membership, 'tribeId');

  if (action === 'create') {
    if (currentId) fail('أنت عضو في قبيلة بالفعل.', 409);
    const name = text(body?.name, 32, true);
    const description = text(body?.description, 240);
    await store.commit([
      store.write(tribePath(uid), null, {name: string(name), description: string(description),
        leaderUid: string(uid), level: integer(1), memberUids: array([uid]), applicantUids: array([])}, 'createdAt'),
      store.write(membershipPath(uid), null, {tribeId: string(uid)}),
    ]);
    return {ok: true};
  }

  const id = body?.id;
  if (!validUid(id)) fail('معرّف القبيلة غير صالح.', 400);
  const path = tribePath(id);
  const doc = await store.read(path);
  if (!doc) fail('القبيلة غير موجودة.', 404);
  const tribe = view(id, doc, true);
  const leader = tribe.leaderUid === uid;
  const applicants = ids(doc, 'applicantUids');
  const members = tribe.memberUids;
  if (action === 'details') {
    return {tribe, isMember: currentId === id, canJoin: !currentId,
      pending: applicants.includes(uid), applicants: leader ? applicants : []};
  }
  if (action === 'join') {
    if (currentId) fail('أنت عضو في قبيلة بالفعل.', 409);
    if (applicants.includes(uid)) return {ok: true};
    if (members.length >= maxMembers || applicants.length >= maxMembers) fail('القبيلة أو قائمة الطلبات ممتلئة.', 409);
    await store.commit([store.write(path, doc, {applicantUids: array([...applicants, uid])})]);
    return {ok: true};
  }
  if (action === 'leave') {
    if (currentId !== id) return {ok: true};
    if (leader) fail('لا يمكن للقائد مغادرة القبيلة.', 409);
    await store.commit([
      store.write(path, doc, {memberUids: array(members.filter((member) => member !== uid))}),
      store.remove(membership),
    ]);
    return {ok: true};
  }
  if (!leader) fail('هذا الإجراء متاح لقائد القبيلة فقط.', 403);
  if (action === 'edit') {
    await store.commit([store.write(path, doc, {
      name: string(text(body?.name, 32, true)),
      description: string(text(body?.description, 240)),
    })]);
    return {ok: true};
  }
  if (action === 'decide') {
    const target = body?.uid;
    if (!validUid(target) || typeof body.accept !== 'boolean') fail('طلب الانضمام غير صالح.', 400);
    if (!applicants.includes(target)) return {ok: true};
    const fields = {applicantUids: array(applicants.filter((member) => member !== target))};
    const writes = [];
    if (body.accept) {
      if (members.length >= maxMembers) fail('القبيلة ممتلئة.', 409);
      if (await store.read(membershipPath(target))) fail('انضمّ هذا العضو إلى قبيلة أخرى.', 409);
      fields.memberUids = array([...members, target]);
      writes.push(store.write(membershipPath(target), null, {tribeId: string(id)}));
    }
    writes.push(store.write(path, doc, fields));
    await store.commit(writes);
    return {ok: true};
  }
  fail('المسار غير موجود.', 404);
}
