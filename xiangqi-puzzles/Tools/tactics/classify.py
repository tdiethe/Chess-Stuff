import json,glob,sys,collections
VAL=dict(r=9,c=4.5,n=4,b=2,a=2,p=1,k=100)
def parse(f):
    b={}
    for i,row in enumerate(f.split()[0].split('/')):
        x=0
        for ch in row:
            if ch.isdigit(): x+=int(ch)
            else: b[(x,9-i)]=ch; x+=1
    return b
def mv(m): return (ord(m[0])-97,int(m[1])),(ord(m[2])-97,int(m[3]))
def play(b,m): a,c=mv(m); b=dict(b); b[c]=b.pop(a); return b
red=lambda c:c.isupper()
def attacks(b,s):
    """squares this piece could capture on"""
    c=b[s].lower(); x,y=s; r=[]; inb=lambda p:0<=p[0]<9 and 0<=p[1]<10
    if c in 'rc':
        for d in ((1,0),(-1,0),(0,1),(0,-1)):
            n=0;p=(x+d[0],y+d[1])
            while inb(p):
                if p in b:
                    if n==(c=='c'): r.append(p); break
                    n+=1
                p=(p[0]+d[0],p[1]+d[1])
    elif c=='n':
        for dx,dy in ((2,1),(2,-1),(-2,1),(-2,-1),(1,2),(1,-2),(-1,2),(-1,-2)):
            leg=(x+(dx//2 if abs(dx)==2 else 0),y+(dy//2 if abs(dy)==2 else 0)); p=(x+dx,y+dy)
            if leg not in b and p in b: r.append(p)
    elif c=='p':
        f=1 if red(b[s]) else -1; ps=[(x,y+f)]
        if (y>=5)==red(b[s]): ps+=[(x+1,y),(x-1,y)]
        r=[p for p in ps if p in b]
    return [p for p in r if red(b[p])!=red(b[s])]
def between(a,b,c): return (a[0]==b[0]==c[0] and min(a[1],c[1])<b[1]<max(a[1],c[1])) or (a[1]==b[1]==c[1] and min(a[0],c[0])<b[0]<max(a[0],c[0]))
def analyse(d):
    g=d['gain']; b0=parse(d['fen'])
    # first Red capture (ply index even) that is worth a piece net and never given back
    for i in range(0,min(len(d['line']),9),2):
        if g[i+1]>=1.9 and min(g[i+1:i+8])>=1.9: break
    else: return None,'unsettled'
    if i==0: return None,'first capture'
    line=d['line'][:i+1]; bs=[b0]
    for m in line: bs.append(play(bs[-1],m))
    a,t=mv(line[0]); f,u=mv(line[-1]); victim=bs[-2].get(u)
    if not victim: return None,'no victim'
    # The idea is in the last three plies; anything before it is checks that set it up.
    m1,r,m2=line[-3:]; b0_,b1,b2=bs[-4:-1]; a1,t=mv(m1); r0,r1=mv(r); f,u=mv(m2)
    king=next(p for p,c in b1.items() if c=='k'); hit=attacks(b1,t)
    worth=[p for p in hit if VAL[b1[p].lower()]>=2]; same=f==t; mover_=b1[t].lower(); check=king in hit
    v=r0 if u==r1 else u   # where the victim stood when the idea was played
    kind=None
    if v!=u: kind='forced' if check and v not in hit else ('fork' if same and v in hit and len(worth)>1 else 'pin' if same and v in hit else None)
    elif same and v in hit and len(worth)>=2: kind='fork'
    elif same and mover_ in 'rc' and between(t,king,u) and check: kind='skewer'
    elif same and mover_ in 'rc' and r0 in hit and between(t,r0,u): kind='skewer'
    elif same and v in hit: kind='pin'
    elif not same and f in b0_ and u in attacks(b1,f) and u not in attacks(b0_,f): kind='discovered'
    net=g[i+1]
    return dict(fen=d['fen'],line=line,pv=d['line'],kind=kind,victim=victim.lower(),net=net,best=d['best'],second=d['second'],game=d['game'],pieces=len(b0),mover=b0[a].lower(),check=check),(kind or 'other')+str(len(line))
if __name__=='__main__':
    C=collections.Counter(); out=[]
    for f in sorted(glob.glob(sys.argv[1]+'/*.jsonl')):
        for l in open(f):
            r,k=analyse(json.loads(l)); C[k]+=1
            if r: out.append(r)
    print(C); json.dump(out,open(sys.argv[1]+'/classified.json','w'))
    for r in out: print(r['kind'],r['mover'],'x',r['victim'],r['net'],r['fen'],r['line'],r['best'],r['second'])
