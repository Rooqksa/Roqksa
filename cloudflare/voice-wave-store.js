const int = value => ({ integerValue: String(value) });

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

export async function handleVoiceWave(action, uid, input, db) {
  const id = input?.id;
  if (!Number.isInteger(id) || id < 1 || id > 250) {
    fail('رقم موجة الصوت غير صالح.', 400);
  }
  const member = encodeURIComponent(uid);
  const path = `voiceWavePurchases/${member}/waves/${id}`;
  const owned = await db.read(path);
  if (action === 'equip' || action === 'unequip') {
    if (!owned) fail('امتلك هذه الموجة أولاً.', 403);
    const equipPath = 'equippedVoiceWaves/' + member;
    const equipped = await db.read(equipPath);
    const current = Number(equipped?.fields?.id?.integerValue);
    if (action === 'equip' && current !== id) {
      await db.commit([db.write(equipPath, equipped, { id: int(id) })]);
    }
    if (action === 'unequip' && current === id) {
      await db.commit([db.remove(equipped)]);
    }
    return { owned: true };
  }
  if (action !== 'purchase') fail('إجراء موجة الصوت غير متاح.', 404);
  if (owned) return { owned: true };
  if (id <= 200) fail('هذه الموجة لم تعد معروضة في المتجر.', 409);
  const listing = await db.read('voiceWaveListings/' + id);
  const defaultPrice = (id - 200) * 5000;
  const price = Number(listing?.fields?.price?.integerValue ?? defaultPrice);
  if (listing?.fields?.visible?.booleanValue === false ||
      !Number.isSafeInteger(price) || price < 0 || price > 1000000000) {
    fail('الموجة غير متاحة للشراء حاليًا.', 409);
  }
  if (input.price !== price) fail('تغيّر السعر. افتح الموجة مجددًا للتأكيد.', 409);

  const writes = [db.write(path, null, { price: int(price) }, 'purchasedAt')];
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
      }, 'createdAt'),
    );
  }
  await db.commit(writes);
  return { owned: true };
}
