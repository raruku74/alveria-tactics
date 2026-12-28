"""3つのJSONを読んで、検証用の「敵・ボス・魔物」を組み立てる。数値はすべてJSON側にあり、ここには持たない。"""
from boss_core import *
def loadj(p): return json.load(open(p,encoding='utf-8'))
class R4(Data):
    def __init__(s,path=HERE,docs=None,variant='mid',cap=True,g=1.0,ev=None):
        super().__init__(R03); d=docs or {k:loadj(os.path.join(path,f)) for k,f in dict(enemy='enemy_scaling_master.json',boss='boss_templates_master.json',fac='factions_monsters_master.json').items()}
        s.enemyj,s.bossj,s.facj=d['enemy'],d['boss'],d['fac']; ej=s.enemyj; lv=tuple(ej['curve_levels'])
        s.setup(lv,{k:dict(v,rows=tuple(tuple(v['curve'][str(l)][q] for q in S) for l in lv)) for k,v in ej['templates'].items()},ej['class_to_template'])
        s.use(variant); s.g=g; s.ev=dict(cap=15) if cap else {}; s.ev.update(ev or {}); s.CH=ej['chapters']
        for i,m in s.facj['monsters'].items():
            s.C['mon_'+i]=dict(name=m['name'],movement=m['movement'],families=m['families'],traits=m['traits'],tier=0,line='魔物',class_skill=m['class_skill'],promotes_from=[],break_immune=m.get('break_immune',False))
        for i,w in s.facj['natural_weapons'].items():
            for r,v in w['by_rank'].items(): s.W[f'{i}_{r}']=dict(id=f'{i}_{r}',name=w['name'],family=w['family'],kind=w['kind'],rank=r,might=v['might'],hit=v['hit'],crit=0,weight=0,min=w['min'],max=w['max'],uses=99,category='natural',price=0,**({'debuff':w['debuff']} if w.get('debuff') else {}))
        s.K.update({i:k for i,k in s.bossj['boss_skills'].items() if 'condition' in k and i not in s.K})
    def chapter(s,c): return s.CH[c-1]
    def bands(s,r):
        """章の行 → 味方の帯と敵の帯を R03 の仕組みに登録する"""
        b,e=f"C{r['chapter']}",f"C{r['chapter']}e"; B.BANDS[b]=(r['player_level'],r['tier']); B.STD[b]=r['player_weapon_rank']; B.BANDS[e]=(r['generic_level'],r['tier']); B.STD[e]=r['enemy_weapon_rank']; return b,e
    def monster(s,i,lv,g=None):
        m=s.facj['monsters'][i]; g=s.g if g is None else g; f=lambda q:curve(s.lvs,s.tpl[m['base_template']]['rows'],lv,q); c,c1=f(g),f(1.0); t=m['stats_by_level'][str(lv)]
        u={k:np.array([max(r5(t[k]*c[k]/c1[k] if k=='hp' else t[k]+c[k]-c1[k]),0 if k!='hp' else 1)],dtype=np.int64) for k in S}   # 表の値を、元の型の伸びのずれ分だけ動かす
        u['cls']='mon_'+i; u['maxhp']=u['hp']; return u
    def mon_weapon(s,i,rank,alt=False):
        m=s.facj['monsters'][i]; w=m['weapon_alt'] if alt else m['weapon']
        return s.W[f'{w}_{rank}'] if w in s.facj['natural_weapons'] else next(x for x in s.W.values() if x['family']==w and x['rank']==rank and x['category']=='standard' and x['kind']=='physical' and not x.get('bonus') and not any(q in x['id'] for q in('naginata','katana','yumi')))
    def mon_side(s,i,r,lv=None,alt=False,**k): return B.Side(s,s.monster(i,lv or r['generic_level']),s.mon_weapon(i,r['enemy_weapon_rank'],alt),**k)
    def boss_unit(s,tid,lv,g=None,tier=None,hp=None):
        t=s.bossj['templates'][tid]; g=s.g if g is None else g; mon=t.get('monster_family'); base=(lambda q:s.monster(mon,lv,q)) if mon else (lambda q:s.enemy(t['base_template'],lv,None,q))
        u,u1=base(g),base(1.0)
        for k in S:   # 補正 = 表の値 − 元の型の値（成長のずれでは動かさない）
            if k!='hp': u[k]=np.maximum(u[k]+t['stats_by_level'][str(lv)][k]-u1[k],0)
        h=hp or t['stats_by_level'][str(lv)]['hp']; u['hp']=np.array([r5(h*int(u['hp'][0])/int(u1['hp'][0]))],dtype=np.int64); u['maxhp']=u['hp']; u['cls']='mon_'+mon if mon else t['class_by_tier'][str(tier)]; return u
    def boss_level(s,t,r): return r['mini_boss_level'] if t['kind']=='mini' else r['chapter_boss_level']
    def boss(s,tid,r,g=None,hp=None,rules=None,shields=None,no_break=False,esc=(),acc=None,terrain=(0,0)):
        """rules=None ならテンプレートの規則、{} なら新しい規則なし"""
        t=s.bossj['templates'][tid]; b,e=s.bands(r); u=s.boss_unit(tid,s.boss_level(t,r),g,r['tier'],hp); mon=t.get('monster_family')
        w=s.mon_weapon(mon,r['enemy_weapon_rank']) if mon else s.W[t['weapon_by_tier'][str(r['tier'])]]
        x=B.Side(s,u,w,extra=esc,ctx=('adjacent_ally',) if esc else (),acc=acc,terrain=terrain); ru=t['boss_rules'] if rules is None else rules
        x.shields=t['shields'] if shields is None else shields; x.weak=tuple(t['weaknesses']); x.no_break=no_break; x.cap1=ru.get('shield_cap_per_combat',99)
        x.pas=dict(guard=ru.get('damage_taken_while_shielded',1.),no_eff=int(ru.get('ignore_effective_while_shielded',False))); return x,b
    def party_options(s,x,r,b,full,classes=None,hpr=1.0):
        old=s.ev; s.ev=dict(old,**({'shield_cap':x.cap1} if x.cap1<99 else {}))
        try: return options(s,x,r['player_level'],b,full,classes or PARTY[r['tier']],hpr)
        finally: s.ev=old
