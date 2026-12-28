#!/usr/bin/env python3
"""BAL-R04 の比較と感度の試算（レポートの表のもと）。
  python3 experiments.py mech      # ボス対策の比較（仕組みごとに、基準を全部満たすHPの幅を探す）
  python3 experiments.py sens      # 味方の育ち方・個体差・手負い・盾の戻り方を変えた時
  python3 experiments.py drift     # 敵の成長のずれを±15%まで広げ、最初に崩れる項目を見る
  python3 experiments.py extra     # BAL-R03 の追加項目（B6・B7・E・F・G）を新しい敵で"""
import sys,time
from multiprocessing import Pool
from verify_r04 import *
HM=520; Y=np.arange(HM+1)
GUARD=dict(chapter_armor='iron_guard',chapter_cavalry='steed_guard',chapter_flier='sky_guard')
MECH={'none':('対策なし（HPと盾4枚だけ）',{},4,{}),'sh5':('盾5枚',{},5,{}),'guard':('特効を防ぐ守り（既存の装飾品）',{},4,dict(acc=1)),'escort':('護衛が隣にいる（隣接守備・誓いの盾）',{},4,dict(esc=('adjacent_guard','saint_king_mastery'))),
 'half':('盾が残る間、被ダメージ半分',dict(damage_taken_while_shielded=.5),4,{}),'cap':('盾は1人1枚',dict(shield_cap_per_combat=1),4,{}),'caphalf':('盾は1人1枚＋被ダメージ半分',dict(shield_cap_per_combat=1,damage_taken_while_shielded=.5),4,{}),
 'all':('盾は1人1枚＋被ダメージ半分＋特効×3なし',None,4,{}),'all3':('同（盾3枚）',None,3,{}),'all5':('同（盾5枚）',None,5,{})}
f_=lambda a,t:int(np.argmax(a<=t)) if (a<=t).any() else 9999
def curves(d,k,sh,melee=9):
    V=d.turn(k,melee=melee)[0]; o={}
    for (s,m),z in V.items():
        if m==min(melee,k) or k==0: n=len(s); o[n]=np.maximum(o.get(n,0),z[:,sh])
    return o
def mech(a):
    name,tid,c,g=a; nm,ru,sh,kw=MECH[name]; D=model(g=g); r=D.chapter(c); t=D.bossj['templates'][tid]; kw=dict(kw)
    if kw.pop('acc',None): kw['acc']=GUARD.get(tid)
    X,b=D.boss(tid,r,hp=100,rules=ru,shields=sh,**kw); lv=D.boss_level(t,r); h=lambda q:int(D.enemy(t['base_template'],lv,None,q)['hp'][0]); X.u['hp']=np.array([HM]); X.u['maxhp']=X.u['hp']; X.no_break=False
    st=curves(DP(X,D.party_options(X,r,b,False)),6,sh); fu=curves(DP(X,D.party_options(X,r,b,True)),3,sh); k=h(1.)/h(g)/h(1.)   # HP倍率（汎用敵の同じレベルを1とする）
    return dict(mech=name,label=nm,template=tid,chapter=c,g=g,lo=dict(I1=f_(st[3],.25)*k,I2=f_(fu[3],.5)*k,I4=f_(fu[1],.05)*k),hi=dict(I3a=int(Y[st[5]>=.5].max())*k,I3b=int(Y[st[6]>=.7].max())*k),base=h(1.),at={str(m):[float(st[3][min(HM,int(h(g)*m))]),float(fu[3][min(HM,int(h(g)*m))]),float(st[5][min(HM,int(h(g)*m))]),float(st[6][min(HM,int(h(g)*m))])] for m in(1,1.5,2,2.5,3,4)})
def sens(a):
    kind,v,part,seed=a; D=model(); N=1500; keep=dict(B.BANDS)
    if kind=='growth': D.ref['personal_growth_total']=v
    if kind=='jitter': D.jitter=v
    pt=(lambda r:min(r['tier'],2)) if kind=='tier2' else None
    if part=='25':
        if kind=='tier2': B.BANDS['Lv35']=(35,2)
        try: J=judge25(D,N,seed)['judge']
        finally: B.BANDS.clear(); B.BANDS.update(keep)
        return dict(kind=kind,v=v,part=part,seed=seed,bad=[j['id'] for j in J if not j['ok']],values={j['id']:{k:(None if x is None else float(x)) for k,x in j['values'].items()} for j in J if not j['ok']})
    J=judge_h(generic(D,None,N,seed,pt)); return dict(kind=kind,v=v,part=part,seed=seed,bad=[(j['id'],j['name'],round(j['min'],3),round(j['max'],3),j['bad'][:25]) for j in J if not j['ok']])
def hurt(a):
    """手負い（HP70%）の味方・味方の成長違い・上級のままの味方で、章ボスを1ターンに倒せる確率"""
    tid,c,tag=a; D=model(); r=dict(D.chapter(c))
    if tag=='g300': D.ref['personal_growth_total']=300
    if tag=='g360': D.ref['personal_growth_total']=360
    if tag=='tier2': r['tier']=min(r['tier'],2)
    X,b=D.boss(tid,r); X.no_break=False; h=.7 if tag=='hp70' else 1.; s=DP(X,D.party_options(X,r,b,False,hpr=h)).turn(6)[1]; f=DP(X,D.party_options(X,r,b,True,hpr=h)).turn(3)[1]; return dict(template=tid,chapter=c,tag=tag,std=[x[0] for x in s],avg=[x[2] for x in s],full3=f[2][0])
def back(a):
    """減った盾の戻り方を変えた時の、大ボスの2ターン・3ターン撃破（標準6人）"""
    tid,c,tag=a; D=model(); r=D.chapter(c); X,b=D.boss(tid,r); X.no_break=False; o=D.party_options(X,r,b,False); d=DP(X,o); V=d.turn(6)[0]; ps=[p for _,p in sorted(((float(V[k][int(d.H*.6),X.shields]),sorted(k[0])) for k in V if len(k[0])==6 and k[1]==6),reverse=True)[:4]]; best=None
    for p in ps:
        keep=d.opt; d.opt={k:keep[k] for k in p}; base=None; q=[]
        for t in range(3):
            W=d.turn(6,base=base)[0][frozenset(p),6]; q.append(float(W[d.H,d.S])); base=W.copy()
            if tag=='all': base[1:,:]=W[1:,[d.S]]       # 減った盾も毎ターン全部戻る
            elif tag=='broken': base[1:,0]=W[1:,d.S]    # 全部割れた時だけ戻る（本文の仮定）
        d.opt=keep; best=max(best or q,q,key=lambda z:(z[1],z[2]))
    return dict(template=tid,chapter=c,tag=tag,turns=best)
def extra(a):
    case,g,seed=a; o=judge25(model(case,g),1500,seed,False); return dict(case=case,g=g,seed=seed,extra=[dict(id=j['id'],name=j['name'],ok=None if j['ok'] is None else bool(j['ok']),values={k:(None if v is None else float(v)) for k,v in j['values'].items()}) for j in o['judge'][25:]])
def save(k,v): 
    os.makedirs(HERE+'/results',exist_ok=True); json.dump(v,open(f'{HERE}/results/{k}.json','w',encoding='utf-8'),ensure_ascii=False,indent=0,default=float); print('→',f'results/{k}.json')
if __name__=='__main__':
    w=sys.argv[1:] or ['mech','sens','drift','extra']; t=time.time(); CB=[i for i,x in R4().bossj['templates'].items() if x['kind']=='chapter']; GB=[i for i,x in R4().bossj['templates'].items() if x['kind']=='grand']
    with Pool(int(os.environ.get('JOBS',os.cpu_count()))) as P:
        if 'mech' in w: save('mechanism',P.map(mech,[(m,i,c,g) for m in MECH for i in CB for c in(6,14,22) for g in(.95,1.,1.05)],chunksize=1))
        if 'sens' in w: save('sensitivity',dict(items=P.map(sens,[(k,v,p,s) for k,v in(('growth',300),('growth',360),('jitter',1),('tier2',2)) for p in('25','H') for s in(1,2)],chunksize=1),boss=P.map(hurt,[(i,c,x) for i in CB for c in(6,14,22) for x in('base','hp70','g300','g360','tier2')],chunksize=1),shield=P.map(back,[(i,c,x) for i in GB for c in(8,16,25) for x in('broken','all','none')],chunksize=1)))
        if 'drift' in w: save('drift',dict(items=P.map(t25,[('candidate',g,s,1500,True) for g in(.85,.9,.925,.95,.975,1.,1.025,1.05,1.075,1.1,1.15) for s in(1,2)],chunksize=1),H=[x for q in P.map(tH,[(g,1,1000,list(range(1,26))[i::5]) for g in(.85,.9,.925,.95,.975,1.,1.025,1.05,1.075,1.1,1.15) for i in range(5)],chunksize=1) for x in q]))
        if 'extra' in w: save('extra',P.map(extra,[(c,1.,s) for c in('candidate','current') for s in(1,2)],chunksize=1))
    print(f'{time.time()-t:.0f}秒')
