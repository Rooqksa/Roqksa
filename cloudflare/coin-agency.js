const MAX_COINS = 1_000_000_000;
const PACKS = {
  starter: { coins: 100_000, priceHalalas: 32_000 },
  growth: { coins: 500_000, priceHalalas: 145_000 },
  elite: { coins: 1_000_000, priceHalalas: 275_000 },
};
const string = stringValue => ({ stringValue });
const int = integerValue => ({ integerValue: String(integerValue) });
const flag = booleanValue => ({ booleanValue });
const fields = doc => doc?.fields ?? {};
const text = (doc, key) => fields(doc)[key]?.stringValue ?? '';
const number = (doc, key) => Number(fields(doc)[key]?.integerValue ?? 0);
const enabled = doc => fields(doc).active?.booleanValue === true;
const agencyPath = uid => 'coinAgencies/' + uid;
const eventPath = (uid, id) => agencyPath(uid) + '/operations/' + id;

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

function uid(value) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(value)) {
    fail('حساب العضو غير صالح.', 400);
  }
  return value;
}

function operationId(value) {
  if (typeof value !== 'string' || !/^[A-Za-z0-9]{20}$/.test(value)) {
    fail('معرّف العملية غير صالح.', 400);
  }
  return value;
}

function amount(value, minimum = 1) {
  if (!Number.isSafeInteger(value) || value < minimum || value > MAX_COINS) {
    fail('أدخل عددًا صحيحًا صالحًا للكوينز.', 400);
  }
  return value;
}

function entry(doc) {
  return {
    id: doc.name.split('/').at(-1),
    type: text(doc, 'type'),
    status: text(doc, 'status'),
    coins: number(doc, 'coins'),
    memberId: text(doc, 'memberId'),
    pack: text(doc, 'pack'),
    priceHalalas: number(doc, 'priceHalalas'),
  };
}

async function status(db, target) {
  const doc = await db.read(agencyPath(target));
  return { active: enabled(doc), balance: number(doc, 'balance') };
}

async function operations(db, target, pendingOnly) {
  const matching = pendingOnly ? {
    where: { fieldFilter: {
      field: { fieldPath: 'status' },
      op: 'EQUAL',
      value: string('pending'),
    } },
  } : {
    orderBy: [{ field: { fieldPath: 'createdAt' }, direction: 'DESCENDING' }],
  };
  const docs = await db.auditQuery(agencyPath(target), {
    from: [{ collectionId: 'operations' }],
    limit: 40,
    ...matching,
  });
  return docs.map(entry);
}

function requireActive(doc) {
  if (!enabled(doc)) fail('الوكالة تحتاج تفعيل المالك.', 403);
}

function verifyReplay(event, expected) {
  for (const [key, value] of Object.entries(expected)) {
    if (JSON.stringify(fields(event)[key]) !== JSON.stringify(value)) {
      fail('معرّف العملية مرتبط بطلب آخر.', 409);
    }
  }
}

export async function handleCoinAgency(action, actor, body, db, resolveMember, isOwner) {
  const admin = action.startsWith('owner-');
  if (admin && !isOwner) fail('هذه الصلاحية للمالك فقط.', 403);
  const target = admin ? uid(body.targetUid) : uid(actor);
  const path = agencyPath(target);
  if (action === 'status') return status(db, target);
  if (action === 'dashboard' || action === 'owner-dashboard') {
    const summary = await status(db, target);
    if (!admin && !summary.active) return { ...summary, operations: [] };
    return { ...summary, operations: await operations(db, target, admin) };
  }

  const id = operationId(body.id);
  const eventDocument = eventPath(target, id);
  const account = await db.read(path);
  const existing = await db.read(eventDocument);
  const balance = number(account, 'balance');

  if (action === 'owner-decide') {
    if (typeof body.approve !== 'boolean' || text(existing, 'type') !== 'pack') {
      fail('طلب الباقة غير موجود.', 404);
    }
    const decision = body.approve ? 'approved' : 'rejected';
    const previous = text(existing, 'status');
    if (previous === decision) return { balance };
    if (previous !== 'pending') fail('تمت مراجعة هذا الطلب سابقًا.', 409);
    if (body.approve) requireActive(account);
    const next = body.approve ? amount(balance + number(existing, 'coins'), 0) : balance;
    const writes = [db.write(eventDocument, existing, {
      status: string(decision), reviewedBy: string(actor),
    }, 'reviewedAt')];
    if (body.approve) writes.push(db.write(path, account, { balance: int(next) }, 'updatedAt'));
    await db.commit(writes);
    return { balance: next };
  }

  if (action === 'owner-save') {
    if (typeof body.active !== 'boolean') fail('اختر حالة الوكالة.', 400);
    const credit = amount(body.coins, 0);
    const audit = {
      type: string('owner'), actorUid: string(actor), coins: int(credit),
      status: string('approved'), active: flag(body.active),
    };
    if (existing) {
      verifyReplay(existing, audit);
      return { balance, active: enabled(account) };
    }
    if (!await db.read('users/' + target)) fail('العضو غير موجود.', 404);
    const next = amount(balance + credit, 0);
    await db.commit([
      db.write(path, account, {
        active: flag(body.active), balance: int(next),
      }, 'updatedAt'),
      db.write(eventDocument, null, audit, 'createdAt'),
    ]);
    return { balance: next, active: body.active };
  }

  requireActive(account);
  if (action === 'request-pack') {
    const pack = Object.hasOwn(PACKS, body.pack) && PACKS[body.pack];
    if (!pack) fail('باقة الوكالة غير موجودة.', 400);
    const request = { type: string('pack'), pack: string(body.pack), coins: int(pack.coins),
      priceHalalas: int(pack.priceHalalas) };
    if (existing) {
      verifyReplay(existing, request);
      return { balance };
    }
    await db.commit([db.write(eventDocument, null, {
      ...request, status: string('pending'),
    }, 'createdAt')]);
    return { balance };
  }

  if (action !== 'transfer') fail('نوع العملية غير معروف.', 404);
  const coins = amount(body.coins);
  if (typeof body.memberId !== 'string' || !body.memberId.trim() || body.memberId.length > 24) {
    fail('أدخل معرّف العضو.', 400);
  }
  const memberId = body.memberId.trim();
  const transfer = { type: string('transfer'), memberId: string(memberId),
    coins: int(coins), status: string('approved') };
  if (existing) {
    verifyReplay(existing, transfer);
    return { balance };
  }

  if (balance < coins) fail('رصيد الوكالة غير كافٍ.', 409);
  const recipient = uid(await resolveMember(memberId, db));
  if (recipient === target) fail('اختر عضواً آخر لتحويل الكوينز.', 400);
  if (!await db.read('users/' + recipient)) fail('العضو غير موجود.', 404);
  if (await db.read('accountBans/' + recipient)) fail('حساب العضو موقوف.', 403);
  const next = balance - coins;
  await db.commit([
    db.write(path, account, { balance: int(next) }, 'updatedAt'),
    db.write(eventDocument, null, { ...transfer, recipient: string(recipient) }, 'createdAt'),
    db.write('coinTopUpOrders/agency_' + target + '_' + id, null, {
      uid: string(recipient), coins: int(coins), priceHalalas: int(0),
      reference: string(''), status: string('approved'),
      purchaseMode: string('agencyTransfer'),
    }, 'createdAt'),
  ]);
  return { balance: next };
}
