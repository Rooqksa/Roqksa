const str = value => ({stringValue: value});
const int = value => ({integerValue: String(value)});
const readInt = field => Number(field?.integerValue ?? 0);
const keyOf = kind => kind === 'gold' || kind === 'red' ? kind : null;

export async function awardRoyalConvoy(db, raid) {
  const receipt = 'royalConvoyAwards/' + raid.id;
  if (await db.read(receipt)) return;
  const {tribe, uid: fighter} = raid.winner;
  const tribeDoc = await db.read('tribes/' + tribe);
  const uid = tribeDoc?.fields?.leaderUid?.stringValue || fighter;
  const paths = {
    stock: 'tribes/' + tribe + '/game/city',
    wallet: 'wallets/' + uid,
    armor: 'kingArmor/' + uid,
  };
  const totals = new Map();
  const custom = [];
  for (const {kind, quantity, label} of raid.prizes) {
    if (kind === 'custom') custom.push({label, quantity});
    else totals.set(kind, (totals.get(kind) ?? 0) + quantity);
  }
  const writes = [];
  const resources = ['food','wood','stone'].filter(key => totals.has(key));
  if (resources.length) {
    const city = await db.read(paths.stock);
    if (!city) throw new Error('Winning castle cannot be credited');
    const fields = {...city.fields.stock?.mapValue?.fields};
    for (const key of resources) fields[key] = int(readInt(fields[key]) + totals.get(key));
    writes.push(db.write(paths.stock, city, {stock: {mapValue: {fields}}}));
  }
  if (totals.has('coins')) {
    const wallet = await db.read(paths.wallet);
    writes.push(db.write(paths.wallet, wallet, {
      spaceCoinDelta: int(readInt(wallet?.fields?.spaceCoinDelta) + totals.get('coins')),
    }));
  }
  if ([...totals.keys()].some(keyOf)) {
    const armor = await db.read(paths.armor);
    const current = JSON.parse(armor?.fields?.payload?.stringValue || '{}');
    const crystals = {mine: 0, gold: 0, red: 0, ...current.crystals};
    for (const key of ['gold','red']) crystals[key] += totals.get(key) ?? 0;
    writes.push(db.write(paths.armor, armor, {payload: str(JSON.stringify({...current, crystals}))}));
  }
  writes.push(db.write(receipt, null, {tribe: str(tribe), beneficiary: str(uid),
    event: str(raid.name), prizes: str(JSON.stringify(raid.prizes)), custom: str(JSON.stringify(custom))}, 'awardedAt'));
  await db.commit(writes);
}
