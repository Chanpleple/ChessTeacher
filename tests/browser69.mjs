import { chromium } from 'playwright';
import assert from 'node:assert/strict';
const browser=await chromium.launch({headless:true});
const context=await browser.newContext({serviceWorkers:'block'});
await context.route('**/*',route=>route.request().url().startsWith('http://127.0.0.1:8080/')?route.continue():route.abort());
await context.addInitScript(()=>{localStorage.setItem('ct-active-profile','guest');localStorage.setItem('ct-rank','3450');localStorage.setItem('ct-custom61',JSON.stringify({uiLanguage:'de'}));localStorage.setItem('ct-settings',JSON.stringify({mode:'local',color:'w',voice:false,sound:false}));});
const page=await context.newPage(),errors=[];page.on('pageerror',e=>errors.push(String(e)));
try{
 await page.goto('http://127.0.0.1:8080/index.html');await page.locator('#board .sq').first().waitFor();
 assert.equal(await page.locator('#board .sq').count(),64);
 assert.equal((await page.locator('#rankNumber').textContent()).replace(/[^0-9]/g,''),'3450');
 assert.equal(await page.locator('#releaseVersion').textContent(),'9.1');
 await page.locator('#board [data-square=e2]').click();await page.locator('#board [data-square=e4]').click();
 assert.match(await page.locator('#history').textContent(),/e4/);
 await page.locator('#undo').click();assert.doesNotMatch(await page.locator('#history').textContent(),/e4/);
 await page.locator('#restart').click();assert.equal(await page.locator('#board .sq').count(),64);
 await page.locator('#onlineLogin').click();await page.locator('#signupTab70').click();assert.equal(await page.locator('#nickname70').isVisible(),true);assert.equal(await page.locator('#skill70').isVisible(),true);assert.equal(await page.locator('#skill70 option').count(),4);await page.locator('#loginTab70').click();assert.equal(await page.locator('#nickname70').isVisible(),false);assert.equal(await page.locator('#accountButton').isVisible(),false);await page.locator('#onlineClose').click();await page.goto('http://127.0.0.1:8080/multiplayer.html');await page.locator('#guestGate').waitFor();assert.equal(await page.locator('#public70').isVisible(),false);await page.goto('http://127.0.0.1:8080/beginner.html');await page.locator('#board .sq').first().waitFor();assert.equal(await page.locator('#board .sq').count(),64);assert.match(await page.locator('h1').textContent(),/Schach/);
 await page.goto('http://127.0.0.1:8080/profile.html');await page.locator('#training .stat').first().waitFor();assert.match(await page.locator('#training').textContent(),/3450/);assert.equal(await page.locator('#shareWrap').isVisible(),false);
 await page.goto('http://127.0.0.1:8080/training.html');await page.locator('#board .sq').first().waitFor();assert.equal(await page.locator('#board .sq').count(),64);
 await page.goto('http://127.0.0.1:8080/studio.html');await page.locator('#board .sq').first().waitFor();assert.equal(await page.locator('#board .sq').count(),64);
 await page.goto('http://127.0.0.1:8080/opening-trainer90.html');await page.locator('#board .sq').first().waitFor();assert.equal(await page.locator('#board .sq').count(),64);assert.ok(await page.locator('#line option').count()>=8);
 await page.locator('#board [data-square=e2]').click();await page.locator('#board [data-square=e4]').click();assert.match(await page.locator('#progress').textContent(),/2\//);
 await page.locator('#hint').click();assert.match(await page.locator('#status').textContent(),/Repertoire move/);
 await page.goto('http://127.0.0.1:8080/training.html?mode=rated');await page.locator('#board .sq').first().waitFor();assert.equal(await page.locator('#record').textContent(),'1200');await page.locator('#start').click();assert.equal(await page.locator('#board .sq').count(),64);
 await page.goto('http://127.0.0.1:8080/training.html?mode=battle');await page.locator('#start').click();await page.locator('#stop').click();assert.match(await page.locator('#feedback').textContent(),/Spieler 1|Player 1/);await page.locator('#start').click();await page.locator('#stop').click();assert.match(await page.locator('#feedback').textContent(),/Duell beendet|Battle finished/);

 // Verified-account frontend simulation only; no real user, ratings or database are changed.
 await context.route('https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2',route=>route.fulfill({contentType:'application/javascript',body: "(()=>{\n const uid='11111111-1111-4111-8111-111111111111',oid='22222222-2222-4222-8222-222222222222',rid='33333333-3333-4333-8333-333333333333';\n const user={id:uid,email_confirmed_at:'2026-01-01',is_anonymous:false},session={user},state={joined:false,searches:[],moves:[],room:false};\n window.ctTest91=state;\n function query(data){const q={then:(resolve,reject)=>Promise.resolve({data,error:null}).then(resolve,reject),abortSignal:()=>q,select:()=>q,eq:()=>q,gt:()=>q,or:()=>q,order:()=>q,limit:()=>q,maybeSingle:()=>query(null)};return q}\n function event(args){const d=args.event_day,p=args.mode,now=new Date(),start=new Date(d+'T00:00:00Z'),end=new Date(start.getTime()+86400000);return {day:d,pool:p,server_now:now.toISOString(),starts_at:start.toISOString(),ends_at:end.toISOString(),joined:state.joined,participants:state.joined?1:0,points:0,games:0,standings:state.joined?[{alias:'Player-TEST',mine:true,points:0,games:0}]:[]}}\n function snap(){return {id:rid,white_id:uid,black_id:oid,status:'playing',moves:state.moves.slice(),result:null,clock_seconds:180,white_ms:180000,black_ms:180000,v7_pool:'blitz',v7_rated:true,v7_increment:2,turn_started_at:new Date().toISOString(),server_now:new Date().toISOString(),updated_at:new Date().toISOString()}}\n const c={auth:{getSession:async()=>({data:{session}}),getUser:async()=>({data:{user}}),mfa:{getAuthenticatorAssuranceLevel:async()=>({data:{nextLevel:'aal1',currentLevel:'aal1'}})},onAuthStateChange:()=>({})},from:()=>query([]),rpc:(name,args={})=>{let d=[];switch(name){case 'chess_release70':d=true;break;case 'chess_queue_count90':d=1;break;case 'chess_friend_code':d='TEST';break;case 'chess_arena90':d={joined:false,ends_at:new Date().toISOString(),standings:[]};break;case 'chess_tournament91':d=event(args);break;case 'chess_tournament_join91':state.joined=true;d=true;break;case 'chess_search91':state.searches.push(args);state.room=true;d=rid;break;case 'chess_room_tournament91':d={day:new Date().toISOString().slice(0,10),pool:'blitz'};break;case 'chess_snapshot70':d=snap();break;case 'chess_cancel70':d=null;break;}return query(d)},channel:()=>{const ch={on:()=>ch,subscribe:fn=>{queueMicrotask(()=>fn('SUBSCRIBED'));return ch}};return ch},removeChannel:async()=>{},functions:{invoke:async(name,{body})=>{if(body.expected_ply!==state.moves.length)throw Error('wrong ply');state.moves.push(body.notation);return {data:{ply:state.moves.length},error:null}}}};\n window.supabase={createClient:()=>c}\n})();" }));
 await page.goto('http://127.0.0.1:8080/multiplayer.html');
 await page.locator('#joinEvent91:not([disabled])').waitFor();
 await page.locator('#joinEvent91').click();await page.locator('#playEvent91:not([disabled])').waitFor();
 assert.match(await page.locator('#eventStatus91').textContent(),/Entered/);
 await page.locator('#playEvent91').click();await page.locator('#board .sq').first().waitFor();
 await page.locator('#eventRoom91').waitFor();
 assert.equal(await page.locator('#board .sq').count(),64);
 assert.equal(await page.evaluate(()=>window.ctTest91.searches[0].is_rated),true);
 assert.equal(await page.evaluate(()=>window.ctTest91.searches[0].mode),'blitz');
 await page.locator('#board [data-square=e2]').click();await page.locator('#board [data-square=e4]').click();
 await page.waitForFunction(()=>window.ctTest91.moves[0]==='e2e4');
 await page.waitForFunction(()=>game.turn()==='b'&&!busy);
 await page.locator('#board [data-square=g1]').click();await page.locator('#board [data-square=f3]').click({button:'right'});
 await page.locator('#board [data-square=f3].premove66').waitFor();
 await page.evaluate(async()=>{window.ctTest91.moves.push('e7e5');await refresh()});
 await page.waitForFunction(()=>window.ctTest91.moves[2]==='g1f3');
 assert.equal(await page.evaluate(()=>window.ctTest91.moves.length),3);
 assert.deepEqual(errors,[]);console.log('Guest startup, persisted points, move/undo, German beginner, private profile, training and studio passed.');
}finally{await browser.close()}