/* Shared chessboard motion and keyboard controls. Visual only; never changes game state. */
(()=>{'use strict';
const states=new WeakMap(),attached=new WeakSet();
function squares(board){return [...board.querySelectorAll('.sq[data-square]')]}
function focusBefore(board){const active=document.activeElement;return board.contains(active)?active.closest('.sq')?.dataset.square:null}
function restore(board,square){const cells=squares(board);if(!cells.length)return;const chosen=cells.find(c=>c.dataset.square===square)||cells.find(c=>c.dataset.square===board.dataset.focus92)||cells[0];for(const cell of cells)cell.tabIndex=cell===chosen?0:-1;board.dataset.focus92=chosen.dataset.square;if(square)chosen.focus({preventScroll:true})}
function attach(board){if(attached.has(board))return;attached.add(board);
 board.addEventListener('focusin',e=>{const cell=e.target.closest('.sq[data-square]');if(cell){board.dataset.focus92=cell.dataset.square;for(const c of squares(board))c.tabIndex=c===cell?0:-1}});
 board.addEventListener('keydown',e=>{const cell=e.target.closest('.sq[data-square]');if(!cell)return;const cells=squares(board),i=cells.indexOf(cell),r=Math.floor(i/8),c=i%8;let j=i;switch(e.key){case 'ArrowLeft':j=r*8+Math.max(0,c-1);break;case 'ArrowRight':j=r*8+Math.min(7,c+1);break;case 'ArrowUp':j=Math.max(0,i-8);break;case 'ArrowDown':j=Math.min(63,i+8);break;case 'Home':j=r*8;break;case 'End':j=r*8+7;break;default:return}e.preventDefault();cells[j]?.focus({preventScroll:true})})
}
function piece(cell){return cell?.querySelector('.piece,.pieceGlyph,.pieceText90,img')||null}
function animate(board,history,key,mode='slide',focus=null){
 attach(board);restore(board,focus);
 const cells=squares(board),map=new Map(cells.map((c,i)=>[c.dataset.square,{c,i}])),prior=states.get(board),seq=history.map(m=>m.from+m.to+(m.promotion||''));
 states.set(board,{seq,key,orientation:cells[0]?.dataset.square});if(!prior||prior.key!==key||prior.orientation!==cells[0]?.dataset.square||seq.length!==prior.seq.length+1||!prior.seq.every((m,i)=>m===seq[i]))return;
 if(mode==='none'||document.body.classList.contains('noMotion')||matchMedia('(prefers-reduced-motion: reduce)').matches)return;
 const m=history.at(-1),start=map.get(m.from),end=map.get(m.to);if(!start||!end)return;
 const duration=mode==='fast'?110:mode==='smooth'?260:180;
 function slide(from,to){const a=map.get(from),b=map.get(to),el=piece(b?.c);if(!a||!b||!el||!el.animate)return;const x=(a.i%8-b.i%8)*b.c.offsetWidth,y=(Math.floor(a.i/8)-Math.floor(b.i/8))*b.c.offsetHeight;
 el.classList.remove('moving','land90');if(mode==='fade')el.animate([{opacity:.25,scale:.82},{opacity:1,scale:1}],{duration,easing:'ease-out'});else el.animate([{translate:x+'px '+y+'px',opacity:.93},{translate:'0px 0px',opacity:1}],{duration,easing:'cubic-bezier(.2,.8,.25,1)'});}
 slide(m.from,m.to);
 if(m.flags?.includes('k')||m.flags?.includes('q')){const rank=m.to[1],king=m.flags.includes('k');slide((king?'h':'a')+rank,(king?'f':'d')+rank)}
 if(m.captured||m.promotion){const ring=document.createElement('span');ring.className='capture92';ring.setAttribute('aria-hidden','true');end.c.append(ring);ring.animate?.([{opacity:.7,scale:.55},{opacity:0,scale:1.35}],{duration:280,easing:'ease-out'}).finished.then(()=>ring.remove(),()=>ring.remove());setTimeout(()=>ring.remove(),350)}
}
function reset(board){states.delete(board)}
window.CTMotion92={animate,focusBefore,reset,attach};
})();