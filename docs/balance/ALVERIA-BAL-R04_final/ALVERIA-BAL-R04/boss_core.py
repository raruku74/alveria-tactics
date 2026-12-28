"""ボス戦の厳密計算。r03 の boss_paths / boss_turn と同じ考え方に、盾の軽減・届く枠・複数ターンを足した。"""
import itertools
from collections import defaultdict
from enemy_core import *
PARTY={1:('myrmidon','mercenary','soldier','fighter','archer','mage','cavalier','brawler'),**B.PARTY}
def art_ranks(lv): return 'D' if lv<12 else 'DC' if lv<18 else 'DCB' if lv<28 else 'DCBAS'
def full_ranks(lv): return '' if lv<12 else 'C' if lv<20 else 'CB'
def paths(D,a,T,art=None,hpa=None):
    """1戦闘の分岐を全部数える。[開始シールド]=[(ダメージ,残りシールド,確率)]。
    T.pas=盾が残る間だけ働くボスの固有能力（全破壊で止まる）: guard=被ダメージ倍率, no_eff=特効の×3を無効(盾は削れる), flat=被ダメージの固定減。T.no_break=盾が割れない場合の比較用"""
    dist=B.pick_dist(a,T); hp=int(np.ravel(a.u['hp'])[0]) if hpa is None else hpa; g=lambda X,k:int(np.ravel(X[k])[0])
    A=B.stat_profile(D,a,T,True,dist,a.u['hp'],T.u['hp'],0,art,True,T.weak); X_=B.stat_profile(D,T,a,False,dist,T.u['hp'],a.u['hp']); out=[]; pas=getattr(T,'pas',{}); gd=pas.get('guard',1.); fl=pas.get('flat',0); cm=D.R['critical_multiplier']; sb=D.R['shield_break_multiplier']
    up=g(A,'dmg')
    if pas.get('no_eff') and A['eff']: up=max(0,up-a.w['might']*(D.R['effective_multiplier']-1))
    up=max(0,int(up*gd+1e-9)-fl)
    for s0 in range(T.shields+1):
        st={(hp,0,s0,0):1.}
        def sw(st,X,atk):
            p=float(B.p2(g(X,'hit'))); c=g(X,'crit')/100; dm=g(X,'dmg')
            for _ in range(X['n']):
                o=defaultdict(float)
                for(x,d,q,k),pr in st.items():
                    if x<=0 or(not atk and q==0): o[x,d,q,k]+=pr; continue
                    o[x,d,q,k]+=pr*(1-p)
                    for mul,pc in((1,1-c),(cm,c)):
                        if not pc: continue
                        if atk:
                            z=int(dm*sb) if q==0 else up; hit=X['shred'] and q>0 and k<X['cap'] and not T.no_break; o[x,d+z*mul,q-hit,k+hit]+=pr*p*pc
                        else: o[max(0,x-dm*mul),d,q,k]+=pr*p*pc
                st=o
            return st
        st=sw(st,A,True)
        if X_: st=sw(st,X_,False)
        if g(A,'follow'): st=sw(st,A,True)
        elif X_ and g(X_,'follow'): st=sw(st,X_,False)
        o=defaultdict(float)
        for(x,d,q,k),pr in st.items(): o[d,q]+=pr
        out.append([(d,q,p) for(d,q),p in o.items() if p>1e-9])
    return out,dist
def options(D,T,lv,rank,full,classes,hpr=1.0):
    """{兵種:[(名前, 近接か, 分布)]}。能力は期待値で固定"""
    out={}
    for c in classes:
        u=D.unit(c,lv,'player'); L=[]; seen=set()
        for f in D.C[c]['families']:
            if f=='staff': continue
            w0=D.weapon(c,rank,f); ws=[w0]
            if full: ws+=[w for w in D.W.values() if w['family']==f and w['kind']==w0['kind'] and w['category'] in('effective','killer','brave') and w['rank'] in full_ranks(lv) and not w.get('bonus')]
            ar={k:v for k,v in D.art.items() if v['family']==f and v.get('rank','-') in art_ranks(lv)}
            for w in ws:
                for k,a in {None:None,**(ar if w['category']!='brave' else {})}.items():
                    d,dist=paths(D,B.Side(D,u,w,ctx=('moved',) if D.C[c]['movement']!='infantry' else ()),T,a,max(1,int(u['hp'][0]*hpr)))
                    key=repr([[(x,y,round(p,6)) for x,y,p in z] for z in d])
                    if (key,dist) in seen: continue
                    seen.add((key,dist)); L.append((w['name']+('＋'+a['name'] if a else ''),dist==1,d))
        out[c]=L
    return out
class DP:
    def __init__(s,T,opt): s.T=T; s.H=int(T.u['hp'][0]); s.S=T.shields; s.opt=opt; s.y=np.arange(s.H+1); s.ix={}
    def idx(s,d):
        if d not in s.ix: s.ix[d]=np.maximum(0,s.y-d)
        return s.ix[d]
    def step(s,dist,P):
        v=np.empty_like(P)
        for q in range(s.S+1):
            t=0.
            for d,q2,p in dist[q]: t=t+p*P[s.idx(d),q2]
            v[:,q]=t
        return v
    def turn(s,kmax,goal='kill',base=None,melee=9):
        """戻り値 V[(編成, 残り近接枠)] の表と、人数ごとの (最善の確率, 編成, 全編成の平均)"""
        Z=np.zeros((s.H+1,s.S+1)) if base is None else base.copy()
        if goal=='break': Z[:,0]=1
        Z[0]=1; M=min(melee,kmax); V={(frozenset(),m):Z for m in range(M+1)}; res=[]; allv=dict(V)
        for k in range(1,kmax+1):
            N={}
            for st in itertools.combinations(sorted(s.opt),k):
                fs=frozenset(st)
                for m in range(M+1):
                    if m>0 and m>=k and (fs,m-1) in N and m-1>=k: N[fs,m]=N[fs,m-1]; continue
                    b=Z.copy()   # 攻撃しない選択も許す
                    for c in st:
                        r=fs-{c}
                        for nm,me,dist in s.opt[c]:
                            if me and m==0: continue
                            b=np.maximum(b,s.step(dist,V[r,m-1 if me else m]))
                    N[fs,m]=b
            V=N; allv.update(N); vals=[(float(N[x][s.H,s.S]),sorted(x[0])) for x in N if x[1]==M]; z=max(vals); res.append((z[0],z[1],float(np.mean([v for v,_ in vals]))))
        return allv,res
    def multi(s,party,turns,melee=9):
        """同じ編成で複数ターン。割れた盾は次のターンに全部戻る（仮定）。減っただけの盾は戻らない"""
        keep=s.opt; s.opt={c:keep[c] for c in party}; base=None; out=[]
        for t in range(turns):
            _,r=s.turn(len(party),base=base,melee=melee); V=_[frozenset(party),min(melee,len(party))]; out.append(float(V[s.H,s.S])); base=V.copy(); base[1:,0]=V[1:,s.S]
        s.opt=keep; return out
