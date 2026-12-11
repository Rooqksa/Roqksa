const resources = ['food', 'wood', 'stone'];
const limit = 1_000_000_000;
const validId = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const integer = value => ({integerValue: String(value)});
const string = value => ({stringValue: value});
const map = value => ({mapValue: {fields: Object.fromEntries(
  Object.entries(value).map(([key, amount]) => [key, integer(amount)]),
)}});
const configPath = 'appConfig/tribeMarkets';
const capacityPath = 'tribeMarketCapacity/lock';
export const defaultMarketLimit = 5;
export const marketRentalDays = 30;
const maxQueryLimit = 2147483647;
const getText = (doc, key) => doc?.fields?.[key]?.stringValue;
const getNumber = (doc, key) => Number(doc?.fields?.[key]?.integerValue);
const amountMap = (doc, key) => Object.fromEntries(resources.map(resource =>
  [resource, Number(doc?.fields?.[key]?.mapValue?.fields?.[resource]?.integerValue ?? 0)]));
const validAmount = (value, min = 0, max = limit) =>
  Number.isSafeInteger(value) && value >= min && value <= max;

function fail(message, status) {
  throw Object.assign(new Error(message), {status});
}

function inputs(input) {
  if (!input || !resources.every(key => validAmount(input[key]))) {
    fail('أدخل كمية أو سعرًا صالحًا لكل مورد.', 400);
  }
  return Object.fromEntries(resources.map(key => [key, input[key]]));
}

function marketLimit(config) {
  const configured = getNumber(config, 'maxMarkets');
  return validAmount(configured, 1, maxQueryLimit) ? configured : defaultMarketLimit;
}

function marketIsLive(doc, now) {
  return Date.parse(doc?.fields?.endsAt?.timestampValue ?? '') > now;
}

async function balance(db, uid) {
  const path = 'wallets/' + uid;
  const doc = await db.read(path);
  const delta = Number(doc?.fields?.spaceCoinDelta?.integerValue ?? 0);
  if (!Number.isSafeInteger(delta)) fail('تعذر التحقق من رصيد الكونز.', 503);
  return {path, doc, delta};
}

export async function spendWalletCoins(db, uid, price) {
  const buyer = await balance(db, uid);
  const credits = await db.freeCoinCredits(uid);
  if (!Number.isSafeInteger(credits) || !Number.isSafeInteger(buyer.delta - price)) {
    fail('تعذر التحقق من رصيد الكونز.', 503);
  }
  if (Math.min(Number.MAX_SAFE_INTEGER, credits + buyer.delta) < price) {
    fail('رصيد الكونز في محفظتك غير كافٍ.', 409);
  }
  return db.write(buyer.path, buyer.doc, {spaceCoinDelta: integer(buyer.delta - price)});
}

export async function handleTribeMarket(action, uid, input, db, isOwner, now = Date.now()) {
  if (!validId(uid)) fail('معرّف الحساب غير صالح.', 400);
  if (!['configure', 'grant', 'rent', 'prices', 'buy'].includes(action)) {
    fail('الإجراء غير متاح.', 404);
  }
  if (['configure', 'grant'].includes(action) && !isOwner) {
    fail('هذه الصلاحية للمالك فقط.', 403);
  }
  if (action === 'configure') {
    const {enabled, price} = input ?? {};
    if (typeof enabled !== 'boolean' || !validAmount(price)) {
      fail('تحقق من سعر الإيجار ومدته.', 400);
    }
    const config = await db.read(configPath);
    const maxMarkets = input.maxMarkets ?? marketLimit(config);
    if (!validAmount(maxMarkets, 1, maxQueryLimit)) {
      fail('أدخل عددًا صالحًا للأسواق المتاحة للإيجار.', 400);
    }
    await db.commit([db.write(configPath, config, {
      enabled: {booleanValue: enabled}, price: integer(price), days: integer(marketRentalDays),
      maxMarkets: integer(maxMarkets),
    })]);
    return {ok: true};
  }

  const id = input?.id;
  if (!validId(id)) fail('معرّف القلعة غير صالح.', 400);
  const marketPath = 'tribeMarkets/' + id;
  const market = await db.read(marketPath);
  const live = marketIsLive(market, now);
  const seller = getText(market, 'sellerUid');

  if (action === 'rent') {
    const membership = await db.read('tribeMemberships/' + uid);
    const tribe = await db.read('tribes/' + id);
    if (getText(membership, 'tribeId') !== id || getText(tribe, 'leaderUid') !== uid) {
      fail('قائد القلعة هو من يستأجر السوق بجانبها.', 403);
    }
    if (live) {
      if (seller === uid) return {ok: true};
      fail('السوق مستأجر حاليًا.', 409);
    }
    if (!await db.read('worldCastles/' + id) || !await db.read('tribes/' + id + '/game/city')) {
      fail('أسّس قلعتك وأظهرها على خريطة العالم أولًا.', 409);
    }
    const config = await db.read(configPath);
    const price = getNumber(config, 'price');
    if (config?.fields?.enabled?.booleanValue !== true ||
        !validAmount(price)) {
      fail('التأجير غير متاح حاليًا.', 409);
    }
    if (input.price !== price || input.days !== marketRentalDays) fail('تغيّرت شروط الإيجار. راجعها أولًا.', 409);
    const maxMarkets = marketLimit(config);
    const capacity = await db.read(capacityPath);
    if (await db.countActiveTribeMarkets(now, maxMarkets) >= maxMarkets) {
      fail('كل الأسواق المتاحة مستأجرة حاليًا. جرّب بعد انتهاء أحد العقود.', 409);
    }
    const leaseId = crypto.randomUUID();
    const writes = [
      // All leases update the same document to serialize requests for the last spot.
      db.write(capacityPath, capacity, {lastLeaseId: string(leaseId)}),
      db.write(marketPath, market, {
        sellerUid: string(uid), leaseId: string(leaseId),
        endsAt: {timestampValue: new Date(now + marketRentalDays * 86400000).toISOString()},
        stock: map({food: 0, wood: 0, stone: 0}), prices: map({food: 0, wood: 0, stone: 0}),
      }),
    ];
    if (price) writes.push(
      await spendWalletCoins(db, uid, price),
      db.write('walletLedger/market-rent-' + leaseId, null, {
        uid: string(uid), action: string('tribeMarketRent'), coins: integer(price),
      }, 'createdAt'),
    );
    await db.commit(writes);
    return {ok: true};
  }

  const requestKey = input?.requestId;
  const hasReceipt = ['buy', 'grant'].includes(action);
  if (hasReceipt && !validId(requestKey)) fail('معرّف العملية غير صالح.', 400);
  const receiptPath = 'tribeMarketReceipts/' + uid + '/requests/' + requestKey;
  const fingerprint = JSON.stringify([action, id, input.leaseId, input.resource,
    input.quantity, input.unitPrice, ...resources.map(key => input.values?.[key])]);
  if (hasReceipt) {
    const receipt = await db.read(receiptPath);
    if (receipt) {
      if (getText(receipt, 'fingerprint') !== fingerprint) fail('أعد فتح طلب العملية.', 409);
      return {ok: true};
    }
  }
  if (!live || input.leaseId !== getText(market, 'leaseId')) {
    fail('انتهى عقد السوق أو تغيّر. أعد فتح السوق.', 409);
  }
  const stock = amountMap(market, 'stock');
  const prices = amountMap(market, 'prices');

  if (action === 'prices') {
    if (seller !== uid) fail('المستأجر هو من يحدد الأسعار.', 403);
    await db.commit([db.write(marketPath, market, {prices: map(inputs(input.values))})]);
    return {ok: true};
  }

  const receipt = db.write(receiptPath, null, {fingerprint: string(fingerprint)}, 'createdAt');
  if (action === 'grant') {
    const grant = inputs(input.values);
    const updated = Object.fromEntries(resources.map(key => [key, stock[key] + grant[key]]));
    if (!resources.some(key => grant[key] > 0) || !resources.every(key => validAmount(updated[key]))) {
      fail('تحقق من كميات الموارد الممنوحة.', 400);
    }
    await db.commit([db.write(marketPath, market, {stock: map(updated)}), receipt]);
    return {ok: true};
  }

  const {resource, quantity, unitPrice} = input;
  if (!resources.includes(resource) || !validAmount(quantity, 1) || !validId(seller)) {
    fail('المورد أو الكمية غير صالحين.', 400);
  }
  if (!validAmount(prices[resource], 1) || prices[resource] !== unitPrice) {
    fail('تغيّر السعر أو توقف البيع. راجع السعر الحالي.', 409);
  }
  const total = quantity * unitPrice;
  if (!validAmount(total, 1) || stock[resource] < quantity) {
    fail('الكمية غير متوفرة أو قيمة الطلب تتجاوز الحد.', 409);
  }
  const membership = await db.read('tribeMemberships/' + uid);
  const buyerTribe = getText(membership, 'tribeId');
  if (!validId(buyerTribe)) fail('تحتاج إلى قلعة لاستلام الموارد.', 403);
  if (seller === uid || buyerTribe === id) fail('اشترِ الموارد من سوق قلعة أخرى.', 403);
  const cityPath = 'tribes/' + buyerTribe + '/game/city';
  const city = await db.read(cityPath);
  const cityStock = amountMap(city, 'stock');
  const warehouse = Number(city?.fields?.levels?.mapValue?.fields?.warehouse?.integerValue);
  if (!city || !validAmount(warehouse, 1) || cityStock[resource] + quantity > warehouse * 750) {
    fail('أسّس قلعتك وتحقق من سعة مخزونها.', 409);
  }
  const debit = await spendWalletCoins(db, uid, total);
  const credit = await balance(db, seller);
  if (!Number.isSafeInteger(credit.delta + total)) fail('تعذر إضافة رصيد البائع.', 409);
  await db.commit([
    debit,
    db.write(credit.path, credit.doc, {spaceCoinDelta: integer(credit.delta + total)}),
    db.write(cityPath, city, {stock: map({...cityStock, [resource]: cityStock[resource] + quantity})}),
    db.write(marketPath, market, {stock: map({...stock, [resource]: stock[resource] - quantity})}),
    db.write('walletLedger/market-sale-' + crypto.randomUUID(), null, {
      uid: string(uid), sellerUid: string(seller), action: string('tribeMarketPurchase'),
      coins: integer(total), tribeId: string(id), resource: string(resource), quantity: integer(quantity),
    }, 'createdAt'),
    receipt,
  ]);
  return {ok: true};
}
