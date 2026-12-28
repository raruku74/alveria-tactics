"""元データ（src/）→ 3つのJSON。数値を直す時は src/anchors.json・boss_hp.json・boss_src.py・factions_src.py を直してこれを回す。"""
import os,sys,json
sys.dont_write_bytecode=True
H=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.dirname(H); sys.path[:0]=[H,ROOT]
import decisions as DC, enemy_table as T, chapters as CH, factions_src as FS, boss_src as BS
from enemy_core import curve,r5,S
C3=json.load(open(ROOT+'/r03/classes_master.json')); W3=json.load(open(ROOT+'/r03/weapons_items_master.json'))
DATE='2026-12-25'
def meta(kind,**k): q=dict(enemy_scaling='enemy',boss_templates='boss',factions_monsters='fac')[kind[:-12]]; return dict(id='ALVERIA-BAL-R04',file=kind,version='1.1',version_note='1.1 は決定の記録だけを足した版。数値は 1.0 と同じ',date=DATE,approval=DC.APPROVAL[q],approval_status=DC.status(DC.UNAPPROVED[q]),based_on=['SPEC.md','公開設定','ALVERIA-BAL-R03'],not_read='【秘匿】ストーリー は開いていない。どの国がどの章で敵になるかは書いていない',name_note='［仮］が付く名前は補った仮の名前',**k)
def stats(c): return {k:r5(c[k]) for k in S}
def off(oc,l):
    """レベルごとの補正。決めたレベルの間は直線でつないで四捨五入"""
    ks=sorted(map(int,oc)); q=max(ks[0],min(l,ks[-1])); a=max(z for z in ks if z<=q); b=min(z for z in ks if z>=q); A,B_=oc[str(a)],oc[str(b)]; f=0 if a==b else (q-a)/(b-a); return {k:r5(A.get(k,0)+(B_.get(k,0)-A.get(k,0))*f) for k in {*A,*B_}}
MO=json.load(open(H+'/monster_offsets.json')) if os.path.exists(H+'/monster_offsets.json') else {}
def offm(oc,l):
    """魔物の補正。hp は倍率、ほかは足し算。間は直線"""
    ks=sorted(map(int,oc)); q=max(ks[0],min(l,ks[-1])); a=max(z for z in ks if z<=q); b=min(z for z in ks if z>=q); A,B_=oc[str(a)],oc[str(b)]; f=0 if a==b else (q-a)/(b-a); return {k:A.get(k,0)+(B_.get(k,0)-A.get(k,0))*f for k in {*A,*B_}}
def weapons(fam,kind):
    """ボスも章の帯の標準武器を使う（必殺の付く武器は、前衛が一撃で倒れる事故が出たので使わない）"""
    o={}
    for t,r in {1:'D',2:'C',3:'B'}.items(): o[str(t)]=next(i for i,w in W3['weapons'].items() if w['family']==fam and w['rank']==r and w['category']=='standard' and not any(q in i for q in('katana','naginata','yumi')))
    return o
def docs():
    from meta_text import ENEMY,BOSS,FAC,TEXT,CHAPTER_EXTRA
    rows=[]
    for r in CH.ROWS:
        x=dict(chapter=r['chapter'],progress=r['progress'],player_level=r['player_level'],generic_level=r['generic'],veteran_level=r['veteran'],elite_level=r['elite'],mini_boss_level=r['mini_boss'],chapter_boss_level=r['chapter_boss'],tier=r['tier'],player_weapon_rank=r['rank'],enemy_weapon_rank=r['enemy_rank']); x.update(CHAPTER_EXTRA(r)); rows.append(x)
    tp={}
    for i,t in T.A.items():
        L=T.LV; cu={str(l):dict(zip(S,t['rows'][k])) for k,l in enumerate(L)}
        seg=[dict(from_level=a,to_level=b,percent={k:r5(100*(cu[str(b)][k]-cu[str(a)][k])/(b-a)) for k in S}) for a,b in zip(L,L[1:]) if b-a>1]
        tp[i]=dict(name=t['name'],role=t['role'],**TEXT['templates'][i],curve=cu,growth_percent_per_level=seg,stats_by_level={str(l):stats(curve(L,t['rows'],l)) for l in range(1,41)})
    enemy=dict(_meta=meta('enemy_scaling_master.json',**ENEMY['meta']),curve_levels=list(T.LV),chapters=rows,unit_ranks=ENEMY['unit_ranks'],equipment_bands=ENEMY['equipment_bands'],templates=tp,class_to_template=T.CLASS_MAP)
    mons={}
    for i,m in FS.MON.items():
        base=T.A[m['base']]['rows']; oc=MO.get(i) or {'2':dict(m['add'],hp=m['hp'])}
        sb={}
        for l in range(1,41): c=curve(T.LV,base,l); o=offm(oc,l); sb[str(l)]={k:max(1 if k=='hp' else 0,r5(c[k]*o['hp']) if k=='hp' else r5(c[k]+o.get(k,0)),*( [sb[str(l-1)][k]] if l>1 else [] )) for k in S}   # レベルが上がって能力が下がらないようにする
        mons[i]=dict(name=m['name'],role=m['role'],movement=m['movement'],mov=m['mov'],families=m['families'],weapon=m['weapon'],**({'weapon_alt':m['alt']} if m.get('alt') else {}),traits=m['traits'],break_immune=bool(m.get('break_immune')),class_skill=m['skills'][0],ai=m['ai'],base_template=m['base'],offset_curve=oc,variants=[dict(name=n,levels=list(r)) for n,r in zip(m['names'],FS.MON_LV)],stats_by_level=sb)
    nat={i:dict(name=n['name'],family=n['family'],kind=n['kind'],min=n['min'],max=n['max'],**({'debuff':n['debuff']} if n.get('debuff') else {}),by_rank={r:dict(might=a,hit=h) for r,(a,h) in n['rows'].items()}) for i,n in FS.NATURAL.items()}
    fac={}
    for i,f in FS.F.items(): fac[i]=dict(name=f['name'],style=f['style'],doctrine=f['doctrine'],basis=[dict(kind=a,text=b) for a,b in f['basis']],classes_by_tier={str(t):v for t,v in f['classes'].items()},skills_by_rank=f['skills'],ai_mix=f['ai'],sample_squads={str(t):v for t,v in f['squads'].items()},special=f['special'],counters=f['counters'],weak_to=f['weak'])
    facs=dict(_meta=meta('factions_monsters_master.json',**FAC['meta']),ai_types=FS.AI,ai_action_order=FS.ORDER,factions=fac,natural_weapons=nat,monsters=mons)
    HPJ=json.load(open(H+'/boss_hp.json')) if os.path.exists(H+'/boss_hp.json') else {}
    bt={}
    for i,t in BS.T.items():
        mon=t.get('mon'); rows_=T.A[FS.MON[mon]['base'] if mon else t['tpl']]['rows']; hp=HPJ.get(i,{'2':40,'40':150}); hl=sorted(map(int,hp)); sb={}; mo=(MO.get(mon) or {'2':dict(FS.MON[mon]['add'],hp=FS.MON[mon]['hp'])}) if mon else None; oc=t['mod'] if '2' in t['mod'] else {'2':t['mod']}
        for l in range(2,41):
            c=curve(T.LV,rows_,l); q=max(hl[0],min(l,hl[-1])); a=max(z for z in hl if z<=q); b=min(z for z in hl if z>=q); h=hp[str(a)] if a==b else hp[str(a)]+(hp[str(b)]-hp[str(a)])*(q-a)/(b-a)
            o=off(oc,l); om=offm(mo,l) if mo else {}; u={k:max(0,r5(c[k]+om.get(k,0))+o.get(k,0)) for k in S if k!='hp'}; u['hp']=r5(h); sb[str(l)]=u
        bt[i]=dict(name=t['name'],kind=t['kind'],**({'monster_family':mon} if mon else {'base_template':t['tpl'],'class_by_tier':{str(k+1):c for k,c in enumerate(t['cls'])},'weapon_family':t['fam'],'weapon_by_tier':weapons(t['fam'],t['kind'])}),shields=t['shields'],weaknesses=list(t['weak']),offset_curve=oc,boss_rules=BS.RULES,requires=list(BS.REQUIRES),**TEXT['bosses'][i],stats_by_level=sb)
    boss=dict(_meta=meta('boss_templates_master.json',**BOSS['meta']),boss_rules_note=BOSS['rules'],boss_skills=BOSS['skills'],templates=bt,comparison=BOSS.get('comparison',[]))
    return dict(enemy=enemy,boss=boss,fac=facs)
if __name__=='__main__':
    d=docs()
    for k,f in dict(enemy='enemy_scaling_master.json',boss='boss_templates_master.json',fac='factions_monsters_master.json').items(): json.dump(d[k],open(f'{ROOT}/{f}','w',encoding='utf-8'),ensure_ascii=False,indent=1); print(f,os.path.getsize(f'{ROOT}/{f}'))
