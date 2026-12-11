import { spendWalletCoins } from './tribe-markets.js';

const storeIds = [3, 4, 7, 9, 10];
const integer = value => ({integerValue: String(value)});
const string = value => ({stringValue: value});
const validKey = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const validPrice = value => Number.isSafeInteger(value) && value >= 0 && value <= 1_000_000_000;

function requireCondition(condition, message, status) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

export async function handleCastleSkin(action, uid, input, db, isOwner) {
  const id = input?.id;
  requireCondition(storeIds.includes(id), 'هذه الزينة غير متاحة في المتجر.', 400);
  const listingPath = 'castleSkinListings/' + id;

  if (action === 'configure') {
    requireCondition(isOwner, 'هذه الصلاحية للمالك فقط.', 403);
    const {visible, price} = input;
    requireCondition(typeof visible === 'boolean' && validPrice(price),
      'أدخل سعرًا صالحًا بالكونز.', 400);
    const previous = await db.read(listingPath);
    await db.commit([db.write(listingPath, previous, {
      visible: {booleanValue: visible}, price: integer(price),
    })]);
    return {ok: true};
  }

  const purchasePath = 'castleSkinPurchases/' + encodeURIComponent(uid) + '/skins/' + id;
  const purchase = await db.read(purchasePath);
  if (action === 'purchase') {
    if (purchase) return {ok: true};

    const listing = await db.read(listingPath);
    const price = Number(listing?.fields?.price?.integerValue);
    requireCondition(listing?.fields?.visible?.booleanValue === true && validPrice(price),
      'هذه الزينة غير متاحة للشراء حاليًا.', 409);
    requireCondition(input.price === price, 'تغيّر السعر. راجعه قبل الشراء.', 409);

    const writes = [db.write(purchasePath, null, {price: integer(price)}, 'purchasedAt')];
    if (price > 0) {
      writes.push(
        await spendWalletCoins(db, uid, price),
        db.write('walletLedger/castle-skin-' + crypto.randomUUID(), null, {
          uid: string(uid), action: string('castleSkinPurchase'), coins: integer(price),
          skinId: integer(id),
        }, 'createdAt'),
      );
    }
    await db.commit(writes);
    return {ok: true};
  }

  requireCondition(action === 'equip' || action === 'unequip', 'الإجراء غير متاح.', 404);
  requireCondition(purchase, 'امتلك الزينة أولًا.', 403);
  const tribeId = input.tribeId;
  requireCondition(validKey(tribeId), 'معرّف القلعة غير صالح.', 400);
  const [membership, tribe] = await Promise.all([
    db.read('tribeMemberships/' + encodeURIComponent(uid)),
    db.read('tribes/' + tribeId),
  ]);
  requireCondition(membership?.fields?.tribeId?.stringValue === tribeId &&
    tribe?.fields?.leaderUid?.stringValue === uid, 'تركيب الزينة لقائد القلعة.', 403);

  const castlePath = 'worldCastles/' + tribeId;
  const castle = await db.read(castlePath);
  requireCondition(castle, 'أظهر قلعتك على خريطة العالم أولًا.', 409);
  const current = Number(castle.fields?.skin?.integerValue ?? 0);
  const next = action === 'equip' ? id : 0;
  if (action === 'unequip' && current !== id) return {ok: true};
  if (current !== next) {
    await db.commit([db.write(castlePath, castle, {skin: integer(next)})]);
  }
  return {ok: true};
}
