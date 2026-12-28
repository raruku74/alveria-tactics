"""H（汎用敵）・I（ボス）・J（勢力と魔物）の計算。合否の線は CRITERIA.md のまま。"""
from r04_model import *
FR={1:('myrmidon','mercenary','soldier','fighter'),2:('swordmaster','hero','halberdier','warrior'),3:('sword_saint','champion','holy_lancer','axe_hero')}
OT={1:dict(armor='armor_knight',cavalry='cavalier',pegasus='pegasus_knight',dragon='dragon_knight',bow='archer',thief='thief',mage='mage',staff='cleric'),
    2:dict(armor='general',cavalry='paladin',pegasus='falcon_knight',dragon='dragon_master',bow='sniper',thief='rogue',mage='sage',staff='bishop'),
    3:dict(armor='marshal',cavalry='gold_knight',pegasus='divine_pegasus',dragon='divine_dragon_knight',bow='divine_archer',thief='spy',mage='great_sage',staff='saint')}
EN={'sword':('mercenary','hero'),'swift_sword':('myrmidon','swordmaster'),'lance':('soldier','halberdier'),'axe':('fighter','warrior'),'fist':('brawler','grappler'),'armor':('armor_knight','general'),'cavalry':('cavalier','paladin'),'horse_archer':('light_cavalry','nomad_cavalry'),'heavy_cavalry':(None,'great_knight'),'pegasus':('pegasus_knight','falcon_knight'),'dragon':('dragon_knight','dragon_master'),'bow':('archer','sniper'),'crossbow':(None,'crossbowman'),'mage':('mage','sage'),'dark_mage':('dark_mage','sorcerer'),'thief':('thief','rogue'),'hidden':('shinobi','jonin'),'staff':('cleric','bishop')}
class Ctx:
    """1つの章の味方・敵をまとめて作る"""
    def __init__(s,D,r,N,seed,ptier=None):
        s.D,s.r,s.N=D,r,N; s.b,s.e=D.bands(r); s.a=B.Audit(D,N,seed); t=ptier or r['tier']; s.t=t; s.et=min(r['tier'],2)
        if ptier: B.BANDS[s.b]=(r['player_level'],t)
        s.E={k:s.a.side(v[s.et-1],s.e,'enemy') for k,v in EN.items() if v[s.et-1]}; s.spec=r['player_weapon_rank']!='D'
    def P(s,c,w=None,**k): return s.a.side(c,s.b,'player',w=s.D.W[w] if isinstance(w,str) else w,**k)
    def rng(s,*k): return s.a.rng(s.r['chapter'],*k)
    def dmg(s,A,X,*tag):
        """満タンの相手がHP無限だった時の1戦闘の合計ダメージ（倒した後も殴り続ける近似を避け、合計で撃破を判定する）"""
        Y=B.Side(s.D,{**X.u,'hp':np.array([10**6])},X.w,ctx=X.ctx,terrain=X.ter); Y.sk=X.sk; return 10**6-B.fight(s.D,A,Y,s.N,s.rng('dmg',*tag))['hpd']
    def gang(s,T_,fs,*tag): return B.gang(s.D,T_,list(fs),s.N,s.rng('gang',*tag))
def perms(q): return [o for i,o in enumerate(itertools.permutations(q)) if i%2==0]
def generic(D,rows=None,N=1500,seed=1,ptier=None):
    out=[]
    for r in rows or D.CH:
        x=Ctx(D,r,N,seed,ptier(r) if ptier else None); t=x.t; P=x.P; E=x.E; o=OT[t]; R=dict(chapter=r['chapter'],level=r['player_level']); rng=x.rng('mix')
        att=[*FR[t],o['cavalry'],o['bow'],o['mage'],o['thief']]; k=[[],[],[]]; by={}
        for e,X in E.items():
            if e=='armor': continue
            Z=np.array([x.dmg(P(c),X,c,e) for c in att]); hp=int(X.u['hp'][0]); q=np.take_along_axis(Z,np.argsort(rng.random((len(att),N)),0)[:3],0); v=[(Z>=hp).mean(),(q[:2].sum(0)>=hp).mean(),(q.sum(0)>=hp).mean()]; by[e]=[float(z) for z in v]
            for i in range(3): k[i].append(v[i])
        R.update(k1=np.mean(k[0]),k2=np.mean(k[1]),k3=np.mean(k[2]),kill_by_enemy=by)
        X=E['armor']; hp=int(X.u['hp'][0]); ph=[*FR[t],o['cavalry'],o['thief']]; Z=np.array([x.dmg(P(c),X,c,'armor') for c in ph]); R['armor_phys2']=(np.take_along_axis(Z,np.argsort(rng.random((len(ph),N)),0)[:2],0).sum(0)>=hp).mean()
        m=[x.dmg(P(o['mage'],D.weapon(o['mage'],x.b,f)),X,'m',f) for f in('fire','thunder')]; R['armor_mage2']=((m[0]+m[1])>=hp).mean()
        if x.spec:
            z=Z[rng.integers(0,len(ph),N),np.arange(N)]; R['armor_slayer']=np.mean([((x.dmg(P(c,w),X,w)+z)>=hp).mean() for c,w in((FR[t][1],'armorslayer'),(FR[t][3],'armor_hammer'))])
        sq=[E['sword'],E['lance'],E['axe']]; g=lambda c,tag:float(np.mean([x.gang(P(c),q,tag,c,i)['dead'].mean() for i,q in enumerate(perms(sq))]))
        R['front3']=np.mean([g(c,'f') for c in FR[t]]); R['armor3']=g(o['armor'],'a'); R['back2']=np.mean([x.gang(P(o[c]),q,'b',c,i)['dead'].mean() for c in('mage','bow','staff') for i,q in enumerate(itertools.combinations(sq,2))])
        one={}; back=[]
        for e,X in E.items():
            if e=='staff': continue
            for c in [*FR[t],o['armor'],o['cavalry'],o['mage'],o['bow'],o['staff']]:
                v=float(np.mean([(B.fight(D,X,P(c),N,x.rng('one',e,c,q))['hpd']<=0).mean() for q in range(3)]))   # 5%の線の近くを測るので3倍の回数
                if c in(o['mage'],o['bow'],o['staff']): back.append(v)
                else: one[e,c]=v
        R.update(one_max=max(one.values()),one_max_by=list(max(one,key=one.get)),one_max_no_mage=max(v for q,v in one.items() if q[0]!='mage'),one_top=[[*q,round(v,4)] for q,v in sorted(one.items(),key=lambda z:-z[1])[:6]],back1=np.mean(back))
        def hit(X,c): T_=P(c); return float(np.mean(B.p2(B.stat_profile(D,X,T_,True,B.pick_dist(X,T_),X.u['hp'],T_.u['hp'])['hit'])))
        hs=[hit(X,c) for e,X in E.items() if e!='staff' for c in FR[t]]; R.update(hit=np.mean(hs),hit_min=min(hs),hit_max=max(hs))
        L=lambda c,w,e:float(np.mean(1-B.fight(D,P(c,w),E[e],N,x.rng('w',c,e))['hpd']/E[e].u['maxhp']))
        if r['player_level']>=10:
            R['weak_flier']=min(L(o['bow'],None,e) for e in('pegasus','dragon')); R['weak_mage']=min(np.mean([L(c,None,e) for c in FR[t]]) for e in('mage','staff','dark_mage'))
            if x.spec: R['weak_cavalry']=np.mean([L(FR[t][2],'horseslayer','cavalry'),L(FR[t][3],'horse_axe','cavalry')]); R['weak_armor']=np.mean([L(FR[t][1],'armorslayer','armor'),L(FR[t][3],'armor_hammer','armor')])
        out.append({q:(float(v) if isinstance(v,(float,np.floating)) else v) for q,v in R.items()})
    return out
def judge_h(R):
    R=sorted(R,key=lambda r:r['chapter']); J=[]
    def add(i,name,vals,lo=None,hi=None):
        v=[(x,c) for c,x in vals if x is not None]; bad=[c for x,c in v if (lo is not None and x<lo) or (hi is not None and x>hi)]; J.append(dict(id=i,name=name,low=lo,high=hi,min=min(v)[0],max=max(v)[0],ok=not bad,bad=bad))
    c=lambda k:[(r['chapter'],r.get(k)) for r in R]
    add('H1a','標準1人で撃破',c('k1'),.05,.30); add('H1b','標準2人で撃破',c('k2'),.40,.85); add('H1c','標準3人で撃破',c('k3'),.75)
    add('H2a','重装を物理2人で撃破',c('armor_phys2'),None,.35); add('H2b','重装を魔道士2人で撃破',c('armor_mage2'),.5); add('H2c','重装を特効1人＋物理1人で撃破',c('armor_slayer'),.5)
    add('H3a','小隊3体で前衛が倒れる',c('front3'),.10,.60); add('H3b','小隊3体で重装が倒れる',c('armor3'),None,.02); add('H4','2体で後衛が倒れる',c('back2'),.35)
    add('H5a','1体で満タンの前衛などが倒れる（最大）',c('one_max'),None,.05); add('H5b','1体で満タンの後衛が倒れる（平均）',c('back1'),None,.35); add('H6','敵の実命中率（平均）',c('hit'),.55,.95)
    if len(R)>1:
        for k,n in(('k1','1人撃破'),('k2','2人撃破'),('front3','前衛の死亡')): add('H7'+dict(k1='a',k2='b',front3='c')[k],f'隣の章との差（{n}）',[(q['chapter'],abs(q[k]-p[k])) for p,q in zip(R,R[1:]) if q['chapter']==p['chapter']+1] or [(0,0.)],None,.20)
    for k,n,l in(('weak_flier','飛行に弓',.6),('weak_cavalry','騎馬に騎馬特効',.55),('weak_armor','重装に重装特効',.45),('weak_mage','魔道士・杖に前衛',.6)):
        if any(k in r for r in R): add('H8'+dict(weak_flier='a',weak_cavalry='b',weak_armor='c',weak_mage='d')[k],f'{n}（HPの減り）',c(k),l)
    return J
# ---- I ボス ----
def boss_eval(D,tid,ch,N=1500,seed=1,light=False,**kw):
    r=D.chapter(ch); t=D.bossj['templates'][tid]; kind=t['kind']; X,b=D.boss(tid,r,**kw); X.no_break=False; std=D.party_options(X,r,b,False); ful=D.party_options(X,r,b,True); d=DP(X,std); f=DP(X,ful); o=dict(template=tid,kind=kind,chapter=ch,hp=d.H,shields=X.shields)
    s=d.turn(6)[1]; o['std']=[x[0] for x in s]; o['std_avg']=[x[2] for x in s]; F_=f.turn(4 if kind=='grand' else 3)[1]; o['full']=[x[0] for x in F_]; o['full_party']=[x[1] for x in F_]
    o['solo_kill']=max(sum(p for z,q,p in ds[X.shields] if z>=d.H) for L in ful.values() for _,_,ds in L); o['solo_break']=max(sum(p for z,q,p in ds[X.shields] if q==0 and z<d.H) for L in ful.values() for _,_,ds in L)
    if kind=='chapter':
        o['break4']=d.turn(4,'break')[1][3][0]
        X.no_break=True; n=DP(X,D.party_options(X,r,b,False)); o['no_break6']=n.turn(6)[1][5][0]; X.no_break=False
        if not light:
            best=[(d.multi(p,3,melee=1),list(p)) for p in itertools.combinations(sorted(std),3)]   # 近接1枠・間接2枠の3人で3ターン。全56編成
            z=max(best,key=lambda q:q[0][2]); o['reach3']=z[0]; o['reach3_party']=z[1]
    if kind=='grand':
        V=d.turn(6)[0]; c=sorted(((float(V[k][int(d.H*.6),X.shields]),sorted(k[0])) for k in V if len(k[0])==6 and k[1]==6),reverse=True)[:8]; z=max(((d.multi(p,2),p) for _,p in c),key=lambda q:q[0][1]); o['two_turn']=z[0]; o['two_turn_party']=z[1]
    x=Ctx(D,r,N,seed); ls=[];dd=[]
    for c in FR[x.t]:
        T_=x.P(c); q=B.fight(D,X,T_,N,x.rng('boss',tid,c)); ls.append(float(np.mean(1-q['hpd']/T_.u['maxhp']))); dd.append(float((q['hpd']<=0).mean()))
    o['atk_loss']=float(np.mean(ls)); o['atk_dead']=max(dd); return o
def judge_i(R):
    J=[]
    def add(i,name,kinds,fn,lo=None,hi=None):
        v=[(fn(r),f"{r['template']}@{r['chapter']}") for r in R if r['kind'] in kinds and fn(r) is not None]
        if not v: return
        bad=[k for x,k in v if (lo is not None and x<lo-1e-9) or (hi is not None and x>hi+1e-9)]; J.append(dict(id=i,name=name,low=lo,high=hi,min=min(v)[0],max=max(v)[0],ok=not bad,bad=bad))
    C=('chapter',); A=('mini','chapter','grand')
    add('I1','章ボス：標準＋戦技の3人で1ターン撃破',C,lambda r:r['std'][2],None,.25); add('I2','章ボス：特効・勇者込みの3人で1ターン撃破',C,lambda r:r['full'][2],None,.5); add('I3a','章ボス：標準＋戦技の5人',C,lambda r:r['std'][4],.5); add('I3b','章ボス：標準＋戦技の6人',C,lambda r:r['std'][5],.7)
    add('I4','全型：1人の1戦闘で撃破',A,lambda r:r['solo_kill'],None,.05); add('I5','全型：1人の1戦闘で盾を全破壊',A,lambda r:r['solo_break'],None,.10); add('I6','章ボス：4人で盾を全破壊',C,lambda r:r.get('break4'),.6); add('I7','章ボス：盾が割れない時に6人の撃破率が下がる幅',C,lambda r:r['std'][5]-r['no_break6'],.4)
    add('I8a','全型：通常攻撃で前衛が失うHP',A,lambda r:r['atk_loss'],.30,.75); add('I8b','全型：通常攻撃で前衛が倒れる（最大）',A,lambda r:r['atk_dead'],None,.10); add('I9','章ボス：近接1・間接2の3人で3ターン以内',C,lambda r:r['reach3'][2] if 'reach3' in r else None,.5)
    add('I10a','小ボス：標準2人',('mini',),lambda r:r['std'][1],None,.35); add('I10b','小ボス：標準4人',('mini',),lambda r:r['std'][3],.7)
    add('I11a','大ボス：特効込み4人で1ターン',('grand',),lambda r:r['full'][3],None,.25); add('I11b','大ボス：標準6人で1ターン',('grand',),lambda r:r['std'][5],None,.6); add('I11c','大ボス：標準6人で2ターン',('grand',),lambda r:r['two_turn'][1],.8); return J
# ---- J 勢力と魔物 ----
def gain(k,b1,b2,c1,c2,hp):
    """対策の効き。1人の1戦闘と2人の合計の、撃破率の上がり幅の大きいほう"""
    r=lambda z:float((z>=hp).mean()); o=dict(name=k['name'],kind='kill',one=[r(b1),r(c1)],two=[r(b2),r(c2)]); o['gain']=max(r(c1)-r(b1),r(c2)-r(b2)); return o
def squads(D,ch,N=1500,seed=1):
    r=D.chapter(ch); x=Ctx(D,r,N,seed); t=x.t; P=x.P; o=OT[t]; st=str(t); out=dict(chapter=ch,level=r['player_level']); sq=[x.E['sword'],x.E['lance'],x.E['axe']]
    fr=lambda q,tag:float(np.mean([x.gang(P(c),q,tag,c)['dead'].mean() for c in FR[t]])); out['human_front']=float(np.mean([np.mean([x.gang(P(c),q,'h',c,i)['dead'].mean() for i,q in enumerate(perms(sq))]) for c in FR[t]])); M={}
    for i in D.facj['monsters']:
        S1=D.mon_side(i,r); m={}; fs=[S1]*3 if 'weapon_alt' not in D.facj['monsters'][i] else [S1,D.mon_side(i,r,alt=True),S1]; m['front3']=fr(fs,'m'+i); hp=int(S1.u['hp'][0])
        lig=o['staff'] if t>1 else 'mage'; lw=dict(D='light_tome',C='holy_light_tome',B='divine_tome')[r['player_weapon_rank']]; U=P(lig,lw); m['light']=float(np.mean(1-B.fight(D,U,S1,N,x.rng('l',i))['hpd']/hp)); m['mage_fire']=float(np.mean(1-B.fight(D,P(o['mage']),S1,N,x.rng('mf',i))['hpd']/hp))
        att=[*FR[t],o['cavalry'],o['bow'],o['mage'],o['thief']]; Z=np.array([x.dmg(P(c),S1,c,'mon',i) for c in att]); q=np.take_along_axis(Z,np.argsort(x.rng('mx',i).random((len(att),N)),0)[:2],0).sum(0); m['std2']=float((q>=hp).mean()); q2=x.dmg(P(o['mage'],D.weapon(o['mage'],x.b,'fire')),S1,'mm',i)+x.dmg(P(o['mage'],D.weapon(o['mage'],x.b,'thunder')),S1,'mn',i); m['mage2']=float((q2>=hp).mean()); M[i]=m
    out['monsters']=M; F_={}; who=dict(front=None,lance=FR[t][2],axe=FR[t][3],swift=FR[t][0],mage=o['mage'],bow=o['bow'],pegasus=o['pegasus'],armor=o['armor']); six=[*FR[t],o['armor'],o['cavalry'],o['pegasus'],o['bow'],o['mage']]
    for i,f in D.facj['factions'].items():
        Q=[x.a.side(u['cls'],x.e,'enemy',w=D.W[u['weapon']]) for u in f['sample_squads'][st]]; loss=lambda c,**k:float(np.mean(1-x.gang(P(c,**k),Q,'q',i,c,*k)['hp']/P(c).u['maxhp'])); L={c:loss(c) for c in six}; front=np.mean([L[c] for c in FR[t]]); avg=float(np.mean([front,*[L[c] for c in six[4:]]])); cs=[]
        for k in f['counters']:
            if k['kind']=='take': 
                w=who[k['who']]; y=L[w]
                if k.get('acc') or k.get('item'):   # 聖水は使った直後の魔防+7で計算（毎ターン1ずつ減る）
                    T_=P(w,acc=k.get('acc')); T_.u=dict(T_.u,res=T_.u['res']+(7 if k.get('item')=='pure_water' else 0)); y=float(np.mean(1-x.gang(T_,Q,'q',i,w)['hp']/T_.u['maxhp']))
                cs.append(dict(name=k['name'],kind='take',gain=float(front-y)))
            elif k['kind']=='kill':
                if k.get('weapon') and not x.spec: continue
                T_=Q[k['vs']]; hp=int(T_.u['hp'][0]); base=[x.dmg(P(c),T_,'cb',i,k['vs'],c) for c in FR[t]]; ix=x.rng('cx',i).integers(0,4,(2,N)); A_=np.array(base); s1=A_[ix[0],np.arange(N)]; s2=A_[ix[1],np.arange(N)]
                if k['who']=='front':   # 前衛どうし。相手が森にいる時と、森から出た時を比べる
                    if not k.get('base_terrain'): continue
                    X_=x.a.side(f['sample_squads'][st][k['vs']]['cls'],x.e,'enemy',w=T_.w,terrain=tuple(k['base_terrain'])); q=np.array([x.dmg(P(c),X_,'cf',i,c) for c in FR[t]]); z=q[ix[0],np.arange(N)]; cs.append(gain(k,z,z+q[ix[1],np.arange(N)],s1,s1+s2,hp)); continue
                cnt=x.dmg(P(who[k['who']],k.get('weapon')),T_,'cc',i,k['name']); cs.append(gain(k,s2,s1+s2,cnt,cnt+s2,hp))
        F_[i]=dict(loss=avg,loss_by=L,counters=cs,best_gain=max([c['gain'] for c in cs],default=0.))
    out['factions']=F_; return out
def judge_j(R):
    J=[]
    def add(i,name,v,lo=None,hi=None):
        bad=[k for x,k in v if (lo is not None and x<lo) or (hi is not None and x>hi)]; J.append(dict(id=i,name=name,low=lo,high=hi,min=min(v)[0],max=max(v)[0],ok=not bad,bad=bad))
    ms=list(R[0]['monsters']); a=lambda r,k:float(np.mean([m[k] for m in r['monsters'].values()]))
    add('J1','魔物の小隊と人間の小隊の差（6系統の平均）',[(abs(a(r,'front3')-r['human_front']),f"@{r['chapter']}") for r in R],None,.15); add('J1x','同（系統ごと。参考）',[(abs(r['monsters'][m]['front3']-r['human_front']),f"{m}@{r['chapter']}") for r in R for m in ms],None,.15)
    add('J2a','光魔法1戦闘のHPの減り（6系統の平均）',[(a(r,'light'),f"@{r['chapter']}") for r in R],.45); add('J2b','光÷炎の魔道士（6系統の平均どうし）',[(a(r,'light')/max(a(r,'mage_fire'),.01),f"@{r['chapter']}") for r in R],1.4)
    add('J3a','光なしの標準2人で撃破（ゴーレム以外）',[(r['monsters'][m]['std2'],f"{m}@{r['chapter']}") for r in R for m in ms if m!='golem'],.35); add('J3b','ゴーレムを魔道士2人で撃破',[(r['monsters']['golem']['mage2'],f"golem@{r['chapter']}") for r in R],.5)
    v=[]
    for r in R:
        F_={k:f['loss'] for k,f in r['factions'].items() if k!='unaffiliated'}; c=np.mean(list(F_.values())); v+=[(abs(x-c),f"{k}@{r['chapter']}") for k,x in F_.items()]
    add('J4','10勢力の小隊の強さの差',v,None,.12); add('J5','勢力ごとの対策の効き（章ごと）',[(r['factions'][k]['best_gain'],f"{k}@{r['chapter']}") for r in R for k in r['factions'] if k!='unaffiliated'],.15); return J
def judge25(D,N=2000,seed=1,core=True):
    for i in [i for i,w in D.W.items() if w['category']=='natural']: del D.W[i]   # 魔物の自然武器は武器の比較（C7）に入れない
    a=B.Audit(D,N,seed); a.core=core; return a.run()
