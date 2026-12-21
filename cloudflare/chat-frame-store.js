const int = value => ({ integerValue: String(value) });

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

export async function purchaseChatFrame(uid, input, db) {
  const { id, price: expected } = input ?? {};
  if (!Number.isInteger(id) || id < 1 || id > 30 ||
      !Number.isSafeInteger(expected) || expected < 0 || expected > 1000000000) {
    fail('الإطار أو السعر غير صالح.', 400);
  }

  const member = encodeURIComponent(uid);
  const path = `chatFramePurchases/${member}/frames/${id}`;
  if (await db.read(path)) return { owned: true };

  const fields = (await db.read(`chatFrameListings/${id}`))?.fields;
  const price = Number(fields?.price?.integerValue ?? 0);
  if (fields?.visible?.booleanValue !== true || fields.placement?.stringValue !== 'store' ||
      !Number.isSafeInteger(price) || price < 0 || price > 1000000000) {
    fail('الإطار غير متاح في المتجر حاليًا.', 409);
  }
  if (expected !== price) fail('تغيّر السعر. راجع سعر الإطار ثم حاول مجددًا.', 409);

  const writes = [db.write(path, null, { id: int(id), price: int(price) }, 'purchasedAt')];
  if (price > 0) {
    const walletPath = `wallets/${member}`;
    const wallet = await db.read(walletPath);
    const delta = Number(wallet?.fields?.spaceCoinDelta?.integerValue ?? 0);
    const credits = await db.freeCoinCredits(uid);
    if (!Number.isSafeInteger(delta) || !Number.isSafeInteger(credits) ||
        !Number.isSafeInteger(delta - price)) {
      fail('تعذّر التحقق من رصيد الكونز.', 503);
    }
    if (credits + delta < price) fail('رصيد الكونز لا يكفي لشراء الإطار.', 400);
    writes.push(
      db.write(walletPath, wallet, { spaceCoinDelta: int(delta - price) }),
      db.write(`walletLedger/chat-frame-${crypto.randomUUID()}`, null, {
        uid: { stringValue: uid },
        action: { stringValue: 'chatFramePurchase' },
        coins: int(price),
        frameId: int(id),
      }, 'createdAt'),
    );
  }
  await db.commit(writes);
  return { owned: true };
}
