const string = value => ({ stringValue: value });
const int = value => ({ integerValue: String(value) });

function fail(message, status) {
  throw Object.assign(new Error(message), { status });
}

// Canonical premium aliases share one namespace across Arabic and Latin IDs.
export function normalizePremiumId(value) {
  if (typeof value !== "string") fail("الأيدي غير صالح.", 400);
  const alias = value.normalize("NFKC").trim()
    .replace(/[\u0660-\u0669]/g, c => String(c.charCodeAt(0)-0x660))
    .replace(/[\u06f0-\u06f9]/g, c => String(c.charCodeAt(0)-0x6f0));
  if (!/^[A-Za-z0-9\u0621-\u063a\u0641-\u064a]{1,24}$/u.test(alias) ||
      /^[1-9][0-9]{7}$/.test(alias))
    fail("الأيدي غير صالح أو محجوز للأيديات الأساسية.", 400);
  return { display: alias, key: alias.toLowerCase() };
}

const premiumIdStyles = new Set([
  'ember', 'gold', 'ocean', 'emerald', 'ruby', 'sapphire', 'diamond', 'violet',
  'pink', 'sunset', 'mint', 'silver', 'roseGold', 'pearl', 'lavender',
  'copper', 'lime', 'midnight', 'coral', 'northernLights',
]);

export function normalizePremiumStyle(value = 'ember') {
  if (typeof value !== 'string' ||
      (!premiumIdStyles.has(value) && !/^#[0-9a-f]{6}$/i.test(value))) {
    fail('اختر لون آيدي صالحًا.', 400);
  }
  return value.startsWith('#') ? value.toUpperCase() : value;
}

function priceOf(value) {
  if (!Number.isSafeInteger(value) || value < 0 || value > 1000000000) {
    fail('اكتب سعرًا صحيحًا من صفر إلى مليار كونز.', 400);
  }
  return value;
}

export async function handlePremiumIdStore(action, uid, input, db, isOwner) {
  if (!['list', 'unlist', 'purchase', 'set-style'].includes(action)) {
    fail('الإجراء غير متاح.', 404);
  }
  if (action !== 'purchase' && !isOwner) {
    fail('هذه الصلاحية للمالك فقط.', 403);
  }
  if (action === 'set-style') {
    const targetUid = input?.targetUid;
    if (typeof targetUid !== 'string' || targetUid.length < 1 ||
        targetUid.length > 128 || !/^[A-Za-z0-9_-]+$/.test(targetUid)) {
      fail('معرف العضو غير صالح.', 400);
    }
    const style = normalizePremiumStyle(input.style);
    const path = 'memberAliases/' + targetUid;
    const current = await db.read(path);
    if (!current || current.fields?.displayId?.stringValue !== input.premiumId) {
      fail('تغيّر الآيدي المميز. أعد فتح العضو.', 409);
    }
    await db.commit([db.write(path, current, { style: string(style) })]);
    return { ok: true };
  }
  const alias = normalizePremiumId(input?.premiumId);
  if (/^[0-9]{8}$/.test(alias.key)) {
    fail('الأرقام المكوّنة من ثماني خانات مخصصة للأيديات الأساسية.', 400);
  }
  const listingPath = 'premiumIdListings/' + alias.key;
  const registryPath = 'premiumMemberIds/' + alias.key;
  const assetPath = 'premiumAssets/' + alias.key;
  const listing = await db.read(listingPath);

  if (action === 'unlist') {
    if (listing) await db.commit([db.remove(listing)]);
    return { ok: true };
  }

  const price = priceOf(input?.price);
  const registry = await db.read(registryPath);
  if (action === 'list') {
    const image = input.badgeImage ?? '';
    if (typeof image !== 'string' || image.length > 87384 || (image && (!/^iVBORw0KGgo[A-Za-z0-9+/]*={0,2}$/.test(image) || image.length % 4 !== 0 || typeof input.badge !== 'string' || !input.badge.trim()))) fail('صورة الشارة غير صالحة.', 400);
    if (registry || await db.read(assetPath)) {
      fail('الآيدي مملوك لعضو بالفعل.', 409);
    }
    await db.commit([
      db.write(listingPath, listing, {
        displayId: string(alias.display),
        price: int(price),
        priceSar: int(priceOf(input.priceSar ?? 0)),
        rewardCoins: int(priceOf(input.rewardCoins ?? 0)),
        rewardVip: int(priceOf(input.rewardVip ?? 0)),
        badge: string(typeof input.badge === 'string' ? input.badge.trim().slice(0, 60) : ''),
        badgeImage: string(image),
        style: string(normalizePremiumStyle(input.style ?? listing?.fields?.style?.stringValue)),
      }, 'updatedAt'),
    ]);
    return { ok: true };
  }

  const member = encodeURIComponent(uid);
  const aliasPath = 'memberAliases/' + member;
  const current = await db.read(aliasPath);
  if (current?.fields?.normalizedId?.stringValue === alias.key &&
      registry?.fields?.ownerUid?.stringValue === uid &&
      registry.fields.acquisition?.stringValue === 'storePurchase') {
    return { ok: true, displayId: registry.fields.displayId.stringValue };
  }
  if (current) fail('لديك آيدي مميز بالفعل.', 409);
  if (!listing || registry || await db.read(assetPath)) {
    fail('الآيدي غير متاح للشراء الآن.', 409);
  }
  if (Number(listing.fields?.price?.integerValue ?? -1) !== price) {
    fail('تغيّر سعر الآيدي. راجع السعر الجديد قبل الشراء.', 409);
  }
  const priceSar = Number(listing.fields.priceSar?.integerValue ?? 0);
  const rewardCoins = Number(listing.fields.rewardCoins?.integerValue ?? 0);
  const rewardVip = Number(listing.fields.rewardVip?.integerValue ?? 0);
  const badge = listing.fields.badge?.stringValue ?? '';
  const badgeImage = listing.fields.badgeImage?.stringValue ?? '';
  if (priceSar > 0 && price === 0) fail('الدفع بالريال غير متاح حاليًا.', 409);
  if (priceSar !== (input.priceSar ?? 0) || rewardCoins !== (input.rewardCoins ?? 0) || rewardVip !== (input.rewardVip ?? 0) || badge !== (input.badge ?? '') || badgeImage !== (input.badgeImage ?? '')) fail('تغيّر العرض. أعد فتحه.', 409);
  const profilePath = 'publicProfiles/' + member;
  const profile = await db.read(profilePath);
  if (!profile) {
    fail('أكمل ملف حسابك أولاً.', 409);
  }

  const displayId = listing.fields.displayId.stringValue;
  const ownership = {
    type: string('premiumId'),
    ownerUid: string(uid),
    displayId: string(displayId),
    normalizedId: string(alias.key),
    acquisition: string('storePurchase'),
    resaleEligible: { booleanValue: true },
  };
  const writes = [
    db.remove(listing),
    db.write(registryPath, null, ownership),
    db.write(assetPath, null, ownership, 'purchasedAt'),
    db.write(aliasPath, null, {
      displayId: string(displayId),
      normalizedId: string(alias.key),
      style: string(normalizePremiumStyle(listing.fields.style?.stringValue)),
    }),
  ];

  if (price > 0 || rewardCoins > 0) {
    const walletPath = 'wallets/' + member;
    const wallet = await db.read(walletPath);
    const delta = Number(wallet?.fields?.spaceCoinDelta?.integerValue ?? 0);
    const credits = await db.freeCoinCredits(uid);
    if (!Number.isSafeInteger(delta) || !Number.isSafeInteger(credits) ||
        !Number.isSafeInteger(delta - price + rewardCoins)) {
      fail('تعذر التحقق من رصيد الكونز.', 503);
    }
    if (credits + delta < price) fail('رصيد الكونز لا يكفي لشراء الآيدي.', 409);
    writes.push(db.write(walletPath, wallet, { spaceCoinDelta: int(delta - price + rewardCoins) }));
  }
  if (rewardVip > 0) {
    const progressPath = 'vipChargingProgress/' + member;
    const progress = await db.read(progressPath);
    const config = await db.read('appConfig/vipCharging');
    const total = Number(progress?.fields?.total?.integerValue ?? 0) + rewardVip;
    if (!Number.isSafeInteger(total)) fail('تعذر احتساب نقاط VIP.', 503);
    const thresholds = config?.fields?.thresholds?.arrayValue?.values ?? [];
    const level = thresholds.filter(t => total >= Number(t.integerValue)).length;
    writes.push(db.write(progressPath, progress, { total: int(total) }));
    if (level > Number(profile.fields?.chargeVipLevel?.integerValue ?? 0)) writes.push(db.write(profilePath, profile, { chargeVipLevel: int(Math.min(level, 17)) }));
  }
  if (badge) writes.push(db.write('profileBadges/' + member + '/awards/premium-id-' + alias.key, null, { title: string(badge), icon: string('⭐'), ...(badgeImage ? { iconBytes: { bytesValue: badgeImage } } : {}) }, 'awardedAt'));
  writes.push(db.write('walletLedger/premium-id-' + alias.key, null, {
    uid: string(uid),
    action: string('premiumIdPurchase'),
    coins: int(price),
    rewardCoins: int(rewardCoins),
    rewardVip: int(rewardVip),
    normalizedId: string(alias.key),
  }, 'createdAt'));

  await db.commit(writes);
  return { ok: true, displayId };
}
