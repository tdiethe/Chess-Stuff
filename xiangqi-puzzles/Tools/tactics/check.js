// node finalise.js <engine> <in.json> <out.json> <part> <parts>: deep check, uniqueness at every Red move, and Black's best answer to each other move
delete globalThis.fetch;
const [,,eng,inp,out,part,parts]=process.argv; const fs=require('fs');
const SF=require(eng+'/node_modules/fairy-stockfish-nnue.wasm/stockfish.js');
const parse=f=>f.split('/').map(r=>[...r].flatMap(c=>/\d/.test(c)?Array(+c).fill(''):[c])),fen=b=>b.map(r=>r.map(c=>c||'1').join('').replace(/1+/g,m=>m.length)).join('/');
const up=m=>m[0]+(+m[1]+1)+m[2]+(+m[3]+1), dn=m=>m.match(/[a-i]\d+/g).map(s=>s[0]+(+s.slice(1)-1)).join('');
const play=(b,m)=>{const n=b.map(r=>[...r]),x=c=>c.charCodeAt(0)-97;n[9-m[3]][x(m[2])]=n[9-m[1]][x(m[0])];n[9-m[1]][x(m[0])]='';return n};
SF().then(async sf=>{let L=[],want,res;sf.addMessageListener(l=>{L.push(l);if(want&&l.startsWith(want)){want=null;res()}});
 const until=(c,w)=>new Promise(r=>{L=[];want=w;res=r;sf.postMessage(c)}); await until('uci','uciok');
 for(const o of ['UCI_Variant value xiangqi','Use NNUE value false','Hash value 64'])sf.postMessage('setoption name '+o);
 const go=async(b,side,depth,k)=>{sf.postMessage('setoption name MultiPV value '+k);sf.postMessage('position fen '+fen(b)+' '+side+' - - 0 1');await until('go depth '+depth,'bestmove');
  const o={};for(const l of L){const m=l.match(/multipv (\d+) score (cp|mate) (-?\d+).* pv (.*)/);if(m)o[m[1]]={s:m[2]==='cp'?+m[3]:(m[3]>0?30000-m[3]:-30000-m[3]),pv:m[4].trim().split(' ').map(dn)}}return Object.values(o)};
 const all=JSON.parse(fs.readFileSync(inp)).filter(d=>d.kind&&d.line.length<=5).filter((_,i)=>i%parts==part),keep=[];
 for(const d of all){let b=parse(d.fen.split(' ')[0]),ok=true,why='';d.replies=[];
  for(let i=0;i<d.line.length&&ok;i++){ if(i%2===0){
     if(i===0){const r=await go(b,'w',16,2); d.best=r[0].s; d.second=r[1]?r[1].s:-9999;
       if(r[0].pv[0]!==d.line[0]||r[0].s>20000||r[0].s<200||d.second>150||r[0].s-d.second<150){ok=false;why='first';break}}
     const w=await go(b,'w',i?12:9,120), me=w.find(x=>x.pv[0]===d.line[i]); if(!me||(i&&(me.s<w[0].s-120||w[0].s>20000||me.s<180))){ok=false;why='later '+i;break}
     // Later moves that keep the win are left out, so the app doesn't call them mistakes.
     const m={};for(const x of w)if(x.pv[0]!==d.line[i]&&x.pv[1]&&(i===0||x.s<Math.min(150,me.s-150)))m[x.pv[0]]=x.pv[1]; d.replies.push(m)}
    else{const r=await go(b,'b',14,1);if(r[0].pv[0]!==d.line[i]){d.changed=true; const v=await go(play(b,d.line[i]),'w',12,1); if(-r[0].s+80<v[0].s*1){ok=false;why='defence '+i+' '+(-r[0].s)+' '+v[0].s}}}
    b=play(b,d.line[i])}
  if(ok)keep.push(d);else console.log('drop',why,d.kind,d.fen)}
 fs.writeFileSync(out,JSON.stringify(keep));console.log('kept',keep.length,'of',all.length);process.exit(0)});
