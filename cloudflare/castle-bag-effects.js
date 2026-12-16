import relocationTiles from '../assets/tribes/castle-relocation-tiles.json' with { type: 'json' };
import { relocateCastle } from './castle-relocation.js';

const hour = 3_600_000;
const field = (doc, name) => doc?.fields?.[name];
const integer = value => ({integerValue: String(value)});
const string = value => ({stringValue: value});

export const timedCastleItems = {
  gold_arrows: ['arrows', 1],
  war_horn: ['horn', 1],
  iron_shackle: ['shackle', 1],
  march_cap_25: ['reinforcements', 12],
  shield_8h: ['shield', 8],
  shield_24h: ['shield', 24],
  gather_50: ['gather', 12],
  atk_20_12h: ['attack', 12],
  def_20_12h: ['defense', 12],
  anti_scout_24h: ['antiScout', 24],
  camouflage: ['camouflage', 1],
};

export function castleBagPath(tribeId, city = 'city') {
  return 'tribes/' + tribeId + '/castleBags/' + city;
}

export function activeCastleEffect(bag, effect, at) {
  const data = field(bag, 'effects')?.mapValue?.fields?.[effect]?.mapValue?.fields;
  return Number(data?.start?.integerValue) <= at && at < Number(data?.end?.integerValue);
}

export function castleMarchDuration(mission, baseSeconds) {
  const speedup = Number(field(mission, 'speedupSeconds')?.integerValue ?? 0);
  return Math.max(1, baseSeconds - speedup);
}

export function relocationReceipt(db, tribeId, requestId, uid, packId, price) {
  return db.write('tribes/' + tribeId + '/castlePackReceipts/bag-' + requestId, null, {
    uid: string(uid), city: string('city'), packId: string(packId),
    payload: string(JSON.stringify({
      id: packId, title: 'بطاقة نقل من الحقيبة', price, currency: 'coins',
      food: 0, wood: 0, stone: 0, speedup: 0, shield8: 0, shield24: 0,
      randomTp: 0, exactTp: 1, castleSkin: '', extras: [],
    })),
  }, 'createdAt');
}

export async function useRandomCastleMove(uid, tribeId, db, now, writes) {
  const [marker, ...reservations] = await Promise.all([
    db.read('worldCastles/' + tribeId),
    ...relocationTiles.map(tile => db.read('castleRelocationTiles/' + tile)),
  ]);
  const expectedTile = field(marker, 'relocationTile')?.stringValue ?? '';
  const vacant = relocationTiles.filter((tile, index) => tile !== expectedTile && !reservations[index]);
  if (!vacant.length) throw Object.assign(new Error('لا توجد أرض فارغة للنقل.'), {status: 409});
  const tile = vacant[Math.floor(Math.random() * vacant.length)];
  return relocateCastle(uid, {tribeId, tile, expectedTile}, db, now, {
    additionalCredit: 1, writes,
  });
}

export function applyCastleEffect(bag, id, now) {
  const [key, hours] = timedCastleItems[id];
  const effects = {...field(bag, 'effects')?.mapValue?.fields};
  const previous = effects[key]?.mapValue?.fields;
  const start = Number(previous?.start?.integerValue ?? now);
  const end = Number(previous?.end?.integerValue ?? 0);
  if (end >= now + hours * hour) {
    throw Object.assign(new Error('التأثير مفعّل بالفعل لمدة أطول أو مساوية.'), {status: 409});
  }
  effects[key] = {mapValue: {fields: {
    start: integer(end > now ? start : now),
    end: integer(Math.max(end, now + hours * hour)),
  }}};
  return {mapValue: {fields: effects}};
}
