import assert from 'node:assert/strict';
import {createClient} from '@supabase/supabase-js';
import {randomUUID} from 'node:crypto';
const url=process.env.API_URL, key=process.env.ANON_KEY||process.env.PUBLISHABLE_KEY;
assert.match(url,/^http:\/\/(127\.0\.0\.1|localhost):54321\/?$/,'Refuse non-local stack');
assert.ok(key,'Local public API key required');
const mail='http://127.0.0.1:54324';
const origin='http://127.0.0.1:8080';
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
const client=()=>createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}});
const ok=({data,error})=>{if(error)throw new Error(error.message);return data};
const rpc=async(c,n,p={})=>ok(await c.rpc(n,p));
async function verification(email){
 for(let i=0;i<60;i++){
  const m=await (await fetch(mail+'/api/v1/messages')).json();
  const hit=m.messages.find(x=>x.To.some(t=>t.Address.toLowerCase()===email.toLowerCase()));
  if(hit){
   const msg=await (await fetch(mail+'/api/v1/message/'+hit.ID)).json();
   const links=(msg.HTML||'').match(/https?:\/\/[^"'<>\s]+/g)||[];
   const link=links.find(x=>x.includes('/auth/v1/verify?'));
   assert.ok(link,'Verification link missing');
   const target=new URL(link.replaceAll('&amp;','&'));
   assert.ok(['127.0.0.1','localhost','kong'].includes(target.hostname),'Refuse external confirmation link');
   const fixed=new URL(target.pathname+target.search,url);
   const result=await fetch(fixed,{redirect:'manual'});
   assert.ok(result.status>=200&&result.status<400,'Confirmation endpoint failed');
   return;
  }
  await sleep(500);
 }
 throw Error('Confirmation message not received by local Mailpit');
}
async function account(){
 const email='qa-'+randomUUID()+'@example.com',password='Test-'+randomUUID()+'-Aa1!',c=client();
 const data=ok(await c.auth.signUp({email,password,options:{emailRedirectTo:origin,data:{chess_skill:'intermediate',chess_nickname:'TestPlayer'}}}));
 assert.equal(data.session,null,'Confirmation must be required');
 const rejected=await c.auth.signInWithPassword({email,password});assert.ok(rejected.error,'Unverified sign-in denied');
 await verification(email);
 const session=ok(await c.auth.signInWithPassword({email,password}));
 assert.ok(session.user.email_confirmed_at);return {c,email,password,id:session.user.id};
}
const a=await account(),b=await account();
console.log('PASS real local Auth sign-up, captured email link, verification and password sign-in for two accounts');
const device=client();ok(await device.auth.signInWithPassword({email:a.email,password:a.password}));
const profile={version:1,name:'TestPlayer',icon:'♟',photo:null,data:{'ct-rank':'3450'}};
ok(await a.c.from('chess_profiles').insert({user_id:a.id,profile}));
const restored=ok(await device.from('chess_profiles').select('profile,updated_at').eq('user_id',a.id).single());assert.deepEqual(restored.profile,profile);
const updated={...profile,data:{'ct-rank':'3500'}};
const stamp=new Date(Date.now()+1000).toISOString();
ok(await device.from('chess_profiles').update({profile:updated,updated_at:stamp}).eq('user_id',a.id).eq('updated_at',restored.updated_at).select().single());
const stale=ok(await a.c.from('chess_profiles').update({profile}).eq('user_id',a.id).eq('updated_at',restored.updated_at).select().maybeSingle());assert.equal(stale,null);
assert.deepEqual(ok(await a.c.from('chess_profiles').select('profile').eq('user_id',a.id).single()).profile,updated);
assert.deepEqual(ok(await b.c.from('chess_profiles').select('profile').eq('user_id',a.id)),[]);
console.log('PASS cross-device read/write, optimistic conflict and profile isolation through real authenticated REST API');
const anon=client();assert.ok((await anon.rpc('chess_search70',{mode:'bullet',is_rated:true})).error);
async function submit(c,id,ply,notation,expected=true){
 const token=ok(await c.auth.getSession()).session.access_token;
 const res=await fetch(url+'/functions/v1/chess-validate-move',{method:'POST',headers:{Origin:origin,Authorization:'Bearer '+token,apikey:key,'Content-Type':'application/json'},body:JSON.stringify({room:id,expected_ply:ply,notation})});
 if(expected){assert.equal(res.status,200,'Legal move rejected');return await res.json()}assert.ok(res.status>=400,'Invalid move accepted');
}
async function find(mode,rated=true){
 const [x,y]=await Promise.all([rpc(a.c,'chess_search70',{mode,is_rated:rated}),rpc(b.c,'chess_search70',{mode,is_rated:rated})]);
 let id=x||y;assert.ok(id,'Concurrent queue should produce one match');if(x&&y)assert.equal(x,y);
 const [aa,bb]=await Promise.all([rpc(a.c,'chess_cancel70'),rpc(b.c,'chess_cancel70')]);
 assert.equal(aa,id);assert.equal(bb,id);
 return id;
}
const configs=[['bullet',60,1],['blitz',180,2],['rapid',600,5],['classical',1800,10]];
for(const [mode,base,inc] of configs){
 const id=await find(mode,mode!=='classical');const s=await rpc(a.c,'chess_snapshot70',{room:id});
 assert.equal(s.clock_seconds,base);assert.equal(s.v7_increment,inc);assert.ok(s.server_now);
 const white=s.white_id===a.id?a.c:b.c,black=white===a.c?b.c:a.c;
 await submit(black,id,0,'e7e5',false);await submit(white,id,0,'e2e5',false);
 const before=await rpc(white,'chess_snapshot70',{room:id});
 const move=await submit(white,id,0,'e2e4');assert.equal(move.ply,1);
 const after=await rpc(black,'chess_snapshot70',{room:id});assert.deepEqual(after.moves,['e2e4']);assert.ok(after.white_ms<=before.white_ms+inc*1000&&after.white_ms>before.white_ms-12000);
 await submit(white,id,0,'d2d4',false);
 const line=['e7e5','g1f3','b8c6','f1c4','g8f6','d2d3','d7d6'];
 for(let i=0;i<line.length;i++)await submit(i%2===0?black:white,id,i+1,line[i]);
 await rpc(black,'chess_room_resign',{room:id});
 assert.equal((await rpc(white,'chess_snapshot70',{room:id})).result,'white');
 console.log('PASS '+mode+' real two-session match, legal/illegal/stale moves, clocks and resignation');
 if(mode==='bullet'){
  await rpc(a.c,'chess_report70',{room:id,reason:'other'});await rpc(a.c,'chess_report70',{room:id,reason:'other'});
  await rpc(a.c,'chess_block70',{room:id,enabled:true});
  assert.equal(await rpc(a.c,'chess_search70',{mode:'bullet',is_rated:false}),null);
  assert.equal(await rpc(b.c,'chess_search70',{mode:'bullet',is_rated:false}),null);
  await rpc(a.c,'chess_cancel70');await rpc(b.c,'chess_cancel70');
  await rpc(a.c,'chess_block70',{room:id,enabled:false});
  assert.equal(await rpc(a.c,'chess_search70',{mode:'bullet',is_rated:false}),null);
  const [cancel,search]=await Promise.all([rpc(a.c,'chess_cancel70'),rpc(b.c,'chess_search70',{mode:'bullet',is_rated:false})]);
  assert.equal(cancel,search,'Cancellation must either win or return the created match');
  const other=await rpc(b.c,'chess_cancel70');assert.equal(other,search);
  if(search)await rpc(a.c,'chess_room_resign',{room:search});
  console.log('PASS concurrent cancellation and blocked opponent');
 }
}
const histories=await rpc(a.c,'chess_my_history70');assert.equal(histories.length,3);
const rated=await rpc(a.c,'chess_my_ratings70');assert.equal(rated.length,4);assert.ok(rated.find(x=>x.pool==='bullet').games===1);
console.log('PASS separate per-pool ratings and completed-game history');
