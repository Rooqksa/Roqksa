const maximum = BigInt(Number.MAX_SAFE_INTEGER);

export function wheelReserveState(sql) {
  const row = sql.exec('SELECT balance FROM wheel_reserve WHERE singleton = 1').toArray()[0];
  const change = sql.exec('SELECT revision, changed_at FROM wheel_reserve_edits ORDER BY revision DESC LIMIT 1').toArray()[0];
  const balance = BigInt(row?.balance ?? '0');
  return {
    balance: String(balance > 0n ? balance : 0n),
    revision: change?.revision ?? 0,
    updatedAt: change?.changed_at ?? null,
  };
}

export function changeWheelReserve(storage, actor, amount, revision, now = Date.now()) {
  if (typeof actor !== 'string' || !actor || actor.length > 128 ||
      typeof amount !== 'string' || !/^(0|[1-9][0-9]{0,15})$/.test(amount) ||
      BigInt(amount) > maximum || !Number.isSafeInteger(revision) || revision < 0) {
    return Response.json({ error: 'أدخل احتياطيًا صحيحًا من 0 إلى 9007199254740991.' }, { status: 400 });
  }

  return storage.transactionSync(() => {
    const { sql } = storage;
    const current = wheelReserveState(sql);
    if (revision !== current.revision) {
      return Response.json({ error: 'تغيّر إعداد الاحتياطي. حدّث القيمة قبل إعادة الحفظ.' }, { status: 409 });
    }
    const previous = sql.exec('SELECT balance FROM wheel_reserve WHERE singleton = 1').toArray()[0];
    sql.exec('INSERT OR REPLACE INTO wheel_reserve VALUES (1, ?)', amount);
    sql.exec('INSERT INTO wheel_reserve_edits VALUES (?, ?, ?, ?, ?)',
      revision + 1, previous?.balance ?? '0', amount, actor, now);
    return Response.json(wheelReserveState(sql));
  });
}

export async function ownerWheelReserve(action, actor, ownerUid, service, input) {
  if (!ownerUid || actor?.sub !== ownerUid || actor.roqksaOwner !== true) {
    return Response.json({ error: 'إدارة احتياطي العجلة مخصصة لمالك التطبيق.' }, { status: 403 });
  }
  if (!service) {
    return Response.json({ error: 'خادم احتياطي العجلة غير جاهز.' }, { status: 503 });
  }
  if (action === 'state') return Response.json(await service.state());
  const result = await service.set(actor.sub, input?.amount, input?.revision);
  return Response.json(result.data, { status: result.status });
}
