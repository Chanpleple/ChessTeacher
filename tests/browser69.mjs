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
 assert.equal(await page.locator('#releaseVersion').textContent(),'9.0');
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
 assert.deepEqual(errors,[]);console.log('Guest startup, persisted points, move/undo, German beginner, private profile, training and studio passed.');
}finally{await browser.close()}