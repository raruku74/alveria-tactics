#!/usr/bin/env python3
"""ALVERIA-BAL-R03 戦闘バランス検証シミュレーター
classes_master.json と weapons_items_master.json を読み、模擬戦と資金繰りの試算を回す。
  python3 balance_sim.py                         # このフォルダの最終版を監査
  python3 balance_sim.py --data draft_v0         # 調整前を監査
  python3 balance_sim.py --trials 5000 --seed 20261225 --out results_final.json
  python3 balance_sim.py --variant mid           # 手槍・手斧・メティオの中間案（extreme=極端案、既定は稼働中の値）
  python3 balance_sim.py --core                  # A〜Dの25項目だけ（速い）
  python3 balance_sim.py --duel myrmidon fighter --lv 10     # 1組だけ見る
必要: Python 3.10以上、numpy。式は確定仕様のまま（変更なし）。"""
import argparse,json,os,sys,math,itertools,zlib
from collections import defaultdict
from functools import lru_cache
import numpy as np
HERE=os.path.dirname(os.path.abspath(__file__))
S=('hp','str','mag','skl','spd','lck','def','res')
RANK='EDCBAS'
BANDS={'Lv1':(1,1),'Lv10':(10,1),'Lv20':(20,2),'Lv35':(35,3)}
STD={'Lv1':'D','Lv10':'D','Lv20':'C','Lv35':'B'}
FOES={1:('mercenary','soldier','fighter','archer'),2:('hero','halberdier','warrior','sniper'),3:('champion','holy_lancer','axe_hero','divine_archer')}
EVADE={1:('myrmidon','samurai','pegasus_knight','thief'),2:('swordmaster','kengo','falcon_knight','rogue'),3:('sword_saint','sword_saint_east','divine_pegasus','spy')}
ARMOR={1:('armor_knight',),2:('general','shield_bearer'),3:('marshal','fortress_knight')}
PEG={1:('pegasus_knight',),2:('falcon_knight','dark_pegasus'),3:('divine_pegasus','night_sky_knight')}
FOREST=(20,1)
def rnd(x): return np.floor(np.asarray(x,float)+.5).astype(np.int64)

class Data:
    def __init__(s,path):
        c=json.load(open(os.path.join(path,'classes_master.json'))); w=json.load(open(os.path.join(path,'weapons_items_master.json')))
        s.path=path; s.C=c['classes']; s.K=c['skills']; s.ref=c['reference_units']; s.W=w['weapons']; s.A=w['accessories']; s.I=w['items']; s.R=w['_meta']['battle_rules']; s.eco=w['_meta']['economy']; s.art=w.get('combat_arts',{}); s.cand={k:v for k,v in w['_meta'].get('candidates',{}).items() if isinstance(v,dict) and 'weapons' in v}; s.variant='current'; s.ev={}; s.meta=c['_meta']; s.staff=w['_meta']['staff_hit_formula']['formula']
        for i,x in s.W.items(): x['id']=i
        s.growth_mult=1.0; s._m={}
    def use(s,v):
        """武器の案を切り替える。current=JSON本体（稼働中の値）、mid=中間案、extreme=極端案"""
        if v!='current':
            if v not in s.cand: sys.exit(f'案 {v} がない: current, '+', '.join(s.cand))
            for i,p in s.cand[v]['weapons'].items(): s.W[i]={**s.W[i],**p}
        s.variant=v; return s
    # ---- 能力 ----
    def growth(s,cid):
        g=s.C[cid]['aptitude']; t=s.ref['personal_growth_by_aptitude']; v={k:t.get(k,t['stat'])[g[k]] for k in S}
        f=s.ref['personal_growth_total']/sum(v.values()); return {k:v[k]*f for k in S}
    def path_of(s,cid,lv):
        """[(兵種, 開始Lv, 終了Lv)] 上級はLv15、最上級はLv30で昇格と仮定"""
        p=[cid]
        while s.C[p[0]]['promotes_from']: p.insert(0,s.C[p[0]]['promotes_from'][0])
        st={0:1,1:1,2:15,3:30}; seg=[]
        for i,x in enumerate(p):
            a=st[s.C[x]['tier']] if i else 1; b=min(lv,st[s.C[p[i+1]]['tier']]) if i<len(p)-1 else lv
            seg.append((x,a,max(a,b)))
        return seg
    def unit(s,cid,lv,side='player',N=None,rng=None):
        key=(cid,lv,side,s.growth_mult)
        if N is None and key in s._m: return s._m[key]
        e=s.ref['enemy']; pb=s.ref['player_personal_base'] if side=='player' else e['personal_base']
        pg=s.growth(cid); mult=1.0 if side=='player' else e['growth_rate']*s.growth_mult
        seg=s.path_of(cid,lv); final=s.C[cid]; o={}
        for k in S:
            gain=np.zeros(N) if N else 0.; exp=0.
            for x,a,b in seg:
                r=(pg[k]*mult*(e['luck_growth_rate'] if side!='player' and k=='lck' else 1)+s.C[x]['growth_bonus'][k])/100
                if N and exp>0 and k in s.C[x]['key_stats']: gain=np.maximum(gain,math.floor(exp-2+.5))   # 昇格時の最低保証 期待値-2（採用候補）
                exp+=r*(b-a)
                if N: gain=gain+(rng.binomial(b-a,min(r,1),N) if b>a else 0)
                cap=s.C[x]['stat_caps'][k]-s.C[x]['base_stats'][k]-pb[k]
                if N: gain=np.minimum(gain,cap)
                exp=min(exp,cap)
            v=final['base_stats'][k]+pb[k]+(gain if N else exp)
            o[k]=np.maximum(rnd(v) if N else rnd([v]),0 if k!='hp' else 1)
        o['cls']=cid; o['maxhp']=o['hp']
        if N is None: s._m[key]=o
        return o
    def weapon(s,cid,band,fam=None):
        """その帯の標準武器。兵種の先頭の武器種、稀に持てない場合は1つ下"""
        c=s.C[cid]; fam=fam or next(f for f in c['families'] if f!='staff') if any(f!='staff' for f in c['families']) else None
        if fam is None: return None
        for r in RANK[RANK.index(STD[band])::-1]:
            for i,w in s.W.items():
                if w['family']==fam and w['rank']==r and w['category']=='standard' and not (w.get('bonus') and i in('katana','naginata','yumi')) and 'naginata' not in i and 'katana' not in i and 'yumi' not in i: return w
        return s.W[{'crossbow':'iron_crossbow'}.get(fam,'iron_sword')]

@lru_cache(None)
def _tab():
    a=np.add.outer(np.arange(100),np.arange(100)).ravel(); return np.array([(a<2*h).mean() for h in range(101)])
def p2(h): return _tab()[np.clip(h,0,100)]

class Side:
    """戦う側1人。ctx: 有効にする状況条件の集合、extra: 自由スキルID、acc: 装飾品ID"""
    def __init__(s,D,u,w,ctx=(),terrain=(0,0),extra=(),acc=None):
        s.D=D; s.u=u; s.w=w; s.ctx=set(ctx); s.ter=terrain; s.c=D.C[u['cls']]; s.sk=[s.c['class_skill'],*extra]; s.acc=D.A[acc] if acc else {}
        s.b=defaultdict(int)
        for src in((w or {}).get('bonus',{}),s.acc.get('bonus',{})):
            for k,v in src.items(): s.b[k]+=v
        s.deb=defaultdict(int)
    def st(s,k): return np.maximum(s.u[k]+s.b.get(k,0)-s.deb.get(k,0),0)
    def aspd(s):
        wt=(s.w['weight'] if s.w else 0)+s.acc.get('weight',0); return s.st('spd')-np.maximum(0,wt-s.st('str')//5)
    def mods(s,foe,init,dist,hp):
        m=defaultdict(int); m['_av']=[]
        for sid in s.sk:
            k=s.D.K[sid]
            for e in[k,*k.get('extra_effects',[])]:
                c=e['condition']
                on={'always':True,'initiating':init,'defending':not init,'hp_above_half':hp*2>=s.u['maxhp'],'hp_below_half':hp*2<=s.u['maxhp'],'on_terrain':s.ter!=(0,0),
                    'range_2_plus':dist>=2,'vs_armor':'armor' in foe.c['traits'],'vs_magic':bool(foe.w and foe.w['kind']=='magic'),'moved_3':init and 'moved' in s.ctx}.get(c,c in s.ctx)
                if on is False: continue
                for q,v in e.get('bonus',{}).items():
                    m[q]=m[q]+np.where(on,v,0)
                    if q=='avoid': m['_av'].append(np.where(on,v,0))
        return m

def tri(D,a,b):
    if not a or not b: return 0
    g=D.R['groups']; fa,fb=a['family'],b['family']
    for t in D.R['triangles']:
        for x,y in((fa,fb),(g.get(fa,fa),g.get(fb,fb))):
            if x in t and y in t and x!=y: return 1 if t[(t.index(x)+1)%3]==y else -1
    return 0
def bonus_avoid(D,d,md):
    """スキルと装備の回避ボーナスの合計。地形回避・速さ・幸運は別枠で、ここには入らない（stat_profile で別に足す）。on_terrain 条件のスキルはスキル扱い。D.ev は回避対策の案（既定は空＝今の仕様どおり）"""
    g=d.b.get('avoid',0); e=D.ev; t=md['avoid']+g
    if 'skill_scale' in e: t=np.floor(md['avoid']*e['skill_scale']+.5)+g
    if 'best_only' in e: t=np.maximum.reduce([np.asarray(x) for x in[*md['_av'],g,0]])
    if 'cap' in e: t=np.minimum(t,e['cap'])
    if e: t=np.asarray(t).astype(np.int64)
    return t-e.get('tired',0)*min(getattr(d,'seq',0),e.get('tired_max',4))+(e.get('forest',0) if d.ter[0] else 0)
def stat_profile(D,a,d,init,dist,hpa,hpd,height=0,art=None,boss=False,weak=()):
    w=a.w
    if not w or w['kind'] not in('physical','magic') or not(w['min']<=dist<=w['max']): return None
    ma=a.mods(d,init,dist,hpa); md=d.mods(a,not init,dist,hpd); t=tri(D,w,d.w); mg=w['kind']=='magic'
    guard=d.acc.get('guard'); eff=any(e in d.c['traits'] and e!=guard for e in w.get('effective',()))
    mt=w['might']*(D.R['effective_multiplier'] if eff else 1)+t*D.R['triangle_might']+(w.get('stationary_might',0) if 'stationary' in a.ctx else 0)+(art['might'] if art else 0)
    dv=(d.st('res')+md['res']) if mg else (d.st('def')+md['def']+d.ter[1])
    if w.get('pierce'): dv=dv-np.floor(dv*w['pierce'])
    dmg=np.maximum(0,a.st('mag' if mg else 'str')+mt+ma['might']+(D.R['high_damage'] if height>0 else 0)-dv)
    hit=w['hit']+a.st('skl')*2+a.st('lck')//2+t*D.R['triangle_hit']+ma['hit']+a.b.get('hit',0)+D.ev.get('hit',0)+(art['hit'] if art else 0)+(D.R['high_hit'] if height>0 else D.R['low_hit'] if height<0 else 0)
    asd=d.aspd()+md['as']; hit=np.clip(hit-(asd*2+d.st('lck')+d.ter[0]+bonus_avoid(D,d,md)),D.ev.get('floor',0),100)
    cr=np.zeros(1,int) if w.get('no_crit') else np.clip(w['crit']+a.st('skl')//2+ma['crit']+a.b.get('crit',0)+(art['crit'] if art else 0)-d.st('lck')-md['crit_avoid'],0,100)
    fol=(a.aspd()+ma['as']>=asd+D.R['double_threshold'])&(not w.get('no_follow'))&(art is None)
    return dict(dmg=dmg,hit=hit,crit=cr,follow=fol,n=2 if init and w.get('double_initiation') and not art else 1,brk=(t>0 or eff) and not d.c.get('break_immune') and not boss,shred=boss and (t>0 or eff or w['family'] in weak or bool(art and 'art' in weak)),cap=w.get('shield_cap',D.ev.get('shield_cap',99)),drain=w.get('drain',0),eff=eff,tri=t)
def pick_dist(a,d):
    r=[x for x in range(a.w['min'],min(a.w['max'],10)+1)]
    if d.w and d.w['kind'] in('physical','magic'):
        f=[x for x in r if not d.w['min']<=x<=d.w['max']]
        if f: return f[0]
    return r[0]
def fight(D,a,d,N,rng,hpa=None,hpd=None,broken=None,dist=None,height=0,asleep=None,art=None,sh=None,weak=()):
    """N回分をまとめて1戦闘。戻り値: dict(hpa,hpd,broken_d,broken_a,swA,swD,hitsD)。art=戦技、sh=ボスdの残りシールド、weak=ボスの弱点"""
    ha=np.broadcast_to(a.u['hp'] if hpa is None else hpa,N).astype(np.int64).copy(); hd=np.broadcast_to(d.u['hp'] if hpd is None else hpd,N).astype(np.int64).copy()
    dist=dist or pick_dist(a,d); A=stat_profile(D,a,d,True,dist,ha,hd,height,art,sh is not None,weak); B=stat_profile(D,d,a,False,dist,hd,ha,-height)
    bd=np.zeros(N,bool) if broken is None else np.broadcast_to(broken,N).copy(); nbd=np.zeros(N,bool); nba=np.zeros(N,bool)
    if asleep is not None: bd=bd|asleep; A=dict(A,hit=np.where(asleep,np.clip(A['hit']+d.aspd()*2+d.st('lck'),0,100),A['hit']))
    swA=np.zeros(N,int); swD=np.zeros(N,int); hits=np.zeros(N,int); boss=sh is not None; sh=np.broadcast_to(sh if boss else 1,N).astype(int).copy(); cut=np.zeros(N,int)
    def swing(X,atk,mask):
        nonlocal ha,hd,bd,nbd,nba,swA,swD,hits,sh,cut
        for _ in range(X['n']):
            m=mask&(ha>0)&(hd>0)
            if not atk: m=m&~bd&(sh>0)
            h=m&(rng.integers(0,100,N)+rng.integers(0,100,N)<2*X['hit']); c=h&(rng.integers(0,100,N)<X['crit'])
            base=np.where(sh>0,X['dmg'],np.floor(X['dmg']*D.R['shield_break_multiplier']).astype(int)) if atk and boss else X['dmg']   # 全破壊の次の一撃から1.5倍
            dm=np.where(h,base*np.where(c,D.R['critical_multiplier'],1),0)
            if atk:
                if X['drain']: ha=np.minimum(a.u['maxhp'],ha+np.floor(np.minimum(dm,hd)*X['drain']).astype(int))
                hd=np.maximum(0,hd-dm); swA+=m; hits+=h
                if X['brk']: bd=bd|h; nbd=nbd|h
                if boss and X['shred']: z=h&(sh>0)&(cut<X['cap']); sh=sh-z; cut=cut+z
            else:
                if X['drain']: hd=np.where(m,np.minimum(d.u['maxhp'],hd+np.floor(np.minimum(dm,ha)*X['drain']).astype(int)),hd)
                ha=np.maximum(0,ha-dm); swD+=m
                if X['brk']: nba=nba|h
    al=np.ones(N,bool)
    if A: swing(A,True,al)
    if B: swing(B,False,al)
    if A is not None: swing(A,True,al&A['follow'])
    if B: swing(B,False,al&B['follow'])
    return dict(hpa=ha,hpd=hd,broken_d=nbd,broken_a=nba,swA=swA,swD=swD,hits=hits,A=A,B=B,sh=sh)
def exact(A,B,hpa,hpd,broken=False):
    """検算用: 確率をすべて数え上げる厳密計算（能力が固定の時）"""
    g=lambda X,k:int(np.ravel(X[k])[0]); st={(hpa,hpd,broken,False):1.0}
    def sw(st,X,atk):
        p=float(p2(g(X,'hit'))); c=g(X,'crit')/100; dm=g(X,'dmg')
        for _ in range(X['n']):
            o=defaultdict(float)
            for(x,y,b,f),q in st.items():
                if x<=0 or y<=0 or(not atk and b): o[x,y,b,f]+=q; continue
                o[x,y,b,f]+=q*(1-p)
                for mul,pc in((1,1-c),(3,c)):
                    if pc: o[(x,max(0,y-dm*mul),b or X['brk'],f) if atk else (max(0,x-dm*mul),y,b,f)]+=q*p*pc
            st=o
        return st
    if A: st=sw(st,A,True)
    if B: st=sw(st,B,False)
    if A and g(A,'follow'): st=sw(st,A,True)
    if B and g(B,'follow'): st=sw(st,B,False)
    return st
def gang(D,target,foes,N,rng,asleep=None,counter=True):
    """敵フェイズ: foes が順番に target を攻撃する。ブレイクは次の1戦闘まで、弱体は最大値を優先して残る"""
    hp=np.broadcast_to(target.u['hp'],N).astype(np.int64).copy(); br=np.zeros(N,bool); dealt=np.zeros(N); hits=np.zeros(N,int); kills=np.zeros(N,int); sw=np.zeros(N,int)
    target.deb=defaultdict(int)
    for q,f in enumerate(foes):
        target.seq=q; o=fight(D,f,target,N,rng,hpd=hp,broken=br,asleep=asleep)
        if asleep is not None: asleep=asleep&(o['hits']==0)
        hp=o['hpd']; br=o['broken_d']; dealt+=np.broadcast_to(f.u['hp'],N)-o['hpa']; hits+=o['hits']; kills+=o['hpa']<=0; sw+=o['swD']
        for k,v in f.w.get('debuff',{}).items(): target.deb[k]=np.maximum(target.deb[k],np.where(o['hits']>0,v,0))
    target.deb=defaultdict(int); target.seq=0
    return dict(hp=hp,dead=hp<=0,dealt=dealt,hits=hits,kills=kills,sw=sw)

def staff_hit(D,w,a,d):
    """妨害杖の表示命中。仕様に式がないので提案の式。最初の案は 杖の命中+技-魔防x3"""
    if '上限80' in D.staff:
        if D.cand and not D.cand.get(D.variant,{}).get('staff_formula'): return np.array([w['hit']])   # 現行: 式がないので杖の命中をそのまま使う
        return np.clip(w['hit']+(a.st('mag')-d.st('res'))*4,0,80)
    return np.clip(w['hit']+a.st('skl')-d.st('res')*3,0,100)

class Audit:
    def __init__(s,D,N,seed,grow='random'): s.D=D; s.N=N; s.seed=seed; s.grow=grow; s.cache={}; s.core=False
    def rng(s,*k): return np.random.default_rng([s.seed,zlib.crc32(repr(k).encode())])
    def side(s,cid,band,who='player',w=None,**kw):
        lv,_=BANDS[band]; key=(cid,band,who)
        if key not in s.cache: s.cache[key]=s.D.unit(cid,lv,who,s.N,s.rng('unit',*key)) if s.grow=='random' else s.D.unit(cid,lv,who)
        c=s.D.C[cid]; ctx=set(kw.pop('ctx',()))
        if who=='enemy' or kw.pop('mobile',True): ctx|={'moved'} if c['movement']!='infantry' else set()
        return Side(s.D,s.cache[key],w if w is not None else s.D.weapon(cid,band),ctx=ctx,**kw)
    def foes(s,band,idx=(0,1,2,3)): t=BANDS[band][1]; return [s.side(FOES[t][i],band,'enemy') for i in idx]
    def classes(s,tier,f=lambda c:True): return [i for i,c in s.D.C.items() if c['tier']==tier and i!='general_or_captain_provisional' and any(x!='staff' for x in c['families']) and f(c)]
    # ---- A 重装 ----
    def armor(s):
        R={}
        for b,(lv,t) in BANDS.items():
            r={}; ph=s.classes(t,lambda c:c['families'][0] in('sword','lance','axe') and c['line']!='重装' and c['movement'] in('infantry','cavalry','flier') and 'armor' not in c['traits'])
            z=[];ls=[];die=[];mg=[];ef=[];two=[]
            for a in ARMOR[t]:
                T=s.side(a,b)
                for e in ph:
                    E=s.side(e,b,'enemy'); P=stat_profile(s.D,E,T,True,1,E.u['hp'],T.u['hp']); z.append(float(np.mean(np.broadcast_to(P['dmg'],s.N)<=0)))
                g=gang(s.D,T,s.foes(b),s.N,s.rng('A2',b,a)); mx=T.u['maxhp']; ls.append(float(np.mean(1-g['hp']/mx))); die.append(float(g['dead'].mean()))
                m={1:'mage',2:'sage',3:'great_sage'}[t]; M=[s.side(m,b,'enemy',w=s.D.weapon(m,b,f)) for f in('fire','thunder')]
                g1=gang(s.D,T,M[:1],s.N,s.rng('A3a',b,a)); g2=gang(s.D,T,M,s.N,s.rng('A3',b,a)); mg.append(float(np.mean(1-g1['hp']/mx))); two.append(float(g2['dead'].mean()))
                x=[]
                for c,w in(({1:'mercenary',2:'hero',3:'champion'}[t],'armorslayer'),({1:'fighter',2:'warrior',3:'axe_hero'}[t],'armor_hammer')):
                    o=fight(s.D,s.side(c,b,'enemy',w=s.D.W[w]),T,s.N,s.rng('A4',b,a,w)); x.append(float(np.mean(1-o['hpd']/mx)))
                ef.append(np.mean(x))
            R[b]=dict(zero_rate=np.mean(z),gang4_loss=np.mean(ls),gang4_death=max(die),mage1_loss=np.mean(mg),mage2_kill=np.mean(two),slayer_loss=np.mean(ef))
        return R
    # ---- B 回避 ----
    def evade(s):
        R={}
        for b,(lv,t) in BANDS.items():
            rows={}
            for c in EVADE[t]:
                q={}
                best=sorted([k for k,v in s.D.K.items() if v.get('kind')=='mastery' and v.get('source_class') and s.D.C[v['source_class']]['tier']<=t],key=lambda k:-sum(e.get('bonus',{}).get('avoid',0) for e in[s.D.K[k],*s.D.K[k].get('extra_effects',[])] if e['condition'] in('always','defending','on_terrain')))[:3]
                best=[k for k in best if s.D.K[k]['bonus'].get('avoid')]
                for tag,kw in(('flat',{}),('forest',dict(terrain=FOREST)),('worst',dict(terrain=FOREST,acc='avoid_ring',extra=best))):
                    T=s.side(c,b,**kw); hs=[]
                    for E in s.foes(b):
                        P=stat_profile(s.D,E,T,True,pick_dist(E,T),E.u['hp'],T.u['hp']); hs.append(float(np.mean(p2(P['hit']))))
                    g=gang(s.D,T,s.foes(b,(0,1,2,3,0)),s.N,s.rng('B',b,c,tag))
                    q[tag]=dict(hit=float(np.mean(hs)),untouched=float(np.mean(g['hits']==0)),dead=float(g['dead'].mean()),loss=float(np.mean(1-g['hp']/T.u['maxhp'])),kills=float(g['kills'].mean()))
                q['skills']=best; rows[c]=q
            av=lambda tag,k:float(np.mean([v[tag][k] for v in rows.values()]))
            x=[]
            for c in PEG[t]:
                T=s.side(c,b); E=s.foes(b,(3,))[0]; o=fight(s.D,E,T,s.N,s.rng('B5',b,c)); x.append(float(np.mean(1-o['hpd']/T.u['maxhp'])))
            R[b]=dict(rows=rows,flat_hit=av('flat','hit'),forest_hit=av('forest','hit'),forest_untouched=av('forest','untouched'),worst_hit=av('worst','hit'),worst_untouched=av('worst','untouched'),worst_untouched_max=max(v['worst']['untouched'] for v in rows.values()),flat_dead=av('flat','dead'),forest_dead=av('forest','dead'),peg_bow_loss=float(np.mean(x)))
        return R
    # ---- C 武器 ----
    def offense(s,c,b,w,targets):
        """自分から攻めた時の平均ダメージ(相手の最大HP比)と撃破率"""
        d=[];k=[]
        for t in targets:
            A=s.side(c,b,w=w); T=s.side(t,b,'enemy'); o=fight(s.D,A,T,s.N,s.rng('off',b,c,w['id'],t)); d.append(float(np.mean(1-o['hpd']/T.u['maxhp']))); k.append(float(np.mean(o['hpd']<=0)))
        return np.array(d),np.array(k)
    def weapons(s):
        W=s.D.W; R={}
        for b,(lv,t) in BANDS.items():
            if b=='Lv1': continue
            r={}; tg=s.classes(t)
            # C1 間接武器で敵フェイズを受ける
            q=[];q2=[];kk=[]
            for c,th,hi in(({1:'soldier',2:'halberdier',3:'holy_lancer'}[t],'javelin','sky_spear'),({1:'fighter',2:'warrior',3:'axe_hero'}[t],'hand_axe','storm_throw_axe'),({1:'armor_knight',2:'general',3:'marshal'}[t],'hand_axe','storm_throw_axe')):
                base=gang(s.D,s.side(c,b),s.foes(b),s.N,s.rng('C1',b,c)); g=gang(s.D,s.side(c,b,w=W[th]),s.foes(b),s.N,s.rng('C1',b,c,th)); q.append((g['dealt'].mean(),base['dealt'].mean())); kk.append(g['kills'].mean())
                if t==3: g=gang(s.D,s.side(c,b,w=W[hi]),s.foes(b),s.N,s.rng('C1',b,c,hi)); q2.append((g['dealt'].mean(),base['dealt'].mean()))
            pool=lambda q:float(sum(a for a,_ in q)/sum(b for _,b in q))   # 3兵種の合計どうしの比（反撃がほぼ0の兵種で比が暴れないように）
            r['throw_ratio']=pool(q); r['throw_kills']=float(np.mean(kk)); r['high_throw_ratio']=pool(q2) if q2 else None
            # C2 勇者系（銀と比べる。Bが使えるLv20以降）
            if t>1:
                a=[];kv=[];ks=[]
                for c,bw,sv in(({2:'hero',3:'champion'}[t],'brave_sword','silver_sword'),({2:'swordmaster',3:'sword_saint'}[t],'brave_sword','silver_sword'),({2:'halberdier',3:'holy_lancer'}[t],'brave_lance','silver_lance'),({2:'warrior',3:'axe_hero'}[t],'brave_axe','silver_axe'),({2:'sniper',3:'divine_archer'}[t],'brave_bow','silver_bow')):
                    d1,k1=s.offense(c,b,W[bw],tg); d2,k2=s.offense(c,b,W[sv],tg); a.append(d1.mean()/d2.mean()); kv.append(k1.mean()); ks.append(k2.mean())
                r.update(brave_ratio=float(np.mean(a)),brave_ratio_max=float(np.max(a)),brave_kill=float(np.mean(kv)),silver_kill=float(np.mean(ks)))
            # C3 格闘
            f=[c for c in s.classes(t) if s.D.C[c]['families'][0]=='gauntlet' or c=='warmaster']; sw={1:('myrmidon','mercenary'),2:('swordmaster','hero'),3:('sword_saint','champion')}[t]
            fd=np.mean([s.offense(c,b,s.D.weapon(c,b,'gauntlet'),tg)[0] for c in f],0); sd=np.mean([s.offense(c,b,s.D.weapon(c,b),tg)[0] for c in sw],0)
            ia=[i for i,c in enumerate(tg) if c in ARMOR[t]]; im=[i for i,c in enumerate(tg) if s.D.C[c]['families'][0] in('fire','dark','light')]
            r.update(fist_ratio=float(fd.mean()/sd.mean()),fist_vs_armor=float(fd[ia].mean()),fist_vs_mage=float(fd[im].mean()))
            # C4 遠距離魔法（敵が使い、味方の主要兵種が受ける）
            if t>1:
                one=[];three=[];full=[];rows={}
                pl={2:['swordmaster','hero','halberdier','warrior','general','paladin','falcon_knight','dragon_master','sniper','rogue','sage','bishop'],3:['sword_saint','champion','holy_lancer','axe_hero','marshal','gold_knight','divine_pegasus','divine_dragon_knight','divine_archer','spy','great_sage','saint']}[t]
                for c in pl:
                    for w,m in(('meteor',{2:'sage',3:'great_sage'}[t]),('bolting',{2:'sage',3:'great_sage'}[t]),('purge',{2:'bishop',3:'saint'}[t])):
                        T=s.side(c,b); E=s.side(m,b,'enemy',w=W[w]); P=stat_profile(s.D,E,T,True,5,E.u['hp'],T.u['hp']); dm=np.broadcast_to(P['dmg'],s.N); hh=np.broadcast_to(T.u['hp'],s.N)
                        g=gang(s.D,T,[E],s.N,s.rng('C4',b,c,w)); g3=gang(s.D,T,[E]*3,s.N,s.rng('C43',b,c,w))
                        one.append(float(np.mean(1-g['hp']/T.u['maxhp']))); three.append(float(g3['dead'].mean())); full.append(float(np.mean(dm>=hh))); rows[f'{c}|{w}']=[one[-1],three[-1],full[-1],float(g['dead'].mean())]
                r.update(siege_one=float(np.mean(one)),siege_three=float(np.mean(three)),siege_oneshot=float(np.max(full)),siege_rows=rows)
                # C5 C6 杖
                H={2:'bishop',3:'saint'}[t]; E=s.side(H,b,'enemy',w=W['sleep_staff'])
                low={2:('swordmaster','hero','halberdier','warrior','general'),3:('sword_saint','champion','holy_lancer','axe_hero','marshal')}[t]; hi={2:('bishop','falcon_knight','sorcerer'),3:('saint','divine_pegasus','druid')}[t]
                sh=lambda w,c:p2(staff_hit(s.D,W[w],E,s.side(c,b)))
                r['staff_low']={w:[float(np.mean(sh(w,c))) for c in low] for w in('sleep_staff','silence_staff','freeze_staff','draw_staff')}; r['staff_high']={w:[float(np.mean(sh(w,c))) for c in hi] for w in r['staff_low']}
                dd=[];de=[];df=[]
                for c in low:
                    T=s.side(c,b); g=s.rng('C6',b,c); sl=g.random(s.N)<np.broadcast_to(sh('sleep_staff',c),s.N)
                    x=gang(s.D,T,s.foes(b,(0,1,2)),s.N,s.rng('C6b',b,c),asleep=sl); y=gang(s.D,T,s.foes(b,(0,1,2)),s.N,s.rng('C6c',b,c)); z=gang(s.D,T,s.foes(b,(0,1,2)),s.N,s.rng('C6d',b,c),asleep=np.ones(s.N,bool)); dd.append(float(x['dead'].mean())); de.append(float(y['dead'].mean())); df.append(float(z['dead'].mean()))
                r.update(sleep_dead=float(np.mean(dd)),nosleep_dead=float(np.mean(de)),slept_dead=float(np.mean(df)),sleep_rows=dict(zip(low,dd)))
            R[b]=r
        R['dominated']=s.dominated(); return R
    def dominated(s):
        out=[]; ig={'magic_weapon'}
        def v(w): return dict(up=[w['might'],w['hit'],w['crit'],w['max']-w['min'],w['uses'],bool(w.get('double_initiation')),not w.get('no_follow'),not w.get('no_crit'),w.get('pierce',0),w.get('drain',0),w.get('push',0),w.get('stationary_might',0),len(w.get('effective',[]))]+[w.get('bonus',{}).get(k,0) for k in(*S,)]+[w.get('debuff',{}).get(k,0) for k in('def','res','spd','mov','avoid')],down=[w['weight'],w['price']])
        for i,j in itertools.permutations(s.D.W,2):
            a,b=s.D.W[i],s.D.W[j]
            if a['family']!=b['family'] or a['rank']!=b['rank'] or a['family']=='staff' or a['rank']=='S' or a['kind']!=b['kind']: continue
            x,y=v(a),v(b)
            if all(p<=q for p,q in zip(x['up'],y['up'])) and all(p>=q for p,q in zip(x['down'],y['down'])) and x!=y: out.append(f'{i} < {j}')
        return out
    # ---- 全組み合わせ ----
    def matrix(s,b):
        t=BANDS[b][1]; cl=s.classes(t); n=len(cl); M=np.zeros((n,n)); K=np.zeros((n,n)); L=np.zeros((n,n))
        for i,a in enumerate(cl):
            for j,d in enumerate(cl):
                o=fight(s.D,s.side(a,b),s.side(d,b,'enemy'),s.N,s.rng('M',b,a,d)); M[i,j]=np.mean(1-o['hpd']/s.cache[d,b,'enemy']['maxhp']); K[i,j]=np.mean(o['hpd']<=0); L[i,j]=np.mean(1-o['hpa']/s.cache[a,b,'player']['maxhp'])
        return dict(classes=cl,deal=M,kill=K,loss=L)
    # ---- D 耐久と資金 ----
    def swings(s,M=20000):
        """敵1体を倒すのに味方が振る回数。味方2人のうち相性の良い1人が攻め、敵フェイズの反撃も数える。
        敵の全兵種を同じ重みで数え、攻め手も1回ごとに選び直す（組み合わせの偏りをなくす）。Mは敵1兵種あたりの試行数で --trials とは別"""
        R={}
        for b,(lv,t) in BANDS.items():
            pool=[c for c in s.classes(t) if s.D.C[c]['families'][0] in('sword','lance','axe','bow','fire')][:14]; n=len(pool); g=s.rng('sw',b); tot=[]
            def full(c,who):
                u=s.D.unit(c,lv,who,M,s.rng('swu',b,c,who)) if s.grow=='random' else s.D.unit(c,lv,who)
                return {k:v if k=='cls' else np.broadcast_to(v,M) for k,v in u.items()}
            P={c:full(c,'player') for c in pool}; base={(c,w):s.side(c,b,w) for c in pool for w in('player','enemy')}
            def cut(c,who,u,i): x=base[c,who]; return Side(s.D,{k:v if k=='cls' else v[i] for k,v in u.items()},x.w,ctx=x.ctx)
            for e in pool:
                T=full(e,'enemy'); hp=T['hp'].astype(np.int64).copy(); cnt=np.zeros(M); w=base[e,'enemy'].w
                pr=np.zeros(n)                                        # 2人のうち相性の良いほうが選ばれる確率
                for i,j in itertools.permutations(range(n),2): pr[max((i,j),key=lambda q:tri(s.D,base[pool[q],'player'].w,w))]+=1/(n*(n-1))
                for rd in range(6):
                    who=np.searchsorted(np.cumsum(pr)[:-1],(g.permutation(M)+g.random())/M,side='right')
                    for q in range(n):
                        i=np.flatnonzero((who==q)&(hp>0))
                        if not len(i): continue
                        A=cut(pool[q],'player',P[pool[q]],i); F=cut(e,'enemy',T,i); o=fight(s.D,A,F,len(i),g,hpd=hp[i]); cnt[i]+=o['swA']; h=o['hpd']
                        if rd%2==0:   # 倒し切れなかった敵の半分ほどが敵フェイズに攻めてくる
                            al=h>0; o=fight(s.D,F,A,len(i),g,hpa=np.maximum(h,1)); cnt[i]+=o['swD']*al; h=np.where(al,o['hpa'],h)
                        hp[i]=h
                tot.append(cnt)
            R[lv]=np.concatenate(tot)
        return R
    def economy(s,sw,chapters=25,income=1.0,miss=True,runs=40000,arts=True,art_load=.5,art_step=0,seedtag='base',enemy_scale=1.0):
        """章ごとの使用回数→買い足し→残金。乱数で runs 回くり返す"""
        E=s.D.eco; W=s.D.W; g=s.rng('eco',chapters,income,miss,seedtag); lvs=np.array([1,10,20,35]); ms=np.array([sw[l].mean() for l in lvs]); sd=np.array([sw[l].std() for l in lvs])
        if not miss: ms=ms*.85
        cost={r:np.mean([w['price']/w['uses'] for w in W.values() if w['rank']==r and w['category']=='standard' and w['family'] in('sword','lance','axe','bow','fire','thunder') and w['price']]) for r in 'DCBA'}
        spc=np.mean([w['price']/w['uses'] for w in W.values() if w['category'] in('effective','killer','indirect','brave') and w['rank'] in 'CB'])
        heal=W['heal_staff']['price']/W['heal_staff']['uses']; phys=W['physic_staff']['price']/W['physic_staff']['uses']
        gold=np.full(runs,float(E['start_gold']));fail=np.zeros((runs,chapters),bool);down=np.zeros((runs,chapters));inc_t=np.zeros(runs);spend=defaultdict(lambda:np.zeros(runs));curve=[];peak=[];cnt=defaultdict(float);out=np.zeros(runs,bool)
        for ch in range(1,chapters+1):
            x=(ch-1)/(chapters-1); lv=1+36*x; dep=round(6+6*min(1,x*1.6)); en=round((11+17*x)*enemy_scale); k=np.interp(lv,lvs,ms); q=np.interp(lv,lvs,sd)
            use=np.maximum(0,g.normal(en*k,q*math.sqrt(en),runs)); 
            if arts: use=use+(3 if art_load==.5 else (3+art_step*x)-1)*dep*art_load    # 戦技: 出撃者の半分が1章に1回(耐久3)。art_load=1 は全員が毎章1回で、置きかわる通常攻撃1回分を引く
            peak.append(use/ (dep*.75)*1.9)                              # 一番使う人は平均の1.9倍と仮定
            mix=dict(D=max(.12,.85-1.1*x),C=.10+.95*x-.9*x*x,B=max(0,.62*(x-.3)),A=max(0,.30*(x-.7)));  z=.05+.13*x; z0=sum(mix.values()); mix={a:v/z0*(1-z) for a,v in mix.items()}
            plan=sum(use*v*cost[a] for a,v in mix.items())+use*z*spc
            for a,v in mix.items(): cnt[a]+=float(np.mean(use))*v/{'D':39,'C':32,'B':22,'A':18}[a]
            cnt['特効・必殺・勇者・間接']+=float(np.mean(use))*z/19
            free=(.10+.12*x)                                             # 宝箱・敵ドロップの武器で足りる分
            wp=plan*(1-free); st=en*.55*heal+en*.12*phys*(x>.2); mis=300*(1+3*x)*g.uniform(.6,1.4,runs)
            seal=np.zeros(runs)
            if .30<=x<=.55: seal+=2500*round(12/max(1,sum(.30<=(c-1)/(chapters-1)<=.55 for c in range(1,chapters+1))))*.6   # 上級12人、4割は宝箱
            if .78<=x<=.95: seal+=8000*4/max(1,sum(.78<=(c-1)/(chapters-1)<=.95 for c in range(1,chapters+1)))*.5             # 最上級4人、半分は宝箱
            acc=np.full(runs,2400.*.5 if ch%3==0 else 0)
            r=(E['reward_base']+E['reward_per_chapter']*ch)*g.uniform(.85,1.0,runs); chest=(E['chest_gold_base']+E['chest_gold_per_chapter']*ch)*(g.random(runs)<.8)
            inc=(r+chest+plan.mean()*E['sell_and_drop_rate'])*income*25/chapters; inc_t+=inc; gold+=inc
            need=st+seal; full=need+wp+mis+acc
            ok=gold>=full; fail[:,ch-1]=~ok
            iron=use*(1-free)*cost['D']; pay=np.where(ok,full,np.minimum(gold,np.maximum(need*.7+iron,0))); out|=(~ok)&(gold<iron*.85+st)
            down[:,ch-1]=~ok; gold-=pay
            for a,v in(('武器',np.where(ok,wp,np.minimum(pay,iron))),('杖',st),('転職証',np.where(ok,seal,0)),('薬・鍵',np.where(ok,mis,0)),('装飾品',np.where(ok,acc,0))): spend[a]+=v
            curve.append([float(np.percentile(gold,p)) for p in(5,50,95)])
        return dict(weapons_needed={k:round(v,1) for k,v in cnt.items()},chapters=chapters,income_mult=income,any_fail=float(fail.any(1).mean()),mean_fail_chapters=float(fail.sum(1).mean()),weapons_run_out=float(out.mean()),final_share=float(np.median(gold/(inc_t+E['start_gold']))),total_income=float(np.median(inc_t)),spend={k:float(v.mean()) for k,v in spend.items()},curve=curve,use95=float(max(np.percentile(p,95) for p in peak)),swings_per_kill=dict(zip(map(str,lvs.tolist()),ms.tolist())))
    # ---- B追加 回避の対策案 ----
    def avoid_rules(s):
        """回避を重ねた時の対策案を同じ条件で比べる。D.ev を切り替えるだけで、確定ルールは変えない"""
        out={}; keep=s.D.ev; grp={'盗賊系':{1:('thief',),2:('rogue',),3:('spy',)},'剣士系':{1:('myrmidon','samurai'),2:('swordmaster','kengo'),3:('sword_saint','sword_saint_east')},'天馬系':{1:('pegasus_knight',),2:('falcon_knight',),3:('divine_pegasus',)},'一般':{t:FOES[t][:3] for t in(1,2,3)}}
        for name,ev in AVOID_RULES.items():
            s.D.ev=ev; r={}
            for b,(lv,t) in BANDS.items():
                q={}
                def best(n,solo=False):
                    val=lambda k:sum(e.get('bonus',{}).get('avoid',0) for e in[s.D.K[k],*s.D.K[k].get('extra_effects',[])] if e['condition'] in(('always','defending','on_terrain','no_ally_within_2') if solo else('always','defending','on_terrain')))
                    return [k for k in sorted([k for k,v in s.D.K.items() if v.get('kind')=='mastery' and v.get('source_class') and s.D.C[v['source_class']]['tier']<=t],key=lambda k:-val(k))[:n] if val(k)]
                for g,cs in grp.items():
                    z=defaultdict(list)
                    for c in cs[t]:
                        for tag,kw in(('flat',{}),('forest',dict(terrain=FOREST)),('worst',dict(terrain=FOREST,acc='avoid_ring',extra=best(3))),('solo',dict(terrain=FOREST,acc='avoid_ring',extra=best(3,True),ctx=('no_ally_within_2',)))):
                            T=s.side(c,b,**kw); z[tag+'_hit'].append(np.mean([np.mean(p2(stat_profile(s.D,E,T,True,pick_dist(E,T),E.u['hp'],T.u['hp'])['hit'])) for E in s.foes(b)]))
                            o=gang(s.D,T,s.foes(b,(0,1,2,3,0)),s.N,s.rng('BR',b,c,tag)); z[tag+'_untouched'].append(np.mean(o['hits']==0)); z[tag+'_dead'].append(o['dead'].mean())
                    q[g]={k:float(np.mean(v)) for k,v in z.items()}
                al=[]                                             # 全兵種の素の実命中率（副作用）
                for c in s.classes(t):
                    for ter in((0,0),FOREST):
                        T=s.side(c,b,terrain=ter); al.append(np.mean([np.mean(p2(stat_profile(s.D,E,T,True,pick_dist(E,T),E.u['hp'],T.u['hp'])['hit'])) for E in s.foes(b)]))
                q['all_flat']=float(np.mean(al[0::2])); q['all_forest']=float(np.mean(al[1::2])); r[b]=q
            out[name]=r
        s.D.ev=keep; return out
    # ---- E 戦技 ----
    def arts_for(s,fam,band):
        ok={'Lv1':'D','Lv10':'D','Lv20':'DCB','Lv35':'DCBAS'}[band]
        return {k:a for k,a in s.D.art.items() if a['family']==fam and a.get('rank','-') in ok} if fam in('sword','lance','axe','bow') else {}
    def arts(s):
        R={}
        for b,(lv,t) in BANDS.items():
            g={}; tg=s.classes(t)
            for c in s.classes(t):
                f=s.D.C[c]['families'][0]; A=s.side(c,b)
                for k,a in s.arts_for(f,b).items():
                    tier='奥義' if a.get('ultimate') else '上級' if a['cost']>3 else '通常'; z=g.setdefault(tier,[])
                    for e in tg:
                        T=s.side(e,b,'enemy'); n=fight(s.D,A,T,s.N,s.rng('En',b,c,e)); o=fight(s.D,A,T,s.N,s.rng('Ea',b,c,e,k),art=a); mx=T.u['maxhp']; dn=np.mean(T.u['hp']-n['hpd']); da=np.mean(T.u['hp']-o['hpd'])
                        z.append((float(np.mean(np.broadcast_to(n['A']['follow'],s.N))),float(dn),float(da),float(np.mean(n['hpd']<=0)),float(np.mean(o['hpd']<=0)),float(n['swA'].mean()),a['cost'],float(np.mean(1-n['hpa']/A.u['maxhp'])),float(np.mean(1-o['hpa']/A.u['maxhp']))))
            q={}
            for tier,z in g.items():
                z=np.array(z); fo=z[:,0]>=.5; w=z[:,2]>z[:,1]
                q[tier]=dict(better_follow=float(w[fo].mean()),better_nofollow=float(w[~fo].mean()),share_follow=float(fo.mean()),per_use=float((z[:,2]/z[:,6]).mean()/(z[:,1].sum()/z[:,5].sum())),kill_gain=float(np.maximum(z[:,4]-z[:,3],0).mean()),kill_normal=float(z[:,3].mean()),kill_art=float(z[:,4].mean()),dmg_ratio=float(z[:,2].sum()/z[:,1].sum()),taken_normal=float(z[:,7].mean()),taken_art=float(z[:,8].mean()))
            R[b]=q
        return R
    # ---- F ボスのシールド ----
    def boss(s,key,shields=None,terrain=(0,0),hpx=1.35):
        B=BOSSES[key]; u=dict(s.D.unit(B['cls'],B['lv'],'enemy')); u['hp']=np.floor(u['hp']*hpx).astype(int)
        for k,v in dict(str=1,skl=3,spd=5,res=3,**{'def':B['def']}).items(): u[k]=u[k]+v
        u['maxhp']=u['hp']; T=Side(s.D,u,s.D.W[B['weapon']],terrain=terrain); T.sk=[]; T.shields=shields or B['shields']; T.weak=B['weak']; return T
    def boss_options(s,T,band,lv,full,classes=None):
        """[兵種ごとの [(名前, 分布)]]。分布 = 開始シールド枚数ごとの [(ダメージ, 残り枚数, 確率)]"""
        out={}
        for c in classes or PARTY[BANDS[band][1]]:
            L=[]; u=s.D.unit(c,lv,'player')
            for f in s.D.C[c]['families']:
                if f=='staff': continue
                w0=s.D.weapon(c,band,f); ws=[w0]
                if full: ws+=[w for w in s.D.W.values() if w['family']==f and w['kind']==w0['kind'] and w['category'] in('effective','killer','brave') and w['rank'] in 'CB' and not w.get('bonus')]
                for w in ws:
                    for k,a in {None:None,**(s.arts_for(f,band) if w['category']!='brave' else {})}.items(): L.append((c,w['name']+('＋'+a['name'] if a else ''),boss_paths(s.D,Side(s.D,u,w,ctx=('moved',) if s.D.C[c]['movement']!='infantry' else ()),T,a)))
            out[c]=L
        return out
    def boss_turn(s,T,opt,kmax,goal='kill'):
        """自軍1ターンで達成できる確率。残りの状況を見て毎回いちばん良い手を選ぶ（最善手の計算、位置取りと被害は無視）"""
        H=int(T.u['hp'][0]); y=np.arange(H+1); V={frozenset():np.array([[1. if h==0 or(goal=='break' and q==0) else 0. for q in range(T.shields+1)] for h in y])}; best=[]; who=[]
        for k in range(1,kmax+1):
            N={}
            for st in itertools.combinations(sorted(opt),k):
                m=np.zeros((H+1,T.shields+1)); m[0]=1
                for c in st:
                    P=V[frozenset(st)-{c}]
                    for _,nm,dist in opt[c]:
                        v=np.stack([sum(p*P[np.maximum(0,y-d),q2] for d,q2,p in dist[q]) for q in range(T.shields+1)],1); m=np.maximum(m,v)
                if goal=='break': m[:,0]=1
                m[0]=1; N[frozenset(st)]=m
            V=N; z=max(N,key=lambda x:N[x][H,T.shields]); best.append(float(N[z][H,T.shields])); who.append(sorted(z))
        return best,who
    def bosses(s):
        R={}
        for key,B in BOSSES.items():
            T=s.boss(key); std=s.boss_options(T,B['band'],B['lv'],False); full=s.boss_options(T,B['band'],B['lv'],True); H=int(T.u['hp'][0]); S0=T.shields; r=dict(hp=H,shields=S0,stats={k:int(T.u[k][0]) for k in S})
            r['std'],r['std_party']=s.boss_turn(T,std,6); r['full'],r['full_party']=s.boss_turn(T,full,4); r['break'],_=s.boss_turn(T,std,4,'break'); one=[(sum(p for d,q,p in ds[S0] if d>=H),sum(p for d,q,p in ds[S0] if q==0),sum(d*p for d,q,p in ds[S0])/H,sum((S0-q)*p for d,q,p in ds[S0]),c,n) for L in full.values() for c,n,ds in L]
            r['solo_kill']=max(one)[:1][0]; r['solo_kill_by']=max(one)[4:]; z=max(one,key=lambda x:x[1]); r['solo_break']=z[1]; r['solo_break_by']=z[4:]; z=max(one,key=lambda x:x[2]); r['solo_damage']=z[2]; r['solo_damage_by']=z[4:]; z=max(one,key=lambda x:x[3]); r['solo_shred']=z[3]; r['solo_shred_by']=z[4:]
            z=max(((sum(min(d,H)*p for d,q,p in ds[0])/H,c,n) for L in full.values() for c,n,ds in L)); r['after_break_damage']=z[0]; r['after_break_by']=z[1:]
            r['by_shields']={n:s.boss_turn(s.boss(key,n),{c:[(a,b_,boss_paths_cut(d,n)) for a,b_,d in L] for c,L in s.boss_options(s.boss(key,n),B['band'],B['lv'],False).items()},4)[0] for n in(3,4,5)}
            F=s.boss(key,terrain=(20,2)); r['fort']=s.boss_turn(F,s.boss_options(F,B['band'],B['lv'],False),6)[0]
            keep=s.D.ev; s.D.ev=dict(keep,shield_cap=2); f2=s.boss_options(T,B['band'],B['lv'],True); s.D.ev=keep; r['cap2_full']=s.boss_turn(T,f2,4)[0]; r['cap2_solo_break']=max(sum(p for d,q,p in ds[S0] if q==0) for L in f2.values() for c,n,ds in L)
            r['guide']={}                                        # 目安探し: HP倍率 × シールドが残る間の被ダメージ倍率
            for hx,gd in((1.35,1.),(2.,1.),(2.5,1.),(3.,1.),(2.,.5),(2.5,.5),(3.,.5)):
                s.D.ev=dict(keep,shield_guard=gd); X=s.boss(key,hpx=hx); a=s.boss_options(X,B['band'],B['lv'],False); f=s.boss_options(X,B['band'],B['lv'],True); a=s.boss_turn(X,a,6)[0],s.boss_turn(X,f,4)[0],s.boss_turn(X,a,4,'break')[0]
                h=int(X.u['hp'][0]); r['guide'][f'HP{hx}倍・盾中{gd}']=dict(hp=h,std3=a[0][2],std6=a[0][5],full3=a[1][2],break4=a[2][3],solo=max(sum(p for d,q,p in ds[S0] if d>=h) for L in f.values() for c,n,ds in L))
            s.D.ev=keep
            if 'armor' in s.D.C[B['cls']]['traits']: X=s.boss(key); X.acc=s.D.A['iron_guard']; r['no_effective_full']=s.boss_turn(X,s.boss_options(X,B['band'],B['lv'],True),4)[0]
            T.weak=tuple(x for x in T.weak if x!='art'); na=s.boss_options(T,B['band'],B['lv'],False); r['art_no_shred']=s.boss_turn(T,na,6)[0]; r['art_no_shred_break']=s.boss_turn(T,na,4,'break')[0]
            R[key]=r
        return R
    # ---- G 3武器の手応え ----
    def three(s):
        W=s.D.W; R={}
        for b,(lv,t) in BANDS.items():
            if b=='Lv1': continue
            r={}; tg=s.classes(t)
            for i,(c,tr,ir) in dict(javelin=({1:'soldier',2:'halberdier',3:'holy_lancer'}[t],'training_lance','iron_lance'),hand_axe=({1:'fighter',2:'warrior',3:'axe_hero'}[t],'training_axe','iron_axe')).items():
                z=[]
                for e in tg:
                    T=s.side(e,b,'enemy'); q=[]
                    for w in(i,tr,ir): A=s.side(c,b,w=W[w]); P=stat_profile(s.D,A,T,True,1,A.u['hp'],T.u['hp']); o=fight(s.D,A,T,s.N,s.rng('G',b,c,w,e),dist=1); q+=[float(np.mean(np.broadcast_to(P['dmg'],s.N))),float(np.mean(T.u['hp']-o['hpd'])),float(np.mean(np.broadcast_to(P['dmg'],s.N)<=0))]
                    A=s.side(c,b,w=W[i]); o=fight(s.D,A,T,s.N,s.rng('G2',b,c,i,e),dist=2); q.append(float(np.mean(1-o['hpa']/A.u['maxhp']))); o=fight(s.D,s.side(c,b,w=W[ir]),T,s.N,s.rng('G3',b,c,i,e),dist=1); q.append(float(np.mean(1-o['hpa']/A.u['maxhp']))); z.append(q)
                z=np.array(z).sum(0); n=len(tg); r[i]=dict(vs_training=z[0]/z[3],vs_iron=z[1]/z[7],one_hit=z[0]/n,training_hit=z[3]/n,iron_hit=z[6]/n,zero=z[2]/n,taken_range2=z[9]/n,taken_iron=z[10]/n)
            if t>1:
                m={2:'sage',3:'great_sage'}[t]; lo={2:('swordmaster','hero','halberdier','warrior','general'),3:('sword_saint','champion','holy_lancer','axe_hero','marshal')}[t]; hi={2:('bishop','falcon_knight','sorcerer'),3:('saint','divine_pegasus','druid')}[t]; pl=[c for c in {2:('swordmaster','hero','halberdier','warrior','general','paladin','falcon_knight','dragon_master','sniper','rogue','sage','bishop'),3:('sword_saint','champion','holy_lancer','axe_hero','marshal','gold_knight','divine_pegasus','divine_dragon_knight','divine_archer','spy','great_sage','saint')}[t]]
                M=s.side(m,b,'enemy',w=W['meteor']); Fi=s.side(m,b,'enemy',w=W['fire_tome'])
                def dm(E,T,d): return np.broadcast_to(stat_profile(s.D,E,T,True,d,E.u['hp'],T.u['hp'])['dmg'],s.N)
                def ht(E,T,d): return float(np.mean(p2(stat_profile(s.D,E,T,True,d,E.u['hp'],T.u['hp'])['hit'])))
                T={c:s.side(c,b) for c in {*pl,*lo,*hi}}; q=dict(hit_dmg=float(np.mean([dm(M,T[c],5).mean() for c in pl])),fire_dmg=float(np.mean([dm(Fi,T[c],2).mean() for c in pl])),hit=float(np.mean([ht(M,T[c],5) for c in pl])),low_loss=float(np.mean([np.mean(np.minimum(dm(M,T[c],5)/T[c].u['maxhp'],1)) for c in lo])),low_min=float(min(np.mean(np.minimum(dm(M,T[c],5)/T[c].u['maxhp'],1)) for c in lo)))
                rows={c:float(gang(s.D,T[c],[M]*3,s.N,s.rng('G43',b,c))['dead'].mean()) for c in pl}; two={c:float(gang(s.D,T[c],[M]*2,s.N,s.rng('G42',b,c))['dead'].mean()) for c in pl}; q.update(three_dead=float(np.mean(list(rows.values()))),three_rows=rows,two_dead=float(np.mean(list(two.values()))),two_rows=two)
                for tag,kw,add in(('bare',{},0),('ward',dict(acc='ward_shield'),0),('ward_water',dict(acc='ward_shield'),7)):
                    a=[];d=[]
                    for c in hi:
                        X=s.side(c,b,**kw); X.b['res']+=add; o=gang(s.D,X,[M]*3,s.N,s.rng('G5',b,c,tag)); a.append(float(np.mean(1-o['hp']/X.u['maxhp']))); d.append(float(o['dead'].mean()))
                    q[tag]=dict(loss=float(np.mean(a)),loss_max=max(a),dead=max(d))
                k=[];hs=[]
                for c in s.classes(t): A=s.side(c,b); o=fight(s.D,A,M,s.N,s.rng('G6',b,c)); k.append(float(np.mean(o['hpd']<=0)))
                q['caster_killed']=float(np.mean(k)); r['meteor']=q
            R[b]=r
        return R
    def run(s):
        R=dict(version=s.D.meta['version'],trials=s.N,seed=s.seed,growth=s.grow); R['A']=s.armor(); R['B']=s.evade(); R['C']=s.weapons(); sw=s.swings(); R['variant']=s.D.variant
        if s.D.art and not s.core: R['E']=s.arts(); R['F']=s.bosses(); R['G']=s.three()
        if s.D.art and not s.core and s.D.variant=='current': R['B2']=s.avoid_rules()   # 武器の案と関係しないので1回だけ
        R['D']=dict(base=s.economy(sw),low80=s.economy(sw,income=.8),low90=s.economy(sw,income=.9),high120=s.economy(sw,income=1.2),ch20=s.economy(sw,chapters=20),ch30=s.economy(sw,chapters=30),hit_only=s.economy(sw,miss=False),enemy130=s.economy(sw,enemy_scale=1.3),arts_all=s.economy(sw,art_load=1.),arts_all_high=s.economy(sw,art_load=1.,art_step=3))
        R['judge']=judge(R); return R

# 追加監査で使う仮の置き方（どれも仕様ではない）
AVOID_RULES={'対策なし':{},'①回避ボーナス合計の上限+15':dict(cap=15),'②同種は最大の1つだけ':dict(best_only=1),'③表示命中の下限30':dict(floor=30),'④回避スキルを+5→+3':dict(skill_scale=.6),'⑤連続で狙われるたび回避-5（最大-20）':dict(tired=5),'⑥敵の命中+5':dict(hit=5),'⑦森の回避+20→+15（確定ルールの変更）':dict(forest=-5),'①+⑤':dict(cap=15,tired=5)}
BOSSES={'中盤の重装ボス':dict(cls='general',lv=22,band='Lv20',weapon='steel_axe',shields=5,weak=('fire','art'),**{'def':-3}),'中盤の剣ボス':dict(cls='hero',lv=22,band='Lv20',weapon='steel_sword',shields=4,weak=('thunder','art'),**{'def':0}),
 '終盤の重装ボス':dict(cls='marshal',lv=37,band='Lv35',weapon='silver_axe',shields=5,weak=('fire','art'),**{'def':-3}),'終盤の剣ボス':dict(cls='champion',lv=37,band='Lv35',weapon='silver_sword',shields=4,weak=('thunder','art'),**{'def':0})}
PARTY={2:('swordmaster','hero','halberdier','warrior','sniper','sage','paladin','grappler'),3:('sword_saint','champion','holy_lancer','axe_hero','divine_archer','great_sage','gold_knight','master_monk')}
def boss_paths(D,a,T,art=None,hpa=None):
    """ボスと1戦闘した時の分岐を全部数える。能力は期待値で固定。戻り値[開始シールド]=[(ダメージ,残りシールド,確率)]"""
    dist=pick_dist(a,T); hp=int(np.ravel(a.u['hp'])[0]) if hpa is None else hpa; g=lambda X,k:int(np.ravel(X[k])[0])
    A=stat_profile(D,a,T,True,dist,a.u['hp'],T.u['hp'],0,art,True,T.weak); B=stat_profile(D,T,a,False,dist,T.u['hp'],a.u['hp']); out=[]
    for s0 in range(T.shields+1):
        st={(hp,0,s0,0):1.}
        def sw(st,X,atk):
            p=float(p2(g(X,'hit'))); c=g(X,'crit')/100; dm=g(X,'dmg'); gd=D.ev.get('shield_guard',1.)
            for _ in range(X['n']):
                o=defaultdict(float)
                for(x,d,q,k),pr in st.items():
                    if x<=0 or(not atk and q==0): o[x,d,q,k]+=pr; continue
                    o[x,d,q,k]+=pr*(1-p)
                    for mul,pc in((1,1-c),(D.R['critical_multiplier'],c)):
                        if not pc: continue
                        if atk:
                            z=int(dm*D.R['shield_break_multiplier']) if q==0 else int(dm*gd); hit=X['shred'] and q>0 and k<X['cap']; o[x,d+z*mul,q-hit,k+hit]+=pr*p*pc
                        else: o[max(0,x-dm*mul),d,q,k]+=pr*p*pc
                st=o
            return st
        st=sw(st,A,True)
        if B: st=sw(st,B,False)
        if g(A,'follow'): st=sw(st,A,True)
        elif B and g(B,'follow'): st=sw(st,B,False)
        o=defaultdict(float)
        for(x,d,q,k),pr in st.items(): o[d,q]+=pr
        out.append([(d,q,p) for(d,q),p in o.items()])
    return out
def boss_paths_cut(d,n): return d[:n+1]
def judge(R):
    A,B,C,D=R['A'],R['B'],R['C'],R['D']; J=[]
    def add(i,name,vals,ok): J.append(dict(id=i,name=name,values={k:(round(v,4) if v is not None else None) for k,v in vals.items()},ok=bool(ok)))
    f=lambda X,k:{b:X[b][k] for b in BANDS if b in X and X[b].get(k) is not None}
    v=f(A,'zero_rate'); add('A1','重装に0ダメージの組の割合 ≤35%',v,max(v.values())<=.35)
    v=f(A,'gang4_loss'); d=f(A,'gang4_death'); add('A2','物理4体の集中攻撃でのHP減少 5〜50%',v,min(v.values())>=.05 and max(v.values())<=.5 and max(d.values())<=.01)
    v=f(A,'mage2_kill'); add('A3','魔道士2人での撃破率 ≥50%（Lv10以降）',v,min(v[b] for b in('Lv10','Lv20','Lv35'))>=.5)
    v=f(A,'slayer_loss'); add('A4','重装特効1戦闘のHP減少 ≥45%',v,min(v.values())>=.45)
    v=f(B,'flat_hit'); add('B1','平地の実命中率 ≥45%',v,min(v.values())>=.45)
    v=f(B,'forest_hit'); add('B2','森の実命中率 ≥20%',v,min(v.values())>=.20)
    v=f(B,'forest_untouched'); add('B3','森で5連戦無傷 ≤35%',v,max(v.values())<=.35)
    v=f(B,'worst_untouched'); add('B4','回避を最大に積んで5連戦無傷 ≤60%',v,max(v.values())<=.60)
    v=f(B,'peg_bow_loss'); add('B5','天馬系が弓1戦闘で失うHP ≥60%',v,min(v.values())>=.60)
    v=f(C,'throw_ratio'); add('C1','手槍・手斧の反撃量 ≤ 近接標準の75%',v,max(v.values())<=.75)
    v=f(C,'brave_ratio'); k=f(C,'brave_kill'); add('C2','勇者系の攻め ≤ 銀の1.35倍・撃破率65%以下',v,max(v.values())<=1.35 and max(k.values())<=.65)
    v=f(C,'fist_ratio'); add('C3a','格闘の攻め ≤ 剣士系の1.25倍',v,max(v.values())<=1.25)
    v=f(C,'fist_vs_armor'); add('C3b','格闘の対重装 ≤25%',v,max(v.values())<=.25)
    v=f(C,'fist_vs_mage'); add('C3c','格闘の対魔道士 ≥60%',v,min(v.values())>=.60)
    v=f(C,'siege_one'); add('C4a','遠距離魔法1発 20〜50%',v,min(v.values())>=.2 and max(v.values())<=.5)
    v=f(C,'siege_oneshot'); add('C4b','満タンから1発で倒れる組 0（必殺なし）',v,max(v.values())<=.001)
    v=f(C,'siege_three'); add('C4c','3発で倒れる確率 ≤40%',v,max(v.values())<=.4)
    lo={b:[x for w in C[b]['staff_low'].values() for x in w] for b in C if b in BANDS and 'staff_low' in C[b]}; hi={b:[x for w in C[b]['staff_high'].values() for x in w] for b in lo}
    v={**{b+'最低':min(x) for b,x in lo.items()},**{b+'最高':max(x) for b,x in lo.items()}}; add('C5a','妨害杖の実命中 前衛55〜95%',v,min(v.values())>=.55 and max(v.values())<=.95)
    v={b+'最高':max(x) for b,x in hi.items()}; add('C5b','妨害杖の実命中 高魔防25%以下',v,max(v.values())<=.25)
    v=f(C,'sleep_dead'); add('C6','スリープ＋3体で前衛が倒れる確率 ≤60%',v,max(v.values())<=.60)
    add('C7','同系統・同ランクの完全下位互換 0件',{'件数':len(C['dominated'])},not C['dominated'])
    add('D1','予定どおり買えない章がある確率 ≤10%',{'基準':D['base']['any_fail']},D['base']['any_fail']<=.10)
    add('D2','終了時の残金 総収入の5〜30%',{'基準':D['base']['final_share']},.05<=D['base']['final_share']<=.30)
    add('D3','収入2割減でも武器が尽きない確率 ≥95%',{'収入80%':1-D['low80']['weapons_run_out']},D['low80']['weapons_run_out']<=.05)
    m=D['base']['use95']; add('D4','1人が1章で使う耐久（95%点）≤ 標準2本分',{'回数':m},m<=60)
    if 'E' in R: extra(R,add)
    return J
def extra(R,add):
    E,F,G,B2=R['E'],R['F'],R['G'],R.get('B2')
    if B2: th=B2['対策なし']; v={b:th[b]['盗賊系']['worst_untouched'] for b in th}; add('B6','盗賊系だけの積み重ねで5連戦無傷 ≤60%（対策なし）',v,max(v.values())<=.6)
    v={**{b+'追撃あり':E[b]['通常']['better_follow'] for b in E},**{b+'追撃なし':E[b]['通常']['better_nofollow'] for b in E}}; add('E1','通常戦技が通常攻撃を上回る組 追撃あり≤35%・なし≥70%',v,all(x<=.35 if k.endswith('あり') else x>=.7 for k,x in v.items()))
    v={b+t:q['per_use'] for b in E for t,q in E[b].items()}; add('E2','戦技の耐久1あたりの与ダメージ 通常攻撃の20〜75%',v,min(v.values())>=.2 and max(v.values())<=.75)
    v={b+t:q['kill_gain'] for b in E for t,q in E[b].items()}; hi={'通常':.25,'上級':.35,'奥義':.45}; add('E3','戦技による撃破率の上乗せ 5ポイント以上・通常25/上級35/奥義45以下',v,all(.05<=q['kill_gain']<=hi[t] for b in E for t,q in E[b].items()))
    d=R['D']['arts_all']; add('E4','全員が毎章1回戦技を使っても資金と耐久が回る',{'買えない章':d['any_fail'],'耐久/60回':d['use95']/60},d['any_fail']<=.1 and d['use95']<=60)
    v={k:x['std'][2] for k,x in F.items()}; add('F1','標準武器＋戦技の3人でボスを1ターン撃破 ≤25%',v,max(v.values())<=.25)
    v={k:x['std'][5] for k,x in F.items()}; add('F2','同じく6人で ≥70%',v,min(v.values())>=.7)
    v={k:x['solo_kill'] for k,x in F.items()}; add('F3','1人1戦闘で満タンのボスを撃破 ≤5%',v,max(v.values())<=.05)
    v={k:x['solo_break'] for k,x in F.items()}; add('F4','1人1戦闘でシールドを全部割る ≤10%',v,max(v.values())<=.1)
    v={k:x['full'][2] for k,x in F.items()}; add('F5','特効・勇者・キラー込みの3人で1ターン撃破 ≤50%',v,max(v.values())<=.5)
    v={k:x['break'][3] for k,x in F.items()}; add('F6','標準武器＋戦技の4人でシールド全破壊 ≥60%',v,min(v.values())>=.6)
    v={b+n:G[b][i]['vs_training'] for b in G for i,n in(('javelin','手槍'),('hand_axe','手斧'))}; add('G1','手槍・手斧の1発 ≥ 訓練武器の90%',v,min(v.values())>=.9)
    v={b+n:G[b][i]['vs_iron'] for b in G for i,n in(('javelin','手槍'),('hand_axe','手斧'))}; add('G2','手槍・手斧の攻め1戦闘 ≥ 鉄の60%',v,min(v.values())>=.6)
    M={b:G[b]['meteor'] for b in G if 'meteor' in G[b]}; v={b:q['hit_dmg']/q['fire_dmg'] for b,q in M.items()}; add('G3','メティオの1発 ≥ ファイアーの1.15倍',v,min(v.values())>=1.15)
    v={b:q['low_loss'] for b,q in M.items()}; add('G4','魔防の低い前衛がメティオ1発で失うHP ≥25%',v,min(v.values())>=.25)
    v={**{b+'HP減':q['ward_water']['loss_max'] for b,q in M.items()},**{b+'死亡':q['ward_water']['dead'] for b,q in M.items()}}; add('G5','聖水と魔封じの盾で3発受ける 死亡≤1%・HP減≤60%',v,all(x<=(.01 if k.endswith('死亡') else .6) for k,x in v.items()))
def main():
    p=argparse.ArgumentParser(); p.add_argument('--data',default=HERE); p.add_argument('--trials',type=int,default=5000); p.add_argument('--seed',type=int,default=20261225); p.add_argument('--out'); p.add_argument('--grow',choices=('random','mean'),default='random'); p.add_argument('--enemy-growth',type=float,default=1.0); p.add_argument('--duel',nargs=2); p.add_argument('--lv',type=int,default=10); p.add_argument('--variant',default='current',help='3武器の案: current=稼働中の値 / mid=中間案 / extreme=極端案')
    p.add_argument('--avoid-cap',type=int,help='採用候補: スキル＋装備の回避ボーナス合計の上限（例 15）。地形・速さ・幸運の回避は対象外')
    p.add_argument('--core',action='store_true',help='A〜Dの25項目だけ測る（速い）')
    a=p.parse_args(); D=Data(a.data if os.path.isabs(a.data) else os.path.join(HERE,a.data)); D.growth_mult=a.enemy_growth; D.use(a.variant)
    if a.avoid_cap is not None: D.ev=dict(D.ev,cap=a.avoid_cap)
    if a.duel:
        b=min(BANDS,key=lambda b:abs(BANDS[b][0]-a.lv)); X=Audit(D,a.trials,a.seed); L=[Side(D,D.unit(c,a.lv,w),D.weapon(c,b)) for c,w in zip(a.duel,('player','enemy'))]; o=fight(D,*L,a.trials,X.rng('duel'))
        for n,q in(('攻撃',o['A']),('反撃',o['B'])): print(n,None if q is None else {k:int(np.ravel(q[k])[0]) for k in('dmg','hit','crit','follow','n')})
        print('撃破率',np.mean(o['hpd']<=0),'自分の死亡率',np.mean(o['hpa']<=0)); return
    X=Audit(D,a.trials,a.seed,a.grow); X.core=a.core; R=X.run()
    print('版',R['version'],' 案',a.variant,' 試行',a.trials)
    for j in R['judge']: print('○' if j['ok'] else '×',j['id'],j['name'],{k:(f'{v*100:.1f}%' if abs(v)<=3 and j['id'] not in('C7',) else round(v,1)) for k,v in j['values'].items()})
    if a.out: json.dump(R,open(a.out if os.path.isabs(a.out) else os.path.join(HERE,a.out),'w'),ensure_ascii=False,indent=1,default=float)
if __name__=='__main__': main()
