// Offline scheduler simulation only: no network or production requests.
import {readFileSync} from 'node:fs';
import vm from 'node:vm';
const scope={window:{}};vm.runInNewContext(readFileSync('network96.js','utf8'),scope);
const n=scope.window.CTNet96;
for(const players of [100,1000,10000]){
 for(const realtime of [true,false]){
 const buckets=Array(60).fill(0);
 for(let i=0;i<players;i++){
 const interval=n.stagger(n.interval({realtime,ownTurn:i%2===0}),((i*7919)%1000)/1000);
 for(let t=(i*1297)%interval;t<60000;t+=interval)buckets[Math.floor(t/1000)]++;
 }
 console.log(JSON.stringify({players,realtime,estimatedPollsPerMinute:buckets.reduce((a,b)=>a+b,0),peakPollsPerSecond:Math.max(...buckets)}));
 }
}
