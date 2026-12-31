// node mine.js <engine dir> <seed> <seconds>  -> candidate tactics as JSON lines (Red to move)
delete globalThis.fetch;
const SF=require(process.argv[2]+'/node_modules/fairy-stockfish-nnue.wasm/stockfish.js');
let seed=(+process.argv[3]*2654435761)>>>0; const rnd=()=>{seed=(seed+0x6D2B79F5)>>>0;let t=seed;t=Math.imul(t^t>>>15,t|1);t^=t+Math.imul(t^t>>>7,t|61);return((t^t>>>14)>>>0)/4294967296};
const end=Date.now()+1000*process.argv[4];
const START='rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR';
const VAL={r:9,c:4.5,n:4,b:2,a:2,p:1,k:0};
const parse=f=>f.split('/').map(r=>[...r].flatMap(c=>/\d/.test(c)?Array(+c).fill(''):[c]));   // row 0 = rank 9
const fen=b=>b.map(r=>r.map(c=>c||'1').join('').replace(/1+/g,m=>m.length)).join('/');
const sq=s=>[9-(+s.slice(1)-1),s.charCodeAt(0)-97];
const split=m=>m.match(/[a-i]\d+/g);
const play=(b,m)=>{const [a,c]=split(m).map(sq);const n=b.map(r=>[...r]);const cap=n[c[0]][c[1]];n[c[0]][c[1]]=n[a[0]][a[1]];n[a[0]][a[1]]='';return [n,cap]};
const swap=b=>[...b].reverse().map(r=>[...r].reverse().map(c=>c&&(c===c.toUpperCase()?c.toLowerCase():c.toUpperCase())));
const swapMove=m=>split(m).map(s=>{const [r,f]=sq(s);return String.fromCharCode(97+8-f)+(r+1)}).join('');
const mine0=m=>split(m).map(s=>s[0]+(+s.slice(1)-1)).join('');
const mat=(b,p)=>b.flat().reduce((t,c)=>t+(c?VAL[c.toLowerCase()]*(((c<'a')===p)?1:-1):0),0);
SF().then(async sf=>{
 let L=[],want,res; sf.addMessageListener(l=>{L.push(l);if(want&&l.startsWith(want)){want=null;res()}});
 const until=(c,w)=>new Promise(r=>{L=[];want=w;res=r;sf.postMessage(c)});
 await until('uci','uciok'); for(const o of ['UCI_Variant value xiangqi','Use NNUE value false','Hash value 32']) sf.postMessage('setoption name '+o);
 let pv=0; const go=async(b,w,depth,k)=>{ if(pv!==k){sf.postMessage('setoption name MultiPV value '+k);pv=k}
  sf.postMessage('position fen '+fen(b)+(w?' w':' b')+' - - 0 1'); await until('go depth '+depth,'bestmove');
  const out={}; for(const l of L){const m=l.match(/multipv (\d+) score (cp|mate) (-?\d+).* pv (.*)/); if(m) out[m[1]]={s:m[2]==='cp'?+m[3]:(m[3]>0?30000-m[3]:-30000-m[3]),pv:m[4].trim().split(' ')}}
  return Object.values(out)};
 let games=0,pos=0,hits=0,found=0;
 while(Date.now()<end){ games++; let b=parse(START),w=true,prev=0,cool=0;
  for(let ply=0;ply<140&&Date.now()<end;ply++){ const r=await go(b,w,7,2); pos++; if(!r.length||Math.abs(r[0].s)>1500) break;
   // The opponent has just slipped: one move wins, the next best doesn't.
   if(ply>8&&r.length>1&&r[0].s>=250&&r[0].s<20000&&r[0].s-r[1].s>=200&&-prev<120&&cool<=0){ hits++;
     const v=await go(b,w,12,2);
     if(v[0].s>=250&&v[0].s<20000&&v[0].pv[0]===r[0].pv[0]&&v[0].s-v[1].s>=200&&v[1].s<150){ found++; cool=4;
       const q=w?b:swap(b), line=v[0].pv.map(m=>w?m:swapMove(m)); let x=q,g=[mat(q,true)]; for(const m of line){x=play(x,m)[0];g.push(mat(x,true))}
       console.log(JSON.stringify({fen:fen(q)+' w',line:line.map(mine0),gain:g.map(y=>y-g[0]),best:v[0].s,second:v[1].s,before:-prev,game:process.argv[3]+'-'+games})) } }
   cool--; prev=r[0].s; const o=await go(b,w,ply<10?4:2,ply<10?6:24), noise=ply<10?50:60; let pick=o[0],bs=-1e9; for(const c of o){const t=c.s+rnd()*noise*2; if(t>bs){bs=t;pick=c}}
   b=play(b,pick.pv[0])[0]; w=!w; } }
 console.error(`seed ${process.argv[3]}: games ${games} positions ${pos} hits ${hits} kept ${found}`); process.exit(0)});
