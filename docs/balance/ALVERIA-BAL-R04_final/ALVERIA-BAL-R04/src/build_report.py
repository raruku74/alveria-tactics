"""results/ の数字から監査レポート（BALANCE_AUDIT.md）を書く。本文の数字は手で打たず、結果のファイルから入れる。"""
import json,os,sys
import numpy as np
H=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); R=lambda n:json.load(open(f'{H}/results/{n}.json',encoding='utf-8')); JJ=lambda n:json.load(open(f'{H}/{n}_master.json',encoding='utf-8'))
V,M,SE,DR,EX=R('verify_full'),R('mechanism'),R('sensitivity'),R('drift'),R('extra'); E,B,F=JJ('enemy_scaling'),JJ('boss_templates'),JJ('factions_monsters'); p=lambda x,d=0:f'{x*100:.{d}f}%'; near=lambda a,b:abs(a-b)<1e-6
G=(.95,1.,1.05); seeds=sorted({r['seed'] for r in V['25']})
def it(case,g,i): return [j for r in V['25'] if r['case']==case and near(r['g'],g) for j in r['judge'] if j['id']==i]
ids=[(j['id'],j['name']) for j in V['25'][0]['judge']]
def cell(case,g,i):
    q=it(case,g,i); v=[x for x in q[0]['values'].values() if x is not None]; s=' / '.join(f'{x:.0f}' for x in v)+('件' if i=='C7' else '回') if i in('C7','D4') else ' / '.join(f'{x*100:.0f}' for x in v)+'%'; return f"{s} {'○' if all(j['ok'] for j in q) else '×'}"
def npass(case,g): return sum(all(j['ok'] for j in it(case,g,i)) for i,_ in ids)
def fails(case,g): return [i for i,_ in ids if not all(j['ok'] for j in it(case,g,i))]
JD={k:{(a.split('|')[0],float(a.split('|')[1])):x for a,x in V[k].items()} for k in('H_judge','I_judge','J_judge')}
def jt(k,skip=()):
    o=['| 番号 | 基準 | −5% | 0% | +5% |','| --- | --- | --- | --- | --- |']; f=lambda i,x:f'{x:.2f}倍' if i=='J2b' else p(x,1 if abs(x)<.1 else 0)
    for i in dict.fromkeys(a for a,_ in JD[k]):
        if i in skip: continue
        q={g:next(x for (a,h),x in JD[k].items() if a==i and near(h,g)) for g in G}; z=q[1.]; lim='・'.join(f(i,z[a])+b for a,b in(('low','以上'),('high','以下')) if z[a] is not None); o.append(f"| {i} | {z['name']}（{lim}） | "+' | '.join(f"{f(i,q[g]['min'])}〜{f(i,q[g]['max'])} {'○' if q[g]['ok'] else '×'}" for g in G)+' |')
    return '\n'.join(o)
allok=lambda k,skip=():all(x['ok'] for (i,g),x in JD[k].items() if i not in skip and .949<g<1.051)
T5=[('chapter_armor','重装'),('chapter_sword','剣'),('chapter_cavalry','騎馬'),('chapter_mage','魔道士'),('chapter_flier','飛行')]; CHS=(6,14,22)
def I(t,c,g=1.): return next(r for r in V['I'] if r['template']==t and r['chapter']==c and near(r['g'],g))
def win(m,t,c=None):
    q=[r for r in M if r['mech']==m and r['template']==t and (c is None or r['chapter']==c)]; return max(max(r['lo'].values()) for r in q),min(min(r['hi'].values()) for r in q)
def wins(m,t): return sum(win(m,t,c)[1]>win(m,t,c)[0] for c in CHS)
MN=[('none','HPだけを増やす'),('sh5','盾を5枚にする'),('guard','特効を防ぐ守り（既存の装飾品）'),('escort','護衛の隣接スキル'),('half','盾が残る間は被ダメージ半分'),('cap','盾は1人1枚'),('caphalf','1人1枚＋被ダメージ半分'),('all','**1人1枚＋被ダメージ半分＋特効×3なし**')]
mt='| 方法 | '+' | '.join(n for _,n in T5)+' | 合計 |\n| --- | '+' | '.join('---' for _ in T5)+' | --- |\n'+'\n'.join(f"| {n} | "+' | '.join(f'{wins(m,t)}/3' for t,_ in T5)+f" | {sum(wins(m,t) for t,_ in T5)}/15 |" for m,n in MN)
old=lambda t,c:next(r['at']['1'] for r in M if r['mech']=='none' and r['template']==t and r['chapter']==c and near(r['g'],1))
bt='| 型 | 章 | HP | 標準3人 | 特効込み3人 | 標準4人 | 標準5人 | 標準6人 | 5人の平均編成 | 6人の平均編成 |\n| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |\n'+'\n'.join(f"| {n} | {c} | {r['hp']} | {p(old(t,c)[0])} → **{p(r['std'][2])}** | {p(old(t,c)[1])} → **{p(r['full'][2])}** | {p(r['std'][3])} | **{p(r['std'][4])}** | **{p(r['std'][5])}** | {p(r['std_avg'][4])} | {p(r['std_avg'][5])} |" for t,n in T5 for c in CHS for r in[I(t,c)])
ct='| 章 | 段階 | 味方Lv | 一般 | 熟練 | 精鋭 | 小ボス | 章ボス | 味方の武器 | 敵の武器 | 敵の数 | 出撃 |\n|'+' --- |'*12+'\n'+'\n'.join(f"| {r['chapter']} | {r['phase']} | {r['player_level']} | {r['generic_level']} | {r['veteran_level']} | {r['elite_level']} | {r['mini_boss_level']} | {r['chapter_boss_level']} | {dict(D='鉄',C='鋼',B='銀')[r['player_weapon_rank']]} | {dict(D='鉄',C='鋼',B='銀')[r['enemy_weapon_rank']]} | {r['enemy_count']} | {r['deploy_count']} |" for r in E['chapters'])
def st(s): return ' / '.join(str(s[k]) for k in('hp','str','mag','skl','spd','def','res'))
et='| 型 | Lv1 | Lv10 | Lv20 | Lv30 | Lv40 |\n| --- | --- | --- | --- | --- | --- |\n'+'\n'.join(f"| {t['name']} | "+' | '.join(st(t['stats_by_level'][l]) for l in('1','10','20','30','40'))+' |' for i,t in E['templates'].items() if i in('sword','armor','cavalry','pegasus','dragon','bow','mage','mage_elite','thief','staff'))
drift={}
for r in DR['items']:
    for j in r['judge']:
        if not j['ok']: drift.setdefault(round(r['g'],3),set()).add(j['id'])
dt='| 敵の成長のずれ | 採用候補（妨害杖の式あり）で外れる項目 |\n| --- | --- |\n'+'\n'.join(f"| {(g-1)*100:+.1f}% | {'なし（25/25）' if g not in drift else '、'.join(sorted(drift[g]))+f'（{25-len(drift[g])}/25）'} |" for g in sorted({round(r['g'],3) for r in DR['items']}))
it25='| 番号 | 基準 | 現行 0% | 採用候補＋式 −5% | 採用候補＋式 0% | 採用候補＋式 +5% | 採用候補（式なし）0% |\n| --- | --- | --- | --- | --- | --- | --- |\n'+'\n'.join(f"| {i} | {n} | {cell('current',1.,i)} | "+' | '.join(cell('candidate',g,i) for g in G)+f" | {cell('candidate_nostaff',1.,i)} |" for i,n in ids)
def mn(i,g,f=min): return f(x for j in it('candidate',g,i) for x in j['values'].values() if x is not None)
tight=[('C4c','メティオなど3発で倒れる確率（40%以下）',mn('C4c',1.05,max),'敵の成長+5%'),('C4a','遠距離魔法1発のHP減（20%以上）',mn('C4a',.95),'−5%'),('C3b','格闘の対重装（25%以下）',mn('C3b',.95,max),'−5%'),('A3','魔道士2人で重装を倒す（50%以上）',min(x for j in it('candidate',.95,'A3') for k,x in j['values'].items() if k!='Lv1'),'−5%'),('A4','重装特効のHP減（45%以上）',mn('A4',.95),'−5%'),('C1','手槍・手斧の反撃量（75%以下）',max(mn('C1',g,max) for g in G),'−5〜+5%'),('H5a','1体で満タンの前衛が倒れる（5%以下）',max(x['max'] for (i,g),x in JD['H_judge'].items() if i=='H5a' and .949<g<1.051),'+5%')]
tt='| 項目 | 一番苦しい値 | 条件 |\n| --- | --- | --- |\n'+'\n'.join(f'| {i} {n} | {p(v,1)} | {c} |' for i,n,v,c in tight)
hb={t:[r for r in SE['boss'] if r['tag']==t] for t in('base','hp70','g300','g360','tier2')}; LB=dict(base='本文の条件',hp70='味方のHPが70%',g300='味方の成長が低い（合計300%）',g360='味方の成長が高い（合計360%）',tier2='終盤も味方が上級のまま')
ht='| 条件 | 標準3人（最大） | 特効込み3人（最大） | 標準5人（最小） | 標準6人（最小） |\n| --- | --- | --- | --- | --- |\n'+'\n'.join(f"| {LB[t]} | {p(max(r['std'][2] for r in q))} | {p(max(r['full3'] for r in q))} | {p(min(r['std'][4] for r in q))} | {p(min(r['std'][5] for r in q))} |" for t,q in hb.items())
KN=dict(growth={300:'味方の成長が低い（300%）',360:'味方の成長が高い（360%）'},jitter={1:'敵の能力を1体ごとに±1ぶらす'},tier2={2:'終盤も味方が上級のまま'})
sens=[]
for k in KN:
    for v,n in KN[k].items():
        a=sorted({i for r in SE['items'] if r['kind']==k and r['v']==v and r['part']=='25' for i in r['bad']}); b=sorted({x[0] for r in SE['items'] if r['kind']==k and r['v']==v and r['part']=='H' for x in r['bad']}); sens.append(f"| {n} | {'なし' if not a else '、'.join(a)} | {'なし' if not b else '、'.join(b)} |")
sh={t:[r for r in SE['shield'] if r['tag']==t] for t in('broken','all','none')}; SL=dict(broken='全部割れた時だけ戻る（本文の仮定）',all='減った盾も毎ターン全部戻る',none='一度割れた盾は戻らない')
sht='| 盾の戻り方 | 1ターン目で撃破 | 2ターン目まで（最小〜最大） | 3ターン目まで（最小） |\n| --- | --- | --- | --- |\n'+'\n'.join(f"| {SL[t]} | {p(min(r['turns'][0] for r in q))}〜{p(max(r['turns'][0] for r in q))} | {p(min(r['turns'][1] for r in q))}〜{p(max(r['turns'][1] for r in q))} | {p(min(r['turns'][2] for r in q))} |" for t,q in sh.items())
gr=[(i,t) for i,t in B['templates'].items() if t['kind']=='grand']; gc=[8,16,25]
gt='| 型 | 章 | HP | 特効込み4人・1ターン | 標準6人・1ターン | 標準6人・2ターン |\n| --- | --- | --- | --- | --- | --- |\n'+'\n'.join(f"| {t['name']} | {c} | {r['hp']} | {p(r['full'][3])} | {p(r['std'][5])} | {p(r['two_turn'][1])} |" for i,t in gr for c in gc for r in[I(i,c)])
mi=[(i,t) for i,t in B['templates'].items() if t['kind']=='mini']; mit='| 型 | 章 | HP | 標準2人 | 標準3人 | 標準4人 |\n| --- | --- | --- | --- | --- | --- |\n'+'\n'.join(f"| {t['name']} | {c} | {r['hp']} | {p(r['std'][1])} | {p(r['std'][2])} | {p(r['std'][3])} |" for i,t in mi for c in CHS for r in[I(i,c)])
mon='| 系統 | Lv10 | Lv20 | Lv35 | 役割 |\n| --- | --- | --- | --- | --- |\n'+'\n'.join(f"| {m['name']} | {st(m['stats_by_level']['10'])} | {st(m['stats_by_level']['20'])} | {st(m['stats_by_level']['35'])} | {m['role']} |" for m in F['monsters'].values())
J1=[r for r in V['J'] if near(r['g'],1.) and r['seed']==seeds[0]]
fac='| 勢力 | 戦い方 | 小隊が与えるHP減 | 対策の例と効き目（倒しやすさ・耐えやすさの改善） |\n| --- | --- | --- | --- |\n'
for i,q in F['factions'].items():
    cs={}
    for r in J1:
        for c in r['factions'][i]['counters']: cs.setdefault(c['name'],[]).append(c['gain'])
    k=max(cs,key=lambda n:np.mean(cs[n])); fac+=f"| {q['name']} | {q['doctrine']} | {p(np.mean([r['factions'][i]['loss'] for r in J1]))} | {k}：平均+{np.mean(cs[k])*100:.0f}ポイント（章ごとに最良の対策を選ぶと、最小でも+{min(r['factions'][i]['best_gain'] for r in J1)*100:.0f}） |\n"
exo=[j for r in EX if r['case']=='candidate' for j in r['extra']]; exn=dict.fromkeys((j['id'],j['name']) for j in exo); ext='\n'.join(f"- {i} {n}："+('合格' if all(j['ok'] for j in exo if j['id']==i) else '**不合格**（'+' / '.join(f'{x*100:.0f}' for x in next(j for j in exo if j['id']==i)['values'].values())+'%）') for i,n in exn if not i.startswith('F'))
ax=lambda t,c=22,g=1.:I(t,c,g)
k1=all(npass('candidate',g)==25 for g in G); k2=allok('H_judge') and allok('I_judge') and allok('J_judge',('J1x',))
mage=[r for r in V['H'] if near(r['g'],1.) and r['chapter']>=20]
exec(open(H+'/src/report_text.py',encoding='utf-8').read())
open(H+'/BALANCE_AUDIT.md','w',encoding='utf-8').write(TXT); print(len(TXT),'字','K1',k1,'K2',k2)
