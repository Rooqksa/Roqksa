import { spendWalletCoins } from './tribe-markets.js';

const str = stringValue => ({stringValue});
const int = n => ({integerValue: String(n)});
function check(ok, message, status=400) {
  if (!ok) throw Object.assign(new Error(message), {status});
}
export async function themeOwner(user, env) {
  if (!user.sub || user.roqksaOwner !== true || !user.email ||
      (env.ROQKSA_OWNER_UID && env.ROQKSA_OWNER_UID !== user.sub)) return false;
  const bytes = await crypto.subtle.digest('SHA-256',
    new TextEncoder().encode(user.email.trim().toLowerCase()));
  return Array.from(new Uint8Array(bytes), b=>b.toString(16).padStart(2,'0')).join('') ===
    (env.THEME_OWNER_EMAIL_SHA256 || 'f5b95234740c33e8a5b56e9a2b08b63d20bccb36d0033bdb908eee3e058a9d31');
}

export async function gameThemes(db, uid, owner, input) {
  const {game, action, price, image, name, id} = input || {};
  check(['baloot','carrom','ludo'].includes(game) && uid && !uid.includes('/'),'لعبة غير صالحة');
  check(['list','image','publish','buy','equip'].includes(action),'إجراء غير صالح');
  if (action === 'publish') check(owner,'نشر الثيمات للمالك فقط',403);
  const catalog = 'gameThemeCatalog/'+game;
  const inventory = 'gameThemePlayers/'+uid+'/games/'+game;
  const doc = await db.read(catalog);
  const items = JSON.parse(doc?.fields?.items?.stringValue || '[]');
  const item = items.find(t=>t.id===id);
  const asset = key=>'gameThemeImages/'+key;
  if(action==='image'){
    check(item,'الثيم غير موجود',404);
    const data = await db.read(asset(id));
    check(data?.fields?.image,'تعذر تحميل الصورة',404);
    return {image:data.fields.image.stringValue};
  }
  if(action==='publish'){
    check(typeof name==='string' && name.trim() && name.length<=40,'أدخل اسم الثيم');
    check(Number.isSafeInteger(price)&&price>=0&&price<=1000000000,'سعر غير صالح');
    check(typeof image==='string' && image.length<=800000 && image.length%4===0 &&
      /^(?:iVBORw0KGgo|\/9j\/)[a-zA-Z0-9+/]+=*$/.test(image),'اختر صورة JPEG أو PNG أصغر من 600 كيلوبايت');
    const key=crypto.randomUUID();
    items.unshift({id:key,name:name.trim(),price});
    await db.commit([
      db.write(asset(key),null,{image:str(image),game:str(game)},'createdAt'),
      db.write(catalog,doc,{items:str(JSON.stringify(items))},'updatedAt'),
    ]);
    return {ok:true};
  }
  const profile=await db.read(inventory);
  const owned=JSON.parse(profile?.fields?.owned?.stringValue||'[]');
  const active=profile?.fields?.active?.stringValue||'';
  if(action==='list') {
    const result={owner,items,owned,active};
    if(input.wallet===true){
      const wallet=await db.read('wallets/'+uid);
      result.balance=Math.max(0,await db.freeCoinCredits(uid)+Number(wallet?.fields?.spaceCoinDelta?.integerValue||0));
    }
    return result;
  }
  const writes=[];
  if(action==='buy'){
    check(item && item.price===price,'تغيّر السعر، أعد فتح المتجر',409);
    if(!owned.includes(id)){
      if(item.price>0) writes.push(await spendWalletCoins(db,uid,item.price));
      writes.push(db.write('walletLedger/theme-'+crypto.randomUUID(),null,{
        action:str('gameThemePurchase'),uid:str(uid),game:str(game),themeId:str(id),coins:int(item.price)
      },'createdAt'));
      owned.push(id);
    }
  }else check(id==='' || (item && (owner||owned.includes(id))),'اشترِ الثيم أولاً',403);
  writes.push(db.write(inventory,profile,{owned:str(JSON.stringify(owned)),active:str(id)},'updatedAt'));
  await db.commit(writes);
  return {ok:true};
}
