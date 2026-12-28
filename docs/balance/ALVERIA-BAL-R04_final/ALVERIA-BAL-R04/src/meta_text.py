"""JSONに入れる説明文と、章ごとの編成の目安。"""
import math
def r5(x): return int(math.floor(x+.5+1e-9))
def phase(x): return '序盤' if x<.29 else '中盤' if x<.67 else '終盤'
def CHAPTER_EXTRA(r):
    x=r['progress']; n=r5(11+17*x); lv=r['player_level']; ph=phase(x); c=r['chapter']
    mix={'序盤':dict(sword=20,lance=20,axe=20,bow=12,mage=8,thief=6,cavalry=6,armor=4,staff=4),'中盤':dict(sword=12,lance=14,axe=13,armor=8,cavalry=11,flier=8,bow=12,mage=11,thief=5,staff=6),'終盤':dict(sword=11,lance=12,axe=11,armor=10,cavalry=12,flier=11,bow=10,mage=13,thief=4,staff=6)}[ph]
    el=0 if lv<8 else 1 if ph=='序盤' else 2 if ph=='中盤' else 3; vt=r5(n*(.10 if ph=='序盤' else .18 if ph=='中盤' else .22))
    return dict(phase=ph,enemy_count=n,deploy_count=r5(6+6*min(1,x*1.6)),rank_mix=dict(generic=n-el-vt,veteran=vt,elite=el),role_mix_percent=mix,skill_holder_percent=[10,15] if ph=='序盤' else [20,30] if ph=='中盤' else [30,40] if x<.96 else [40,50],
        max_per_chapter=dict(thunder_tome=0 if lv<10 else 1 if lv<20 else 2,indirect_axe_lance=0 if lv<12 else 3 if lv<28 else 4,effective_weapon=0 if lv<12 else 2,killer_weapon=0 if lv<15 else 1,brave_weapon=0 if lv<30 else 1,siege_tome=0 if lv<20 else 1 if lv<30 else 2,siege_uses=3,status_staff=0 if lv<20 else 1 if lv<30 else 2,status_staff_uses=3),
        **({'note':'第1章は稼働中の units_ch01.json が正。この行は比較用で、上書きしない'} if c==1 else {}))
def t(cls,fam,ai,weak,use,skills): return dict(classes_by_tier={str(i+1):c for i,c in enumerate(cls)},weapon_families=fam,default_ai=ai,weak_to=weak,use=use,skills_by_rank=dict(generic=[],veteran=skills[:1],elite=skills))
TP={
 'sword':t(['mercenary','hero','champion'],['sword'],'squad_linked','槍。守備は並','標準の前衛。命中が安定している',['mercenary_mastery','hero_mastery']),
 'swift_sword':t(['myrmidon','swordmaster','sword_saint'],['sword'],'range_trigger','槍・弓・重装。打たれ弱い','速さで追撃を狙う。1章に2〜3体まで',['myrmidon_mastery','swordmaster_mastery']),
 'lance':t(['soldier','halberdier','holy_lancer'],['lance'],'guard_hold','斧・魔法','横に並んで通路をふさぐ',['soldier_mastery','halberdier_mastery']),
 'axe':t(['fighter','warrior','axe_hero'],['axe'],'charge','剣・魔法。命中が低い','高い火力。速い相手にはほぼ当たらない',['fighter_mastery','warrior_mastery']),
 'fist':t(['brawler','grappler','master_monk'],['gauntlet'],'charge','重装・弓','速さと手数。盾を割る役の見本',['brawler_mastery','grappler_mastery']),
 'armor':t(['armor_knight','general','marshal'],['lance','axe'],'guard_hold','魔法・重装特効','物理2人では抜けない壁。1章に数体まで',['armor_knight_mastery','general_mastery']),
 'cavalry':t(['cavalier','paladin','gold_knight'],['lance','sword'],'charge','騎馬特効・狭い所','足で後衛を狙う',['cavalier_mastery','paladin_mastery']),
 'horse_archer':t(['light_cavalry','nomad_cavalry','steppe_general'],['bow'],'range_trigger','騎馬特効・隣接','撃って2マス下がる',['light_cavalry_mastery','bow_knight_mastery']),
 'heavy_cavalry':t([None,'great_knight','heavy_cavalry_general'],['axe','lance'],'charge','騎馬特効・重装特効・魔法','遅いが硬い騎馬。中盤から',['great_knight_mastery','heavy_cavalry_general_mastery']),
 'pegasus':t(['pegasus_knight','falcon_knight','divine_pegasus'],['lance'],'range_trigger','弓・風魔法','魔道士を狙う。守備は低い',['pegasus_knight_mastery','falcon_knight_mastery']),
 'dragon':t(['dragon_knight','dragon_master','divine_dragon_knight'],['axe','lance'],'squad_linked','弓・風魔法・魔法全般','空から来る硬い前衛',['dragon_knight_mastery','dragon_master_mastery']),
 'bow':t(['archer','sniper','divine_archer'],['bow'],'range_trigger','隣接されると反撃できない','飛行を落とす。砦や高台に置く',['archer_mastery','sniper_mastery']),
 'crossbow':t([None,'crossbowman','heavy_crossbow_general'],['crossbow'],'guard_hold','隣接・追撃なし','一撃が重い固定砲台。中盤から',['crossbowman_mastery','heavy_crossbow_general_mastery']),
 'mage':t(['mage','sage',None],['fire','wind','ice','thunder'],'squad_linked','前衛に近づかれると倒れる','重装を削る。雷の書は必殺が出るので印を付けた敵だけに持たせる',['mage_mastery','sage_mastery']),
 'mage_elite':t([None,None,'great_sage'],['fire','wind','ice','thunder'],'squad_linked','前衛に近づかれると倒れる。盾役は聖水や魔封じの盾で備える','精鋭だけ。1章に1〜2体まで、印を付けて見せる。重装を2人で倒す役。HPの低い斧の最上級は1体でも危ない',['great_sage_mastery','sage_mastery']),
 'dark_mage':t(['dark_mage','sorcerer','druid'],['dark'],'range_trigger','光魔法・物理','遅いが魔防が高い。弱体役',['dark_mage_mastery','sorcerer_mastery']),
 'thief':t(['thief','rogue','spy'],['sword'],'objective','重装・範囲で囲む','宝箱と村を狙う。火力は低い',['thief_mastery','rogue_mastery']),
 'hidden':t(['shinobi','jonin','kage_leader'],['hidden'],'range_trigger','重装・弓','先に弱体をかける希少な役。1章に0〜2体',['shinobi_mastery','jonin_mastery']),
 'staff':t(['cleric','bishop','saint'],['staff'],'objective','物理全般','回復が基本。妨害杖は章ごとの上限を守る',['cleric_mastery','bishop_mastery']),
}
def b(esc,ai,beat,weakness,signal,skills=()): return dict(escorts=esc,ai=ai,how_to_beat=beat,known_weakness=weakness,signal=signal,skills=list(skills))
E2=lambda a,b_: [dict(template=a,count=1,place='左右どちらかに隣接'),dict(template=b_,count=1,place='後ろ1〜2マス')]
BO={
 'mini_sword':b(E2('lance','bow'),'guard_hold','雷か戦技で盾を3枚割り、1.5倍の一撃で倒す。4人がかりが目安','2人では盾を割り切れないので、少人数の別働隊には荷が重い','盾3枚の表示'),
 'mini_axe':b(E2('sword','bow'),'range_trigger','剣か風で盾を割る。命中が低いので速い役が前に立てる','速い剣士に受けられると攻撃が当たりにくい','盾3枚の表示'),
 'mini_mage':b(E2('armor','lance'),'squad_linked','格闘か戦技で盾を割る。隣に寄れば倒せる','魔防の高い天馬騎士に受けられる','盾3枚の表示'),
 'chapter_armor':b([dict(template='lance',count=2,place='左右に隣接。隣接守備のスキルを持つ'),dict(template='staff',count=1,place='後ろ2マス')],'guard_hold','炎か重装特効で盾を割る。特効は盾を削れるが、×3の威力は全部割った後だけ','動かないので、遠距離魔法と長弓で時間をかけて削られる','盾4枚＋「盾の構え」の印。全破壊で印が消える',['general_mastery']),
 'chapter_sword':b([dict(template='sword',count=1,place='隣接'),dict(template='bow',count=2,place='後ろ1〜2マス')],'squad_linked','雷か槍で盾を割る。速いので追撃は期待しない','重装に受けられると火力が落ちる','同上',['hero_mastery']),
 'chapter_cavalry':b([dict(template='cavalry',count=2,place='小隊連動')],'charge','氷か騎馬特効で盾を割る。通路をふさいで足を止める','突撃してくるので、待ち伏せで先手を取られやすい','同上',['paladin_mastery']),
 'chapter_mage':b([dict(template='armor',count=1,place='前をふさぐ'),dict(template='mage',count=1,place='隣')],'range_trigger','格闘か、相性の良い魔法で盾を割る。物理に弱い','護衛の重装を抜かれると一気に崩れる','同上',['sage_mastery']),
 'chapter_flier':b([dict(template='dragon',count=1,place='小隊連動'),dict(template='pegasus',count=1,place='小隊連動')],'charge','弓・風・雷で盾を割る。弓の×3は全部割った後だけ','弓が3人以上いる編成には早く倒される','同上',['dragon_master_mastery']),
 'grand_general':b([dict(template='armor',count=2,place='左右に隣接'),dict(template='mage',count=2,place='後ろ')],'guard_hold','2ターンかける。1ターン目に盾を減らし、2ターン目に割って倒す','減った盾は戻らない決まりなので、毎ターン1枚ずつ削る遅い戦い方でも崩せる','盾5枚。奥義の攻撃範囲を1ターン前に表示',['marshal_mastery']),
 'grand_sovereign':b([dict(template='sword',count=2,place='隣接'),dict(template='staff',count=1,place='後ろ')],'squad_linked','雷・氷・戦技で盾を割る。2ターン前提','重装の壁に弱い','同上',['champion_mastery']),
 'grand_dragon':b([dict(monster='drake',count=2,place='左右2マス')],'charge','光・氷・戦技で盾を割る。光の×3は全部割った後だけ','魔法に弱いので魔道士が多い編成が有利','吐息の奥義の範囲を1ターン前に表示'),
 'grand_golem':b([dict(monster='skeleton',count=3,place='周囲2マス')],'guard_hold','光か雷で盾を割る。物理は通りにくい','足が遅く、離れて削られる。離れた相手への攻撃手段が要る','周囲1マスの叩きつけを1ターン前に表示'),
 'grand_wolf':b([dict(monster='wolf',count=2,place='小隊連動')],'squad_linked','光か炎で盾を割る。足が速いので後衛を囲んで守る','守備が低い。盾が無くなると早い','跳びかかる相手を1ターン前に表示'),
}
TEXT=dict(templates=TP,bosses=BO)
ENEMY=dict(
 meta=dict(
  how_to_use=['stats_by_level のレベルの行を、そのまま敵の能力に入れる。個体ごとの乱数は足さない','章の数が25から変わったら、progress（0〜1）か player_level で chapters を引き直す','兵種は class_to_template で型に変える。兵種の基礎値や成長補正は足さない（昇格の分も表に入っている）'],
  rounding='curve を直線でつなぎ、四捨五入した整数が stats_by_level',
  stat_order=['hp','str','mag','skl','spd','lck','def','res'],
  drift_test='敵の伸び全部（Lv1からの差）に0.95／1.05を掛けて検証した',
  added_fields=['curve','curve_levels','growth_percent_per_level','stats_by_level','chapters','unit_ranks','equipment_bands','class_to_template','max_per_chapter','role_mix_percent','rank_mix'],
  engine_note='units_ch01.json の形は手元にないので、キー名はこのファイル独自。取り込む時に対応づけが要る',
  do_not_import=['第1章の行（稼働中の units_ch01.json が正）','growth_percent_per_level（読むための参考。計算には使わない）','max_per_chapter の status_staff（妨害杖の命中の式をGodotに実装するまで0にする）','skills_by_rank（極意スキルはまだ提案）'],
  assumptions=['味方は BAL-R03 の標準キャラ（個人成長330%、上級Lv15、最上級Lv30）','終盤の一般兵は上級のまま。最上級は精鋭とボスだけ','敵の武器は味方より少し遅れて次の帯になる（鋼はLv15、銀はLv30）','敵の数は BAL-R03 と同じ仮定（11〜28体）']),
 unit_ranks=dict(generic=dict(name='一般兵',level='generic_level',weapon='章の帯の標準武器'),veteran=dict(name='熟練兵［仮］',level='veteran_level',weapon='標準武器。特効か間接を1つまで',skills='1つ'),elite=dict(name='精鋭［仮］',level='elite_level',weapon='特効・キラー・勇者のどれか1つまで。アイコンで見せる',skills='2つ',tier='Lv30以上なら最上級の兵種にしてよい')),
 equipment_bands=dict(
  D=dict(name='鉄',enemy_level=[1,14],standard=dict(sword='iron_sword',lance='iron_lance',axe='iron_axe',bow='iron_bow',crossbow='iron_crossbow',gauntlet='gauntlets',hidden='shuriken',fire='fire_tome',wind='wind_tome',ice='ice_tome',thunder='thunder_tome',dark='dark_tome',light='light_tome')),
  C=dict(name='鋼',enemy_level=[15,29],standard=dict(sword='steel_sword',lance='steel_lance',axe='steel_axe',bow='steel_bow',crossbow='steel_crossbow',gauntlet='steel_gauntlets',hidden='steel_shuriken',fire='blaze_tome',wind='gale_tome',ice='blizzard',dark='abyss_tome',light='holy_light_tome')),
  B=dict(name='銀',enemy_level=[30,40],standard=dict(sword='silver_sword',lance='silver_lance',axe='silver_axe',bow='silver_bow',crossbow='silver_crossbow',gauntlet='silver_gauntlets',hidden='silver_shuriken',fire='volganon',dark='abyss_tome',light='divine_tome'))))
BOSS=dict(
 meta=dict(
  how_to_use=['stats_by_level の行を、ボスのレベル（章ボスは味方の想定レベル+3、小ボスは+2）で引く','HPは boss_rules の2つの規則が動く前提で決めた。規則が入るまでは取り込まない','第1章のボスは稼働中のまま変えない。テンプレートは第2章から'],
  drift_test='敵の伸びと同じく0.95／1.05を掛け、HPも同じ割合で動かして検証した',
  added_fields=['boss_rules','boss_skills','requires','shields','weaknesses','offset_curve','escorts','signal','how_to_beat','stats_by_level','monster_family','comparison'],
  do_not_import=['この表のHPだけを、boss_rules なしで入れること（3人で倒されたままになる）','大ボスの奥義（予告つき範囲攻撃）。まだ数値の検証をしていない'],
  assumptions=['1ターンに味方1人が1回ずつ攻撃する','味方に一番有利な編成と順番で計算した上限の値。実際の撃破率はこれより低い','全部割れた盾は次のターンに全部戻る。減っただけの盾は戻らない（SPECに書かれていない仮定）','護衛の攻撃と、ボスの回復は入れていない']),
 rules=dict(
  shield_cap_per_combat=dict(name='盾は1人1枚',text='味方1人の1戦闘で削れる盾は1枚まで。連撃や追撃でも2枚目は削れない',status='採用候補（2026-12-25 ラルク。正式承認ではない）。未実装。既存の籠手の shield_cap と同じ仕組みを、ボス側に持たせる'),
  boss_shield_stance=dict(name='盾の構え［仮］',text='盾が1枚でも残る間は、受けるダメージが半分（端数切り捨て）になり、特効の威力×3を受けない。特効でも盾は削れる。盾が0枚になると、半減も特効無効も、その場で両方止まる',forecast_ui='戦闘予測に「盾防御中（半減・特効無効）」と明記する',status='採用候補（2026-12-25 ラルク。正式承認ではない）。未実装。SPECの「ボスの固有パッシブを止める選択肢」を、全破壊した時に使う')),
 skills=dict(boss_shield_stance=dict(name='盾の構え［仮］',condition='shield_up',effect=dict(damage_taken=.5,ignore_effective=True),status='adoption_candidate',engine_status='未実装。condition の shield_up が新しい')))
FAC=dict(
 meta=dict(
  how_to_use=['classes_by_tier は敵の兵種の割合（%）。能力は enemy_scaling_master.json の型を使う','勢力ごとの能力差は付けていない。違いは兵種・武器・AI・地形で出す','basis に、公開設定に書いてあることと推定したことを分けて書いた'],
  added_fields=['classes_by_tier','ai_mix','sample_squads','counters','basis','natural_weapons','monsters','offset_curve','variants','stats_by_level','break_immune'],
  do_not_import=['妨害杖（silence_staff・sleep_staff・freeze_staff・draw_staff）を敵に持たせること。命中の式をGodotに実装してから','skills_by_rank（極意スキルはまだ提案）','siege_crossbow などの固定砲台。設置物の仕組みがまだない'],
  assumptions=['兵種の割合はすべて推定。どの国が敵になるかは決めていない','魔物の武器は、既存の武器種（格闘・闇・炎）を使って三すくみに入れた','大型の魔物も1マス扱い']))
