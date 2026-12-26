import test from 'node:test';
import assert from 'node:assert/strict';
import {roomBaloot} from '../cloudflare/room-baloot.js';

test('real seats, separate hands, legal turns and game to 152', async()=>{
 const now=Date.now(),root='rooms/r',live=root+'/baloot/live';
 const docs=new Map([[root,{fields:{active:{booleanValue:true}}}]]);
 const db={
   read:async k=>docs.get(k),
   readMany:async keys=>new Map(keys.map(k=>[k,docs.get(k)])),
   write:(k,prev,fields)=>({k,fields}),
   remove:doc=>({k:doc.k}),
   commit:async writes=>{for(const w of writes)if(w.fields)docs.set(w.k,w);else docs.delete(w.k)}
 };
 const state=k=>JSON.parse(docs.get(k)?.fields.state.stringValue||'{}');
 const table=()=>state(live);
 const hand=i=>state(live+'/hands/u'+i);
 const act=(i,action,value,seat,revision=table().revision??0)=>roomBaloot('u'+i,{roomId:'r',action,value,seat,revision},db,now);
 await assert.rejects(act(0,'join',null,0));
 for(let i=0;i<5;i++)docs.set(root+'/participants/u'+i,{fields:{lastSeenAt:{timestampValue:new Date(now).toISOString()}}});
 await act(0,'join',null,0);
 await assert.rejects(act(0,'join',null,1));
 await assert.rejects(act(1,'join',null,0));
 await assert.rejects(act(0,'start'));
 for(let i=1;i<4;i++)await act(i,'join',null,i);
 await assert.rejects(act(4,'start'));
 await act(2,'start');
 assert.equal(hand(0).cards.length,5);
 assert.equal(table().phase,'bid');
 await assert.rejects(act(0,'bid',-1,null,0));
 for(let i=0;i<4;i++)await act(table().turn,'bid',-2);
 assert.equal(table().lap,2);
 await act(table().turn,'bid',(Math.floor(table().up/8)+1)%4);
 assert.equal(new Set([0,1,2,3].flatMap(i=>hand(i).cards)).size,32);
 await assert.rejects(act(table().turn,'play',100));
 await assert.rejects(act((table().turn+1)%4,'play',hand(table().turn).allowed[0]));
 for(let i=0;i<1600&&table().phase!=='end';i++){
   const m=table();
   assert(!('hands' in m || 'deck' in m));
   if(m.phase==='round')await act(0,'start');
   else if(m.phase==='bid')await act(m.turn,'bid',-1);
   else await act(m.turn,'play',hand(m.turn).allowed[0]);
 }
 assert.equal(table().phase,'end');
 assert(Math.max(...table().score)>=152);
 await act(1,'start');
 await act(3,'leave');
 assert.equal(table().phase,'lobby');
 assert.equal(hand(3).cards,undefined);
 await act(4,'join',null,3);
 docs.delete(root+'/participants/u0');
 await act(1,'start');
 assert.equal(table().players[0],null);
});