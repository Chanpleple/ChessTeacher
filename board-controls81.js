/* Local board annotations. Nothing here is sent to opponents. */
(()=> {
 const NS='http://www.w3.org/2000/svg', files='abcdefgh';
 function install(board, options={}) {
  if(!board || board.dataset.marks81) return;
  board.dataset.marks81='1';
  board.style.position='relative';
  const layer=document.createElementNS(NS,'svg');
  layer.setAttribute('viewBox','0 0 8 8');layer.setAttribute('aria-hidden','true');
  Object.assign(layer.style,{position:'absolute',inset:'0',width:'100%',height:'100%',pointerEvents:'none',zIndex:'6',overflow:'hidden'});
  const marks=new Map();let drag=null;
  const shape=(tag,attrs)=>{const el=document.createElementNS(NS,tag);for(const [k,v] of Object.entries(attrs))el.setAttribute(k,String(v));return el};
  const getSquare=(x,y)=>{const el=document.elementFromPoint(x,y)?.closest('[data-square]');return el&&board.contains(el)?el.dataset.square:null};
  const point=s=>{const cells=Array.from(board.querySelectorAll('.sq[data-square]'));const i=cells.findIndex(el=>el.dataset.square===s);return i<0?null:[i%8+.5,Math.floor(i/8)+.5]};
  const color=(e,arrow)=>e.shiftKey?'#53bb70':e.altKey?'#439cf2':e.ctrlKey?(arrow?'#e65353':'#f1c84b'):(arrow?(window.ctArrowColor90||'#f1b83d'):'#e65353');
  function paint(m,preview=false){
   const a=point(m.from),b=point(m.to);if(!a||!b)return;
   if(m.from===m.to){layer.append(shape('rect',{x:a[0]-.5,y:a[1]-.5,width:1,height:1,fill:m.color,opacity:'.48'}));return}
   const dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy),ux=dx/len,uy=dy/len;
   const start=[a[0]+ux*.12,a[1]+uy*.12], tip=[b[0]+ux*.22,b[1]+uy*.22], base=[tip[0]-ux*.39,tip[1]-uy*.39];
   const g=shape('g',{opacity:preview?'.56':'.83'});
   const path=(Math.abs(dx)===2&&Math.abs(dy)===1)?'M '+start.join(' ')+' L '+(b[0]-ux*.32)+' '+a[1]+' L '+base.join(' '):(Math.abs(dx)===1&&Math.abs(dy)===2)?'M '+start.join(' ')+' L '+a[0]+' '+(b[1]-uy*.32)+' L '+base.join(' '):'M '+start.join(' ')+' L '+base.join(' ');
   g.append(shape('path',{d:path,stroke:m.color,'stroke-width':'.16','stroke-linecap':'round','stroke-linejoin':'round',fill:'none'}));
   g.append(shape('polygon',{points:[tip,[base[0]-uy*.22,base[1]+ux*.22],[base[0]+uy*.22,base[1]-ux*.22]].map(p=>p.join(',')).join(' '),fill:m.color}));layer.append(g);
  }
  function draw(){if(layer.parentNode!==board)board.append(layer);layer.replaceChildren();for(const m of marks.values())paint(m);if(drag?.to&&drag.from!==drag.to)paint({from:drag.from,to:drag.to,color:drag.color},true)}
  function clear(){marks.clear();drag=null;draw()}
  const observe=new MutationObserver(()=>{if(layer.parentNode!==board){if(board.querySelector('.sq[data-square]'))draw()}});observe.observe(board,{childList:true});
  board.addEventListener('contextmenu',e=>e.preventDefault());
  board.addEventListener('pointerdown',e=>{if(e.button===0){clear();return}if(e.button!==2)return;const s=getSquare(e.clientX,e.clientY);if(!s)return;e.preventDefault();drag={from:s,to:s,id:e.pointerId,x:e.clientX,y:e.clientY,color:color(e,true),squareColor:color(e,false),modified:e.ctrlKey||e.altKey||e.shiftKey};try{board.setPointerCapture(e.pointerId)}catch{}},true);
  board.addEventListener('pointermove',e=>{if(!drag||drag.id!==e.pointerId)return;drag.to=getSquare(e.clientX,e.clientY);draw()});
  board.addEventListener('pointerup',e=>{if(!drag||drag.id!==e.pointerId)return;const d=drag;drag=null;e.preventDefault();const to=getSquare(e.clientX,e.clientY);if(!to){draw();return}if(to===d.from&&!d.modified&&options.rightSquare?.(to)){draw();return}const key=d.from+'>'+to, c=to===d.from?d.squareColor:d.color;if(marks.get(key)?.color===c)marks.delete(key);else marks.set(key,{from:d.from,to,color:c});draw()});
  board.addEventListener('pointercancel',()=>{drag=null;draw()});board.addEventListener('lostpointercapture',()=>{if(drag){drag=null;draw()}});
  document.addEventListener('keydown',e=>{if(e.key==='Escape')clear()});
  draw();return {clear,arrow(from,to,color='#f1b83d'){if(!/^[a-h][1-8]$/.test(from)||!/^[a-h][1-8]$/.test(to)||from===to)return;marks.set(from+'>'+to,{from,to,color});draw()}};
 }
 window.CTBoardMarks81={install};
 function start(){const board=document.getElementById('board');if(board)window.ctMarks81=install(board,{rightSquare:s=>window.ctRightSquare81?.(s)===true})}
 if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start,{once:true});else start();
})();
