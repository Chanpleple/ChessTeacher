/* 9.8: only same-origin, allowlisted public static assets are stored. No account or callback URLs. */
const CACHE='chessteacher-static-980',FILES=["index.html","beginner.html","training.html","studio.html","profile.html","ratings.html","localization.js","appearance65.js","appearance65.css","interface691.css","shell97.css","assets/inter.css","terms.html","privacy.html","vendor/chess-0.10.3.js","coach-worker64.js","bird-worker.js","profile69.js","progress95.js","profile95.css","network96.js","ratings68.js","offline69.js","board-controls81.js","board-motion92.js","motion92.css","competitive93.css","intelligence94.css","intelligence94.js","mistakes94.html","mistakes94.js","engine94-worker.js","stockfish67-loader.js","opening-trainer90.html","home90.js","platform90.css","icon.svg","manifest.webmanifest","online-config.js","appearance65.css?v=65","interface691.css?v=691","platform90.css?v=90","motion92.css?v=92","shell97.css?v=97","localization.js?v=69","appearance65.js?v=65","board-motion92.js?v=92","offline69.js?v=69","board-controls81.js?v=90","home90.js?v=90","localization.js?v=65","competitive93.css?v=93","intelligence94.js?v=94","intelligence94.css?v=94","profile95.css?v=95","progress95.js?v=95","profile69.js?v=95","ratings68.js?v=68","mistakes94.js?v=94","engine94-worker.js?v=94"];
const base=new URL(self.registration.scope),allowed=new Set(FILES.map(x=>new URL(x,base).href));
const safeLocal=(u,p)=>p.pathname===new URL('training.html',base).pathname&&/^\?mode=(rated|battle|rush|survival|endgame|memory|campaign)$/.test(u.search)||p.pathname===new URL('index.html',base).pathname&&/^\?beginner=(guided|solo)$/.test(u.search);
function classify(request){const u=new URL(request.url);if(request.method!=='GET'||u.origin!==base.origin||!u.pathname.startsWith(base.pathname)||request.headers.has('authorization')||request.headers.has('range'))return null;
 const p=u.pathname===base.pathname?new URL('index.html',base):u;
 if(u.hash)return null;
 const html=p.pathname.endsWith('.html');if(html&&u.search){if(!safeLocal(u,p))return null;p.search=''}if(!allowed.has(p.href))return null;
 // Versioned resources stay separate; do not collapse different query strings into one entry.
 return {url:p.href,html,versioned:!html&&!!u.search};}
function cacheable(r,url){const cc=r.headers.get('cache-control')||'',vary=r.headers.get('vary')||'',type=r.headers.get('content-type')||'';const path=new URL(url).pathname;
 if(!r.ok||r.status!==200||r.type!=='basic'||r.redirected||r.url&&new URL(r.url).origin!==base.origin||/\b(?:private|no-store)\b/i.test(cc)||/(?:\*|cookie|authorization)/i.test(vary))return false;
 if(path.endsWith('.html'))return /text\/html/i.test(type);
 if(path.endsWith('.js'))return /(?:javascript|ecmascript)/i.test(type);
 if(path.endsWith('.css'))return /text\/css/i.test(type);
 return !/text\/html/i.test(type);}
async function put(cache,url,response){if(cacheable(response,url)){try{await cache.put(url,response.clone())}catch{}}}
async function requestStatic(request){return fetch(request,{credentials:'omit',cache:'no-cache',redirect:'follow'})}
self.addEventListener('install',event=>event.waitUntil((async()=>{const cache=await caches.open(CACHE);for(let i=0;i<FILES.length;i+=6)await Promise.all(FILES.slice(i,i+6).map(async p=>{try{const u=new URL(p,base),r=await requestStatic(u.href);await put(cache,u.href,r)}catch{}}))})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{for(const k of await caches.keys())if(k.startsWith('chessteacher-static-')&&k!==CACHE)await caches.delete(k);await self.clients.claim()})()));
self.addEventListener('fetch',event=>{const target=classify(event.request);if(!target)return;event.respondWith((async()=>{const cache=await caches.open(CACHE),cached=await cache.match(target.url);
 // Explicitly versioned immutable files are cache-first within this release; HTML stays network-first.
 if(target.versioned&&cached)return cached;
 try{const response=await requestStatic(target.url);await put(cache,target.url,response);return response}
 catch{return cached||new Response('This page is unavailable offline. Connect once and reload.',{status:503,headers:{'Content-Type':'text/plain;charset=utf-8','Cache-Control':'no-store'}})}})())});
