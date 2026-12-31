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

 const inCheck=(b,red)=>{ // is this side's general attacked?
  const K=red?'K':'k', own=c=>c&&((c<'a')===red); let kr,kf; b.forEach((r,i)=>r.forEach((c,j)=>{if(c===K){kr=i;kf=j}}));
  const is=(c,t)=>c&&!own(c)&&c.toLowerCase()===t, at=(r,f)=>r>=0&&r<10&&f>=0&&f<9?b[r][f]:'';
  for(const [dr,df] of [[1,0],[-1,0],[0,1],[0,-1]]){let n=0;for(let r=kr+dr,f=kf+df;r>=0&&r<10&&f>=0&&f<9;r+=dr,f+=df){const c=b[r][f];if(!c)continue;if(n===0&&(is(c,'r')||is(c,'k')))return true;if(n===1&&is(c,'c'))return true;if(++n>1)break}}
  for(const [dr,df] of [[2,1],[2,-1],[-2,1],[-2,-1],[1,2],[1,-2],[-1,2],[-1,-2]]) if(is(at(kr+dr,kf+df),'n')&&!at(kr+Math.sign(dr),kf+Math.sign(df))) return true;
  return is(at(kr,kf+1),'p')||is(at(kr,kf-1),'p')||is(at(kr+(red?-1:1),kf),'p')};
 const ri=n=>Math.floor(rnd()*n), pick=a=>a[ri(a.length)];
 const ADV=[[9,3],[9,5],[8,4],[7,3],[7,5]], ELE=[[9,2],[9,6],[7,0],[7,4],[7,8],[5,2],[5,6]];
 let tried=0,found=0; const seen=new Set();
 while(Date.now()<end){ const b=Array.from({length:10},()=>Array(9).fill('')); let ok=true;
  const put=(c,r,f)=>{if(b[r][f])ok=false;else b[r][f]=c};
  put('K',7+pick([2,2,2,1]),3+ri(3)); put('k',pick([0,0,0,1]),3+ri(3));
  for(const c of pick(['C','CN','CB','CP','RC','CC','RN','NP','CCN','RCN','CNP'].map(x=>x.replace('B','')))) c==='P'?put('P',ri(5),ri(9)):put(c,ri(10),ri(9));
  for(const c of pick(['r','rn','rc','nc','nn','cc','rp','n','c','np','cp'])) c==='p'?put('p',5+ri(5),ri(9)):put(c,ri(10),ri(9));
  for(const [c,L,red] of [['A',ADV,1],['a',ADV,0],['B',ELE,1],['b',ELE,0]]) for(let k=ri(3);k>0;k--){const [r,f]=pick(L);put(c,red?r:9-r,f)}
  if(!ok||inCheck(b,true)||inCheck(b,false)) continue;
  const kf=[0,1].map(x=>b.flat().indexOf(x?'K':'k')); if(kf[0]%9===kf[1]%9){let n=0;for(let i=kf[0]+9;i<kf[1];i+=9)if(b.flat()[i])n++;if(!n)continue}
  tried++; const r=await go(b,true,8,2); if(r.length<2||r[0].s<200||r[0].s>20000||r[0].s-r[1].s<200) continue;
  const v=await go(b,true,14,2); if(!v[1]||v[0].pv[0]!==r[0].pv[0]||v[0].s<200||v[0].s>20000||v[0].s-v[1].s<200) continue;
  const line=v[0].pv; let x=b,g=[mat(b,true)]; for(const m of line){x=play(x,m)[0];g.push(mat(x,true))} g=g.map(y=>y-g[0]);
  const t=play(b,line[0])[1]; if(Math.max(...g.slice(0,8).filter((_,i)=>i%2===0))<1.9) continue;
  if(g[1]>=2||v[1].s>150||(sq(split(line[0])[0]).reduce((x,i)=>x[i],b)==='R'&&rnd()<.7)) continue; // only takes what was already hanging
  const id=fen(b); if(seen.has(id)) continue; seen.add(id);
  found++; console.log(JSON.stringify({fen:fen(b)+' w',line:line.map(mine0),gain:g,best:v[0].s,second:v[1].s,firstCapture:t,game:'s'+process.argv[3]+'-'+tried})) }
 console.error(`sparse seed ${process.argv[3]}: tried ${tried} kept ${found}`); process.exit(0)});
