/* Stockfish 18 lite NNUE: one reusable UCI session per isolated analysis worker. */
let engine=null,ready=false,job=null,latest=new Map(),startupTimer=null,searchTimer=null,failed=false,phase='boot';
const clamp=(n,min,max,def)=>Number.isFinite(Number(n))?Math.max(min,Math.min(max,Math.round(Number(n)))):def;
function send(s){engine.postMessage(s)}
function fail(message){if(failed)return;failed=true;clearTimeout(startupTimer);clearTimeout(searchTimer);engine?.terminate();postMessage({id:job?.id,error:message});job=null}
function start(){if(!ready||!job||failed||phase!=='idle')return;latest.clear();phase='prepare';send('setoption name MultiPV value '+job.multiPV);send('isready')}
function handle(line){line=line.trim();if(!line||failed)return;
 if(line==='uciok'&&phase==='boot'){phase='init';send('setoption name Threads value 1');send('setoption name Hash value 32');send('setoption name Skill Level value 20');send('isready');return}
 if(line==='readyok'){if(phase==='init'){clearTimeout(startupTimer);ready=true;phase='idle';start()}else if(phase==='prepare'&&job){phase='search';send('position fen '+job.fen);send('go movetime '+job.ms);searchTimer=setTimeout(()=>fail('Engine search timed out'),job.ms+8000)}return}
 if(phase!=='search'||!job)return;
 if(line.startsWith('info ')){const depth=Number(line.match(/\bdepth (\d+)/)?.[1]),rank=Number(line.match(/\bmultipv (\d+)/)?.[1]||1),s=line.match(/\bscore (cp|mate) (-?\d+)/),p=line.match(/\bpv (.+)$/);if(!s||!p||!Number.isFinite(depth)||line.includes('bound')||rank<1||rank>job.multiPV)return;
 const pv=p[1].trim().split(/\s+/).slice(0,20);if(!pv.length||pv.some(m=>!/^[a-h][1-8][a-h][1-8][qrbn]?$/.test(m)))return;
 const value=Number(s[2]),mate=s[1]==='mate'?value:null,score=mate===null?value:Math.sign(mate||-1)*(100000-Math.min(999,Math.abs(mate))*100);
 const candidate={rank,depth,score,mate,uci:pv[0],pv};if(!latest.has(rank)||latest.get(rank).depth<=depth)latest.set(rank,candidate);
 if(rank===1)postMessage({id:job.id,info:'Stockfish NNUE · depth '+depth,depth});return}
 if(line.startsWith('bestmove ')){clearTimeout(searchTimer);const current=job,best=latest.get(1),move=line.split(/\s+/)[1];const candidates=[...latest.values()].filter(x=>best&&x.depth===best.depth).sort((a,b)=>a.rank-b.rank);job=null;phase='idle';postMessage({id:current.id,move,candidates,engine:'Stockfish 18 NNUE'});return}
}
self.onmessage=e=>{if(failed)return;const d=e.data;if(job){postMessage({id:d?.id,error:'Engine is already evaluating a position'});return}
 if(!d||typeof d.id!=='number'||typeof d.fen!=='string'||d.fen.length>150||!/^[prnbqkPRNBQK1-8\/]+ [wb] (?:-|[KQkq]{1,4}) (?:-|[a-h][36]) \d+ \d+$/.test(d.fen)){postMessage({id:d?.id,error:'Invalid position'});return}
 job={id:d.id,fen:d.fen,ms:clamp(d.ms,250,5000,1000),multiPV:clamp(d.multiPV,1,5,3)};
 if(engine){start();return}try{const wasm='https://cdn.jsdelivr.net/npm/stockfish@18.0.8/bin/stockfish-18-lite-single.wasm';engine=new Worker('stockfish67-loader.js#'+encodeURIComponent(wasm));engine.onerror=()=>fail('NNUE unavailable');engine.onmessage=event=>{for(const line of String(event.data).split(/\r?\n/))handle(line)};startupTimer=setTimeout(()=>fail('NNUE startup timeout'),25000);send('uci')}catch(err){fail(String(err.message||err))}
};
