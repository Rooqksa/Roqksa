const bulkPointer = 'ownerCoinGiftState/active';
const pageSize = 50;
const text = stringValue => ({ stringValue });
const integer = value => ({ integerValue: String(value) });
const stringAt = (doc, field) => doc?.fields?.[field]?.stringValue;
const numberAt = (doc, field) => Number(doc?.fields?.[field]?.integerValue ?? 0);
const auditPath = id => 'ownerAudit/' + id;

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

function job(id, doc) {
  return {
    id,
    amount: numberAt(doc, 'coins'),
    delivered: numberAt(doc, 'delivered'),
    done: doc?.fields?.done?.booleanValue === true,
  };
}

function order(db, id, uid, amount, ownerUid) {
  return db.write('coinTopUpOrders/gift_' + id + '_' + uid, null, {
    uid: text(uid),
    coins: integer(amount),
    priceHalalas: integer(0),
    reference: text(''),
    status: text('approved'),
    purchaseMode: text('ownerGift'),
    giftId: text(id),
    giftedBy: text(ownerUid),
  }, 'createdAt');
}

async function bulkStatus(db) {
  const id = stringAt(await db.read(bulkPointer), 'giftId');
  const doc = id && await db.read(auditPath(id));
  return doc ? { bulk: job(id, doc) } : { bulk: null };
}

export async function handleCoinGift(action, ownerUid, input, db, resolveMember) {
  if (action === 'status') return bulkStatus(db);
  const id = input?.id;
  if (typeof id !== 'string' || !/^[a-zA-Z0-9]{20}$/.test(id)) {
    fail('معرّف عملية الإهداء غير صالح.', 400);
  }
  const path = auditPath(id);
  const existing = await db.read(path);

  if (action === 'continue') {
    if (stringAt(existing, 'action') !== 'giftCoinsAll' ||
        stringAt(existing, 'actorUid') !== ownerUid) {
      fail('عملية الإهداء الجماعي غير موجودة.', 404);
    }
    const current = job(id, existing);
    if (current.done) return { bulk: current };

    const names = await db.memberPage(stringAt(existing, 'cursor'), pageSize + 1);
    const page = names.slice(0, pageSize);
    const delivered = current.delivered + page.length;
    const done = names.length <= pageSize;
    const writes = page.map(name =>
      order(db, id, name.slice(name.lastIndexOf('/') + 1), current.amount, ownerUid));
    writes.push(db.write(path, existing, {
      delivered: integer(delivered),
      done: { booleanValue: done },
      cursor: text(page.at(-1) ?? stringAt(existing, 'cursor') ?? ''),
    }, 'updatedAt'));
    try {
      await db.commit(writes);
    } catch (error) {
      if (error.status !== 409) throw error;
      const saved = await db.read(path);
      if (!saved || saved.updateTime === existing.updateTime) throw error;
      return { bulk: job(id, saved) };
    }
    return { bulk: { id, amount: current.amount, delivered, done } };
  }

  const all = action === 'all';
  if (!all && action !== 'member') fail('خيار الإهداء غير معروف.', 404);
  const amount = input?.amount;
  if (!Number.isSafeInteger(amount) || amount < 1) fail('أدخل عددًا صحيحًا موجبًا للكونزات.', 400);
  const kind = all ? 'giftCoinsAll' : 'giftCoinsMember';
  const target = all ? '' : input?.targetUid;
  if (typeof target !== 'string' || (!all && !target)) {
    fail('اختر العضو قبل الإهداء.', 400);
  }
  if (existing) {
    if (stringAt(existing, 'actorUid') !== ownerUid ||
        stringAt(existing, 'action') !== kind || numberAt(existing, 'coins') !== amount ||
        stringAt(existing, 'targetUid') !== target) {
      fail('معرّف الإهداء مستخدم في عملية أخرى.', 409);
    }
    return all ? { bulk: job(id, existing) } : { delivered: 1 };
  }

  const fields = {
    action: text(kind), actorUid: text(ownerUid), targetUid: text(target),
    coins: integer(amount), delivered: integer(all ? 0 : 1),
    done: { booleanValue: !all },
  };
  if (all) {
    const pointer = await db.read(bulkPointer);
    const active = stringAt(pointer, 'giftId');
    if (active && !(await db.read(auditPath(active)))?.fields?.done?.booleanValue) {
      fail('أكمل الهدية الجماعية الحالية أولًا.', 409);
    }
    await db.commit([
      db.write(path, null, { ...fields, cursor: text('') }, 'createdAt'),
      db.write(bulkPointer, pointer, { giftId: text(id) }),
    ]);
    return { bulk: { id, amount, delivered: 0, done: false } };
  }

  const uid = await resolveMember(input?.memberId);
  if (uid !== target || !await db.read('users/' + encodeURIComponent(uid))) {
    fail('تحقق من الآيدي وأعد اختيار العضو.', 422);
  }
  await db.commit([
    db.write(path, null, fields, 'createdAt'),
    order(db, id, uid, amount, ownerUid),
  ]);
  return { delivered: 1 };
}
