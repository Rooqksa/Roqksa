import assert from 'node:assert/strict';
import test from 'node:test';
import {gameThemes,themeOwner} from '../cloudflare/game-themes.js';

test('only owner can list new themes, prices and ownership are enforced', async()=>{
 const docs=new Map();
 const db={
  read:async path=>docs.get(path),
  write:(path,previous,fields)=>({path,previous,fields}),
  freeCoinCredits:async()=>75,
  commit:async writes=>{
    for(const w of writes)assert.equal(docs.get(w.path)??null,w.previous??null);
    for(const w of writes)docs.set(w.path,{fields:w.fields});
  }
 };
 const call=(action,args={},owner=false)=>gameThemes(db,'player',owner,{action,game:'baloot',...args});
 const data={image:'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',name:'ذهب',price:60};
 assert.equal(await themeOwner({sub:'a',email:'member@example.org',roqksaOwner:true},{}),false);
 await assert.rejects(call('publish',{...data,owner:true}),{status:403});
 await call('publish',data,true);
 const {id}=(await call('list')).items[0];
 await assert.rejects(call('buy',{id,price:0}),{status:409});
 await assert.rejects(call('equip',{id}),{status:403});
 await assert.rejects(call('buy',{id,price:60,game:'ludo'}),{status:409});
 await call('buy',{id,price:60});
 await call('buy',{id,price:60});
 assert.equal((await call('list',{wallet:true})).balance,15);
 assert.equal((await call('list')).active,id);
 assert.equal((await call('image',{id})).image,data.image);
 await call('equip',{id:''});
 await call('equip',{id});
 await call('publish',data,true);
 const second=(await call('list')).items[0];
 await assert.rejects(call('buy',{id:second.id,price:60}),{status:409});
 assert.deepEqual((await call('list')).owned,[id]);
});