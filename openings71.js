/* Curated instructional opening lines, not a statistical game database. */
(function(root){
 const lines=[
 ['Italian Game','e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d4','Develop pieces quickly and fight for the center.'],
 ['Ruy Lopez','e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O','Pressure the knight that defends the e5 pawn.'],
 ['Scotch Game','e4 e5 Nf3 Nc6 d4 exd4 Nxd4','Open the center early and develop actively.'],
 ['Petrov Defense','e4 e5 Nf3 Nf6 Nxe5 d6 Nf3 Nxe4','Counterattack in the center instead of defending e5.'],
 ['Sicilian Defense','e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3','Create an asymmetric pawn structure.'],
 ['Sicilian: Najdorf','e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6','Prepare queenside expansion and prevent Nb5.'],
 ['French Defense','e4 e6 d4 d5 Nc3 Nf6','Challenge the white center with a solid pawn chain.'],
 ['Caro-Kann Defense','e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5','Develop the light-square bishop outside the pawn chain.'],
 ['Scandinavian Defense','e4 d5 exd5 Qxd5 Nc3 Qa5','Contest the center immediately.'],
 ['Queen’s Gambit','d4 d5 c4 e6 Nc3 Nf6 Bg5','Challenge the d5 pawn and develop naturally.'],
 ['Slav Defense','d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4','Support d5 while keeping the light-square bishop free.'],
 ['London System','d4 d5 Nf3 Nf6 Bf4 e6 e3','Build a flexible setup with the bishop outside the pawn chain.'],
 ['King’s Indian Defense','d4 Nf6 c4 g6 Nc3 Bg7 e4 d6','Allow a broad center and prepare to challenge it.'],
 ['Nimzo-Indian Defense','d4 Nf6 c4 e6 Nc3 Bb4','Pin the knight and contest control of e4.'],
 ['English Opening','c4 e5 Nc3 Nf6 g3','Control the center from the flank.'],
 ['Réti Opening','Nf3 d5 c4','Develop flexibly and challenge the center.'],
 ['Pirc Defense','e4 d6 d4 Nf6 Nc3 g6','Develop the kingside and challenge the center later.'],
 ['Vienna Game','e4 e5 Nc3 Nf6 f4','Develop the knight and prepare a kingside pawn advance.']
 ];
 const key=fen=>fen.split(' ').slice(0,4).join(' ');
 function build(Chess){
  const map=new Map();
  for(const [name,seq,note] of lines){
   const g=new Chess();
   const tokens=seq.split(' ');
   for(let i=0;i<tokens.length;i++){
    const k=key(g.fen()),m=g.move(tokens[i]);
    if(!m)throw Error('Invalid curated line: '+name+' '+tokens[i]);
    if(!map.has(k))map.set(k,[]);
    const rows=map.get(k);
    let r=rows.find(x=>x.uci===m.from+m.to+(m.promotion||''));
    if(!r){r={uci:m.from+m.to+(m.promotion||''),san:m.san,lines:[]};rows.push(r)}
    r.lines.push({name,note});
   }
  }
  return fen=>(map.get(key(fen))||[]).map(r=>({...r,lines:r.lines.map(x=>({...x}))}));
 }
 root.CTOpening71={build,count:lines.length};
})(typeof self!=='undefined'?self:globalThis);
