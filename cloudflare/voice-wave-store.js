const day = 24 * 60 * 60 * 1000;
const daysByTerm = { daily: 1, weekly: 7, monthly: 30 };
const int = value => ({ integerValue: String(value) });

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

export async function handleVoiceWave(action, uid, input, db, now = Date.now()) {
  const id = input?.id;
  if (!Number.isInteger(id) || id < 1 || id > 255) {
    fail('رقم موجة الصوت غير صالح.', 400);
  }
  const member = encodeURIComponent(uid);
  const path = `voiceWavePurchases/${member}/waves/${id}`;
  const owned = await db.read(path);
  const previousExpiry = owned?.fields?.expiresAt?.timestampValue;
  const active = owned && (!previousExpiry || Date.parse(previousExpiry) > now);
  if (action === 'equip' || action === 'unequip') {
    if (action === 'equip' && !active) fail('اشترِ مدة صالحة لهذه الموجة أولاً.', 403);
    const equipPath = 'equippedVoiceWaves/' + member;
    const equipped = await db.read(equipPath);
    const current = Number(equipped?.fields?.id?.integerValue);
    if (action === 'equip' && (current !== id ||
        equipped?.fields?.expiresAt?.timestampValue !== previousExpiry)) {
      await db.commit([db.write(equipPath, equipped, {
        id: int(id),
        expiresAt: previousExpiry ? { timestampValue: previousExpiry } : { nullValue: null },
      })]);
    }
    if (action === 'unequip' && current === id) {
      await db.commit([db.remove(equipped)]);
    }
    return { owned: Boolean(active) };
  }
  if (action !== 'purchase') fail('إجراء موجة الصوت غير متاح.', 404);
  if (active) return { owned: true };
  if (id <= 200) fail('هذه الموجة لم تعد معروضة في المتجر.', 409);
  const term = input.term;
  if (typeof term !== 'string' || !Object.hasOwn(daysByTerm, term)) {
    fail('اختر مدة شراء الموجة.', 400);
  }
  const listing = await db.read('voiceWaveListings/' + id);
  const price = Number(listing?.fields?.[term + 'Price']?.integerValue);
  if (listing?.fields?.visible?.booleanValue === false ||
      !Number.isSafeInteger(price) || price < 0 || price > 1000000000) {
    fail('الموجة غير متاحة للشراء حاليًا.', 409);
  }
  if (input.price !== price) fail('تغيّر السعر. افتح الموجة مجددًا للتأكيد.', 409);

  const expiresAt = new Date(now + daysByTerm[term] * day).toISOString();
  const writes = [db.write(path, owned, {
    price: int(price),
    term: { stringValue: term },
    expiresAt: { timestampValue: expiresAt },
  }, 'purchasedAt')];
  if (price > 0) {
    const walletPath = 'wallets/' + member;
    const wallet = await db.read(walletPath);
    const delta = Number(wallet?.fields?.spaceCoinDelta?.integerValue ?? 0);
    const credits = await db.freeCoinCredits(uid);
    if (!Number.isSafeInteger(delta) || !Number.isSafeInteger(credits)) {
      fail('تعذّر التحقق من رصيد الكونز.', 503);
    }
    if (Math.min(Number.MAX_SAFE_INTEGER, credits + delta) < price) {
      fail('رصيد الكونز لا يكفي لشراء الموجة.', 400);
    }
    writes.push(
      db.write(walletPath, wallet, { spaceCoinDelta: int(delta - price) }),
      db.write('walletLedger/voice-wave-' + crypto.randomUUID(), null, {
        uid: { stringValue: uid },
        action: { stringValue: 'voiceWavePurchase' },
        coins: int(price),
        waveId: int(id),
        term: { stringValue: term },
      }, 'createdAt'),
    );
  }
  await db.commit(writes);
  return { owned: true };
}
