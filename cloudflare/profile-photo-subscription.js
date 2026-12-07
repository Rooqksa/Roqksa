const term = 30 * 24 * 60 * 60 * 1000;
const integer = (value) => ({ integerValue: String(value) });

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

export async function activateProfilePhotoSubscription(uid, input, db, now = Date.now()) {
  const member = encodeURIComponent(uid);
  const subscriptionPath = 'profilePhotoSubscriptions/' + member;
  const walletPath = 'wallets/' + member;
  const config = await db.read('appConfig/profilePhotos');
  if (config?.fields?.mode?.stringValue !== 'subscription') {
    fail('الصور المتحركة مجانية حاليًا.', 409);
  }
  const price = Number(config.fields?.price?.integerValue);
  if (!Number.isSafeInteger(price) || price < 1 || price > 1000000000) {
    fail('سعر الاشتراك غير متاح حاليًا.', 503);
  }
  if (input?.price !== price) fail('تغيّر السعر. راجع السعر قبل الاشتراك.', 409);

  const previous = await db.read(subscriptionPath);
  const activeUntil = previous?.fields?.expiresAt?.timestampValue;
  if (activeUntil && Date.parse(activeUntil) > now) {
    return { expiresAt: activeUntil };
  }

  const wallet = await db.read(walletPath);
  const delta = Number(wallet?.fields?.spaceCoinDelta?.integerValue ?? 0);
  const credits = await db.freeCoinCredits(uid);
  if (!Number.isSafeInteger(delta) || !Number.isSafeInteger(credits)) {
    fail('تعذّر التحقق من رصيد الكونز.', 503);
  }
  if (Math.min(Number.MAX_SAFE_INTEGER, credits + delta) < price) {
    fail('رصيد الكونز لا يكفي للاشتراك.', 400);
  }

  const expiresAt = new Date(now + term).toISOString();
  await db.commit([
    db.write(walletPath, wallet, { spaceCoinDelta: integer(delta - price) }),
    db.write(subscriptionPath, previous, { expiresAt: { timestampValue: expiresAt } }),
    db.write('walletLedger/profile-photo-' + crypto.randomUUID(), null, {
      uid: { stringValue: uid },
      action: { stringValue: 'profilePhotoSubscription' },
      coins: integer(price),
    }, 'createdAt'),
  ]);
  return { expiresAt };
}
