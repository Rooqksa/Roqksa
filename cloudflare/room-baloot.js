// Only the Worker may read the deck or write a table.
const field=(doc,key)=>doc?.fields?.[key];
const string=stringValue=>({stringValue});
function check(ok,message='تغيّر الدور. حاول مجددًا',status=409){
  if(!ok)throw Object.assign(new Error(message),{status});
}
const suit=c=>c>>3, rank=c=>c%8, next=p=>(p+1)%4, sum=a=>a.reduce((v,x)=>v+x,0);

function advance(m,a,p,input){
 let {hands,deck,up,turn,dealer,buyer,trump,phase,pass,lap,trick,raw,wins,score,game,log,ann,bonus,proposal,names,last}=m;
 function deal(){
 game++;proposal=-1;deck=Array.from({length:32},(_,i)=>i);
 for(let i=31;i;i--){let j=Math.floor((crypto.getRandomValues(new Uint32Array(1))[0]/4294967296)*(i+1));[deck[i],deck[j]]=[deck[j],deck[i]]}
 hands=[[],[],[],[]];turn=next(dealer);for(let n of [3,2])for(let i=0;i<4;i++)hands[(turn+i)%4].push(...deck.splice(0,n));
 up=deck.pop();pass=0;lap=1;buyer=-1;trump=-1;phase='bid';trick=[];raw=[0,0];wins=[0,0];log='';ann='';last=[];bonus=[0,0]
}

 function value(c){return (suit(c)===trump?[0,0,14,20,3,4,10,11]:[0,0,0,2,3,4,10,11])[rank(c)]}
function power(c,lead){return suit(c)===trump?20+[0,1,6,7,2,3,4,5][rank(c)]:suit(c)===lead?10+rank(c):0}
function best(t=trick){let l=suit(t[0].c);return t.reduce((a,b)=>power(a.c,l)>power(b.c,l)?a:b)}
function legal(p){
 let h=hands[p];if(!trick.length)return h;
 let lead=suit(trick[0].c),same=h.filter(c=>suit(c)===lead),w=best(),cut=h.filter(c=>suit(c)===trump),higher=cut.filter(c=>power(c,lead)>power(w.c,lead));
 if(same.length)return lead===trump&&higher.length?higher:same;
 if(w.p%2===p%2||!cut.length)return h;
 if(higher.length)return higher;
 return h
}

 function projects(){
 let list=[],bal=-1;
 const natural=[0,1,2,6,3,4,5,7];
 hands.forEach((h,p)=>{
  let candidates=[];
  function add(cards,n,k,title){candidates.push({p,cards,n,k,title})}
  for(let r of [7,6,5,4,3]){
   const four=h.filter(c=>rank(c)===r);
   if(four.length===4){
    const high=r===7&&trump<0;
    add(four,high?40:trump<0?20:10,high?300:200+r,high?'أربعمئة':'مئة')
   }
  }
  for(let s=0;s<4;s++)for(let len=3;len<=5;len++)for(let i=0;i+len<=8;i++){
   let cards=natural.slice(i,i+len).map(r=>8*s+r);
   if(cards.every(c=>h.includes(c)))add(cards,[2,5,10][len-3]*(trump<0?2:1),len*10+i,['سرا','خمسين','مئة'][len-3])
  }
  candidates.sort((a,b)=>b.k-a.k);
  let first=candidates[0];if(first){
   list.push(first);
   let other=candidates.find(x=>!x.cards.some(c=>first.cards.includes(c)));
   if(other)list.push(other)
  }
  if(trump>=0&&h.includes(trump*8+4)&&h.includes(trump*8+5))bal=p
 });
 list.sort((a,b)=>b.k-a.k||(a.p+3-dealer)%4-(b.p+3-dealer)%4);
 bonus=[0,0];let details=[];
 if(list.length)for(let x of list)if(x.p%2===list[0].p%2){
  bonus[x.p%2]+=x.n;details.push(names[x.p]+' • '+x.title+' (+'+x.n+')')
 }
 if(bal>=0){bonus[bal%2]+=2;details.push(names[bal]+' • بلوت (+2)')}
 ann=details.join('، ')||'لا توجد مشاريع'
}
function points(n){
 if(trump<0)return n%10===5?n/5:2*Math.round(n/10);
 return Math.floor((n+4)/10)
}

 function finish(){
 phase='done';let b=buyer%2,d=1-b,total=trump<0?26:16,pts=[0,0],sweep=wins.indexOf(8),msg='';
 if(sweep>=0){pts[sweep]=(trump<0?44:25)+bonus[sweep];msg='كبوت'}
 else{
 let ratio=trump<0?5:10;
 pts=raw.map(points);
 if(raw[b]+bonus[b]*ratio<raw[d]+bonus[d]*ratio){pts[d]=total+sum(bonus);pts[b]=0;msg='خسر المشتري'}
 else{pts=pts.map((x,i)=>x+bonus[i]);msg='نجح الشراء'}
 }
 score=score.map((v,i)=>v+pts[i]);let end=Math.max(...score)>=152&&score[0]!==score[1];
 
 phase=end?'end':'round';log=msg+' • '+pts.join(' / ');
 }

 if(a==='start'){
   check(['lobby','round','end'].includes(phase)&&m.players.every(Boolean),'يلزم اكتمال أربعة لاعبين');
   if(phase==='end'){score=[0,0];game=0}
   dealer=next(dealer);deal();
 }else{
   check(p===turn,'انتظر دورك');
   if(a==='bid'){
     const s=input;
     check(phase==='bid'&&Number.isInteger(s)&&s>=-2&&s<=3);
     if(s===-2){
       check(proposal!==turn);
       log=names[p]+' بس';turn=next(turn);
       if(proposal<0&&++pass===4){
         if(lap===2){dealer=next(dealer);deal();log='الكل بس • توزيع جديد'}
         else{lap=2;pass=0;log='الشراء الثاني'}
       }
     } else if(s>=0&&lap===1&&proposal<0){
       check(s===suit(up));proposal=p;turn=next(turn);log=names[p]+' طلب الحكم';
     } else {
       check(s===-1||(lap===1?proposal===p&&s===suit(up):s!==suit(up)));
       buyer=p;trump=s;hands[p].push(up);
       for(let i=0;i<4;i++)hands[i].push(...deck.splice(0,i===buyer?2:3));
       projects();turn=next(dealer);phase='play';log='';
     }
   }else{
     check(a==='play'&&phase==='play'&&legal(p).includes(input),'الورقة غير مسموحة',400);
     trick.push({p,c:input});hands[p].splice(hands[p].indexOf(input),1);turn=next(p);
     if(trick.length===4){
       turn=best().p;const t=turn%2;wins[t]++;raw[t]+=sum(trick.map(x=>value(x.c)));
       last=trick;trick=[];log='الأكلة '+names[turn];
       if(!hands[0].length){raw[t]+=10;finish()}
     }
   }
 }
 Object.assign(m,{hands,deck,up,turn,dealer,buyer,trump,phase,pass,lap,trick,raw,wins,score,game,log,ann,bonus,proposal,last});
 return phase==='play'?legal(turn):[];
}

function lobby(players=[null,null,null,null],names=['','','',''],photos=['','','','']){
 return {players,names,photos,phase:'lobby',dealer:2,score:[0,0],game:0,hands:[[],[],[],[]],turn:-1};
}
export async function roomBaloot(uid,body,db,now=Date.now()){
 const {roomId,action,seat,revision,value}=body||{};
 check(typeof roomId==='string'&&/^[\w-]{1,128}$/.test(roomId)&&uid&&!uid.includes('/'),'الغرفة غير صالحة',400);
 const root='rooms/'+roomId,path=root+'/baloot/live',secret='balootSecrets/'+roomId;
 const room=await db.read(root);
 const [doc,privateDoc]=await Promise.all([db.read(path),db.read(secret)]);
 const old=privateDoc?JSON.parse(field(privateDoc,'state').stringValue):lobby();
 const previous=old.players.slice();
 let m=old;
 const mine=previous.indexOf(uid);
 const leaving=action==='leave';
 if(leaving&&mine<0)return {ok:true};
 const ids=[...new Set([...previous.filter(Boolean),uid])];
 const refs=await db.readMany(ids.flatMap(id=>[root+'/moderation/'+id,root+'/participants/'+id]));
 const members=field(room,'memberIds')?.arrayValue?.values??[];
 function present(id){
   const access=field(room,'visibility')?.stringValue;
   return field(room,'active')?.booleanValue===true &&
     (!access||access==='public'||field(room,'hostId')?.stringValue===id||members.some(x=>x.stringValue===id)) &&
     !field(refs.get(root+'/moderation/'+id),'kicked')?.booleanValue &&
     Date.parse(field(refs.get(root+'/participants/'+id),'lastSeenAt')?.timestampValue)>now-100000;
 }
 check(leaving||present(uid),'ادخل الغرفة أولاً',403);
 check(revision===(m.revision??0));
 let legal=[];
 const missing=previous.map(id=>!!id&&!present(id));
 if(action==='refresh'&&!missing.some(Boolean))return {ok:true};
 check(['join','leave','refresh','timeout','bid','play','start'].includes(action));
 if(leaving||missing.some(Boolean)||action==='timeout'){
   if(action==='timeout')check(m.turn>=0&&['bid','play'].includes(m.phase)&&now>=m.deadline,'لم تنته مهلة اللعب');
   for(let i=0;i<4;i++)if(missing[i]||(leaving&&i===mine)||(action==='timeout'&&i===m.turn)){
     m.players[i]=null;m.names[i]='';m.photos[i]='';
   }
   m=lobby(m.players,m.names,m.photos);
   m.log='غادر لاعب • بانتظار اكتمال الطاولة';
 }
 if(action==='join'){
   check(m.phase==='lobby'&&mine<0&&Number.isInteger(seat)&&seat>=0&&seat<4&&!m.players[seat],'المقعد غير متاح');
   const profile=await db.read('publicProfiles/'+uid);
   m.players[seat]=uid;
   m.names[seat]=field(profile,'displayName')?.stringValue?.trim().slice(0,32)||'لاعب '+(seat+1);
   m.photos[seat]=field(profile,'photoUrl')?.stringValue?.slice(0,2048)||'';
 }else if(!leaving&&action!=='timeout'&&!missing.some(Boolean)){
   check(mine>=0,'انضم إلى مقعد أولاً',403);
   legal=advance(m,action,mine,value);
 }
 m.updated=now;m.deadline=now+90000;m.revision=(old.revision??0)+1;
 const {deck,hands,...shared}=m;
 const writes=[db.write(secret,privateDoc,{state:string(JSON.stringify(m))}),
   db.write(path,doc,{state:string(JSON.stringify(shared))})];
 const handPath=id=>path+'/hands/'+id;
 const snapshots=await db.readMany(ids.map(handPath));
 for(const id of ids){
   const i=m.players.indexOf(id),ref=handPath(id),prior=snapshots.get(ref);
   if(i<0){if(prior)writes.push(db.remove(prior));continue}
   const state={revision:m.revision,cards:hands[i],allowed:i===m.turn?legal:[]};
   writes.push(db.write(ref,prior,{state:string(JSON.stringify(state))}));
 }
 await db.commit(writes);
 return {ok:true};
}
