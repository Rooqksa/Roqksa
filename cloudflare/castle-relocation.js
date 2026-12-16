import tiles from '../assets/tribes/castle-relocation-tiles.json' with { type: 'json' };

const validKey = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const field = (doc, name) => doc?.fields?.[name];
const string = stringValue => ({stringValue});
const integer = value => ({integerValue: String(value)});

function check(condition, message, status) {
  if (!condition) throw Object.assign(new Error(message), {status});
}

export async function relocateCastle(uid, input, db, now = Date.now(), options = {}) {
  const {tribeId, tile, expectedTile} = input ?? {};
  check(validKey(uid) && validKey(tribeId) && tiles.includes(tile),
    'اختر أرضًا صالحة لنقل القلعة.', 400);

  const markerPath = 'worldCastles/' + tribeId;
  const destinationPath = 'castleRelocationTiles/' + tile;
  const [tribe, membership, marker, destination, mission] = await Promise.all([
    db.read('tribes/' + tribeId),
    db.read('tribeMemberships/' + uid),
    db.read(markerPath),
    db.read(destinationPath),
    db.read('tribes/' + tribeId + '/game/mission'),
  ]);
  check(marker && field(tribe, 'leaderUid')?.stringValue === uid &&
    field(membership, 'tribeId')?.stringValue === tribeId,
  'نقل القلعة متاح لقائد القبيلة بعد تسجيلها على الخريطة.', 403);
  const previous = field(marker, 'relocationTile')?.stringValue ?? '';
  if (previous === tile) return {ok: true};
  check(previous === expectedTile && !destination, 'الموقع تغيّر أو أصبحت الأرض مشغولة.', 409);

  const active = doc => Date.parse(field(doc, 'sentAt')?.timestampValue ?? '') > now - 90000;
  check(field(mission, 'state')?.stringValue !== 'marching' || !active(mission),
    'انتظر انتهاء مسيرة القلعة قبل النقل.', 409);
  const [incoming, receipts, oldReservation] = await Promise.all([
    db.auditQuery('', {
      from: [{collectionId: 'worldMarches'}],
      where: {fieldFilter: {field: {fieldPath: 'target'}, op: 'EQUAL', value: string(tribeId)}},
    }),
    db.auditQuery('tribes/' + tribeId, {
      from: [{collectionId: 'castlePackReceipts'}],
      where: {fieldFilter: {field: {fieldPath: 'city'}, op: 'EQUAL', value: string('city')}},
    }),
    previous ? db.read('castleRelocationTiles/' + previous) : null,
  ]);
  check(!incoming.some(active), 'هناك مسيرة متجهة إلى قلعتك. انتظر حتى تنتهي.', 409);

  const received = receipts.reduce((sum, receipt) =>
    sum + JSON.parse(field(receipt, 'payload').stringValue).exactTp, 0);
  const spent = Number(field(marker, 'relocationSpent')?.integerValue ?? 0);
  check(Number.isSafeInteger(received) && Number.isSafeInteger(spent) && spent >= 0 &&
    received + (options.additionalCredit ?? 0) > spent, 'لا توجد بطاقة نقل محدد في مخزون قلعتك.', 409);
  const writes = [
    ...options.writes ?? [],
    db.write(destinationPath, null, {tribeId: string(tribeId)}),
    db.write(markerPath, marker, {relocationTile: string(tile), relocationSpent: integer(spent + 1)}),
  ];
  if (field(oldReservation, 'tribeId')?.stringValue === tribeId) {
    writes.push(db.remove(oldReservation));
  }
  await db.commit(writes);
  return {ok: true};
}
