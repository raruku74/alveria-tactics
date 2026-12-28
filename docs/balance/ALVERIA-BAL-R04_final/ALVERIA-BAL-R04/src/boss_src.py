"""ボスの型の元データ。HPの倍率は src/boss_hp.json（章ごと）。能力は汎用敵のひな形＋補正。"""
RULES=dict(shield_cap_per_combat=1,damage_taken_while_shielded=.5,ignore_effective_while_shielded=True,suspend_on_full_break=True,broken_shields_return='next_turn')
REQUIRES=('shield_cap_per_combat','boss_shield_stance')
def c(base,**lv):
    """補正。base は全レベル共通、lv は能力ごとの {レベル:値}（間は直線）"""
    ks=sorted({l for v in lv.values() for l in v}) or [2]; o={}
    for k in ks:
        d=dict(base)
        for s,v in lv.items():
            a=max([q for q in v if q<=k] or [min(v)]); b=min([q for q in v if q>=k] or [max(v)]); d[s]=v[a] if a==b else v[a]+(v[b]-v[a])*(k-a)/(b-a)
        o[str(k)]={s:(int(x) if float(x).is_integer() else round(x,2)) for s,x in d.items() if x}
    return o
I=('mercenary','hero','champion'); A=('armor_knight','general','marshal'); K=('cavalier','paladin','gold_knight'); M=('mage','sage','great_sage'); G=('dragon_knight','dragon_master','divine_dragon_knight'); X=('fighter','warrior','axe_hero')
MI=dict(skl=2,lck=5,res=1); CB=dict(skl=3,lck=6,res=3)
T={
 'mini_sword':dict(kind='mini',name='小ボス・剣',tpl='sword',cls=I,fam='sword',weak=('thunder','art'),shields=3,mod=c(dict(MI,spd=1),str={2:2,14:2,18:0,40:0})),
 'mini_axe':dict(kind='mini',name='小ボス・斧',tpl='axe',cls=X,fam='axe',weak=('wind','art'),shields=3,mod=c(dict(MI,spd=-1),str={2:1,14:1,23:2,27:4,35:5,40:6})),
 'mini_mage':dict(kind='mini',name='小ボス・魔道士',tpl='mage',cls=M,fam='fire',weak=('gauntlet','art'),shields=3,mod=c({**MI,'spd':-1,'def':1},mag={2:-1,29:-1,30:-3,35:0,40:0})),
 'chapter_armor':dict(kind='chapter',name='章ボス・重装',tpl='armor',cls=A,fam='lance',weak=('fire','art'),shields=4,mod=c({**CB,'skl':6,'def':-4},str={2:4,18:4,40:8})),
 'chapter_sword':dict(kind='chapter',name='章ボス・剣',tpl='sword',cls=I,fam='sword',weak=('thunder','art'),shields=4,mod=c({**CB,'spd':4,'def':2,'res':1},str={2:1,14:1,18:-1,28:-1,29:0,33:-1,40:-1})),
 'chapter_cavalry':dict(kind='chapter',name='章ボス・騎馬',tpl='cavalry',cls=K,fam='lance',weak=('ice','art'),shields=4,mod=c({**CB,'spd':4,'def':4},str={2:0,13:0,14:1,18:2,29:5,33:4,40:5})),
 'chapter_mage':dict(kind='chapter',name='章ボス・魔道士',tpl='mage',cls=M,fam='fire',weak=('gauntlet','art'),shields=4,mod=c({**CB,'res':2,'spd':-3},mag={2:-2,24:-2,28:-1,30:-4,33:-3,36:0,40:2})),
 'chapter_flier':dict(kind='chapter',name='章ボス・飛行',tpl='dragon',cls=G,fam='lance',weak=('thunder','art'),shields=4,mod=c({**CB,'skl':6,'spd':1,'def':-1},str={2:1,14:2,24:2,29:4,40:5})),
 'grand_general':dict(kind='grand',name='大ボス・将',tpl='armor',cls=A,fam='lance',weak=('fire','thunder','art'),shields=5,mod=c({'skl':7,'spd':2,'lck':8,'res':4,'def':-4},str={2:3,28:4,33:7,40:9})),
 'grand_sovereign':dict(kind='grand',name='大ボス・剣の達人',tpl='sword',cls=I,fam='sword',weak=('thunder','ice','art'),shields=5,mod=c(dict(skl=4,spd=3,lck=8,res=4),str={2:1,14:1,18:-2,40:-2})),
 'grand_dragon':dict(kind='grand',name='大型・魔竜',mon='drake',weak=('light','ice','art'),shields=5,mod=c(dict(skl=3,spd=1,lck=8,res=2),str={2:-6,18:-7,40:-7})),
 'grand_golem':dict(kind='grand',name='大型・ゴーレム［仮］',mon='golem',weak=('light','thunder','art'),shields=5,mod=c({'skl':8,'spd':1,'lck':8,'res':3,'def':-4},str={2:-4,14:-4,18:-6,28:-3,31:-4,36:-6,40:-8})),
 'grand_wolf':dict(kind='grand',name='大型・魔狼［仮］',mon='wolf',weak=('light','fire','art'),shields=5,mod=c(dict(skl=2,lck=8,res=3),str={2:0,14:1,18:2,28:4,30:3,33:3,40:5})),
}
