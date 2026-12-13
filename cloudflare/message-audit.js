const collections = ['directConversations', 'conversations'];
const text = stringValue => ({ stringValue });
const documentId = doc => doc.name.split('/').at(-1);
const nameOrder = direction => ({ field: {fieldPath: '__name__'}, direction });
const validKey = value => typeof value === 'string' && value.length <= 256 &&
  value !== '.' && value !== '..' && /^[^\s/%?#\\\u0000-\u001f]+$/u.test(value);

function fail(status, message) {
  throw Object.assign(new Error(message), { status });
}

function members(doc) {
  return doc.fields?.memberIds?.arrayValue?.values
    ?.map(value => value.stringValue).filter(validKey) ?? [];
}

function readableProfile(uid, doc) {
  return {
    uid,
    name: doc?.fields?.displayName?.stringValue || 'عضو',
    memberId: doc?.fields?.memberId?.stringValue ?? '',
  };
}

async function recordAudit(db, actorUid, targetUid, reason, action, conversation) {
  const eventId = crypto.randomUUID();
  const event = {
    action: text(action),
    actorUid: text(actorUid),
    targetUid: text(targetUid),
  };
  await db.commit([
    db.write('ownerAudit/' + eventId, null, event, 'createdAt'),
    db.write('messageAuditDetails/' + eventId, null, {
      ...event,
      reason: text(reason),
      ...(conversation && { conversation: text(conversation) }),
    }, 'createdAt'),
  ]);
}

export async function handleMessageAudit(action, actor, body, db, resolve, isOwner) {
  if (!isOwner) fail(403, 'شاشة فحص الرسائل مخصصة للمالك.');
  const reason = typeof body?.reason === 'string' ? body.reason.trim() : '';
  if (!reason || reason.length > 240) fail(400, 'اكتب سبب الفحص حتى ٢٤٠ حرفًا.');

  if (action === 'conversations') {
    const uid = (await resolve(body.memberId)).uid;
    if (!validKey(uid)) fail(404, 'تعذر العثور على العضو.');
    if (body.expectedUid != null && body.expectedUid !== uid) {
      fail(409, 'تغيّر صاحب المعرّف. ابدأ فحصًا جديدًا.');
    }
    const subjectDoc = await db.read('publicProfiles/' + uid);
    if (!subjectDoc) fail(404, 'تعذر العثور على ملف العضو.');

    const cursor = body.cursor;
    const start = cursor == null ? 0 : collections.indexOf(cursor.group);
    if (start < 0 || (cursor?.id != null && !validKey(cursor.id))) {
      fail(400, 'تعذر متابعة قائمة المحادثات.');
    }
    const limit = 8;
    const rows = [];
    let next = null;
    for (let i = start; i < collections.length && rows.length < limit; i++) {
      const group = collections[i];
      const after = i === start ? cursor?.id : null;
      const found = await db.auditQuery('', {
        from: [{collectionId: group}],
        select: {fields: [{fieldPath: 'memberIds'}, {fieldPath: 'lastMessageAt'}]},
        where: {fieldFilter: {
          field: {fieldPath: 'memberIds'}, op: 'ARRAY_CONTAINS', value: text(uid),
        }},
        orderBy: [nameOrder('ASCENDING')],
        limit: limit - rows.length + 1,
        ...(after && {startAt: {before: false, values: [
          {referenceValue: db.documentName(group + '/' + after)},
        ]}}),
      });
      const capacity = limit - rows.length;
      const page = found.slice(0, capacity);
      rows.push(...page.map(doc => ({group, doc, ids: members(doc).filter(id => id !== uid)})));
      if (found.length > capacity) {
        next = {group, id: documentId(page.at(-1))};
        break;
      }
      if (rows.length === limit && i + 1 < collections.length) {
        next = {group: collections[i + 1]};
      }
    }
    const profiles = await db.auditProfiles([...new Set(rows.flatMap(row => row.ids))]);
    const conversations = rows.map(({group, doc, ids}) => ({
      group,
      id: documentId(doc),
      lastMessageAt: doc.fields?.lastMessageAt?.timestampValue ?? null,
      people: ids.map(id => readableProfile(id, profiles.get(id))),
    }));
    await recordAudit(db, actor, uid, reason, 'reviewMemberConversations');
    return {subject: readableProfile(uid, subjectDoc), conversations, next};
  }

  if (action !== 'messages') fail(404, 'إجراء الفحص غير متاح.');
  const {uid, group, id, cursor} = body;
  if (!validKey(uid) || !validKey(id) || !collections.includes(group) ||
      (cursor != null && (!validKey(cursor.id) ||
        (group === collections[0] && !Number.isFinite(Date.parse(cursor.time)))))) {
    fail(400, 'بيانات المحادثة غير صالحة.');
  }
  const path = group + '/' + id;
  const conversation = await db.read(path);
  const ids = members(conversation ?? {});
  if (!ids.includes(uid)) fail(404, 'هذه المحادثة لا تتبع العضو المحدد.');

  const dateOrder = group === collections[0];
  const limit = 30;
  const docs = await db.auditQuery(path, {
    from: [{collectionId: 'messages'}],
    select: {fields: ['senderId', 'text', 'createdAt', 'mediaType'].map(fieldPath => ({fieldPath}))},
    orderBy: [
      ...(dateOrder ? [{field: {fieldPath: 'createdAt'}, direction: 'DESCENDING'}] : []),
      nameOrder('DESCENDING'),
    ],
    limit: limit + 1,
    ...(cursor && {startAt: {before: false, values: [
      ...(dateOrder ? [{timestampValue: cursor.time}] : []),
      {referenceValue: db.documentName(path + '/messages/' + cursor.id)},
    ]}}),
  });
  const profiles = await db.auditProfiles(ids);
  const messages = docs.slice(0, limit).map(doc => {
    const sender = doc.fields?.senderId?.stringValue;
    return {
      id: documentId(doc),
      sender: readableProfile(sender ?? '', profiles.get(sender)),
      text: doc.fields?.text?.stringValue ?? '',
      mediaType: doc.fields?.mediaType?.stringValue ?? null,
      time: doc.fields?.createdAt?.timestampValue ?? null,
    };
  });
  const last = messages.at(-1);
  await recordAudit(db, actor, uid, reason, 'reviewMemberMessages', path);
  return {messages, next: docs.length > limit ? {id: last.id, time: last.time} : null};
}
