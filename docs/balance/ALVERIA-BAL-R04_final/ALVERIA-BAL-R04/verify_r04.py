#!/usr/bin/env python3
"""ALVERIA-BAL-R04 検証スクリプト。3つのJSONと r03/ だけを読んで、合格基準（CRITERIA.md）を全部測り直す。
  python3 verify_r04.py            # 既定。1分前後。25項目＋敵25章＋ボスと勢力は代表の章、成長のずれ -5/0/+5%
  python3 verify_r04.py --full     # 全章・乱数の種3つ・±15%まで。4コアで約10分
  python3 verify_r04.py --check    # JSONの整合だけ（数秒）
  python3 verify_r04.py --only boss --chapters 6,14,22 --drift 1.0
必要: Python 3.10以上、numpy。R03の計算（r03/balance_sim.py）は変えていない。"""
import argparse,time,sys
from multiprocessing import Pool
from checks import *
CASES={'current':('現行（稼働中の値）','current',False,False),'candidate':('採用候補＋妨害杖の式','mid',True,True),'candidate_nostaff':('採用候補だけ（妨害杖の式なし）','mid',True,False)}
def model(case='candidate',g=1.0,**k):
    _,v,cap,st=CASES[case]; D=R4(variant=v,cap=cap,g=g,**k)
    if v!='current' and not st:   # 式を入れない時は、妨害杖の命中も稼働中の値に戻す
        D.cand[v]['staff_formula']=False; W=loadj(os.path.join(R03,'weapons_items_master.json'))['weapons']
        for i,x in W.items():
            if x['category']=='staff_status': D.W[i]=dict(D.W[i],hit=x['hit'])
    return D
def t25(a): case,g,seed,N,core=a; o=judge25(model(case,g),N,seed,core); return dict(kind='25',case=case,g=g,seed=seed,judge=[dict(id=j['id'],name=j['name'],ok=bool(j['ok']),values={k:(None if v is None else float(v)) for k,v in j['values'].items()}) for j in o['judge']])
def tH(a): g,seed,N,ch=a; D=model(g=g); return [dict(r,g=g,seed=seed) for r in generic(D,[D.chapter(c) for c in ch],N,seed)]
def tI(a): t,c,g,N,seed=a; return dict(boss_eval(model(g=g),t,c,N,seed),g=g,seed=seed)
def tJ(a): c,g,N,seed=a; return dict(squads(model(g=g),c,N,seed),g=g,seed=seed)
def integrity():
    """参照切れ・範囲・欠けの検査。見つかった問題の一覧を返す"""
    D=R4(); e,b,f=D.enemyj,D.bossj,D.facj; bad=[]; ok=lambda c,m:bad.append(m) if not c else None; C,W,K=D.C,D.W,D.K; raw=loadj(os.path.join(R03,'classes_master.json'))['classes']
    ok([r['chapter'] for r in e['chapters']]==list(range(1,26)),'章が1〜25で並んでいない')
    for r in e['chapters']:
        ok(sum(r['rank_mix'].values())==r['enemy_count'],f"第{r['chapter']}章: 階級の合計≠敵の数"); ok(sum(r['role_mix_percent'].values())==100,f"第{r['chapter']}章: 役割の割合≠100"); ok(all(1<=r[k]<=40 for k in r if k.endswith('_level')),f"第{r['chapter']}章: レベルが範囲外")
    for a,z in zip(e['chapters'],e['chapters'][1:]): ok(all(z[k]>=a[k] for k in('player_level','generic_level','elite_level','mini_boss_level','chapter_boss_level')),f"第{z['chapter']}章: レベルが下がる")
    for i,t in e['templates'].items():
        ok(sorted(map(int,t['stats_by_level']))==list(range(1,41)),f'{i}: Lv1〜40がそろっていない'); p=None
        for l in range(1,41):
            s=t['stats_by_level'][str(l)]; c=curve(D.lvs,D.tpl[i]['rows'],l); ok(all(s[k]==max(r5(c[k]),0) for k in S),f'{i} Lv{l}: 曲線と表が違う'); ok(p is None or all(s[k]>=p[k] for k in S),f'{i} Lv{l}: 能力が下がる'); p=s
        for c in t['classes_by_tier'].values(): ok(c is None or c in raw,f'{i}: 兵種ID {c}')
        for k in t['skills_by_rank'].values(): ok(all(x in K for x in k),f'{i}: スキルID {k}')
        ok(t['default_ai'] in f['ai_types'],f'{i}: AI')
    for c,t in e['class_to_template'].items(): ok(c in raw,f'兵種ID {c}'); ok(t in e['templates'],f'型 {t}')
    ok(set(raw)-set(e['class_to_template'])==set(),f"型の決まっていない兵種 {sorted(set(raw)-set(e['class_to_template']))}")
    for r,q in e['equipment_bands'].items():
        for fa,w in q['standard'].items(): ok(w in W and W[w]['family']==fa and (W[w]['rank']==r or fa=='dark' and r=='B'),f'装備帯 {r}: {fa}={w}')
    for i,t in b['templates'].items():
        p=None
        for l in range(2,41):
            s=t['stats_by_level'].get(str(l)); ok(s is not None,f'{i} Lv{l} がない')
            if s: ok(p is None or s['hp']>=p['hp'],f'{i} Lv{l}: HPが下がる'); ok(all(0<=v<=(400 if k=='hp' else 80) for k,v in s.items()),f'{i} Lv{l}: 範囲外 {s}'); p=s
        ok(3<=t['shields']<=5,f'{i}: 盾の枚数'); ok(all(w in('art',*[x['family'] for x in W.values()]) for w in t['weaknesses']),f'{i}: 弱点'); ok(t['ai'] in f['ai_types'],f'{i}: AI')
        for c in t.get('class_by_tier',{}).values(): ok(c in raw,f'{i}: 兵種ID {c}')
        for w in t.get('weapon_by_tier',{}).values(): ok(w in W,f'{i}: 武器ID {w}')
        ok(all(x in K for x in t['skills']),f"{i}: スキルID {t['skills']}")
        for x in t['escorts']: ok(x.get('template') in e['templates'] or x.get('monster') in f['monsters'],f'{i}: 護衛 {x}')
    for i,q in f['factions'].items():
        for t,m in q['classes_by_tier'].items(): ok(sum(m.values())==100,f'{i} 段階{t}: 割合≠100'); ok(all(c in raw and raw[c]['tier']==int(t) for c in m),f'{i} 段階{t}: 兵種ID {[c for c in m if c not in raw or raw[c]["tier"]!=int(t)]}')
        ok(sum(q['ai_mix'].values())==100 and all(a in f['ai_types'] for a in q['ai_mix']),f'{i}: AIの割合')
        for sq in q['sample_squads'].values():
            for u in sq: ok(u['cls'] in raw and u['weapon'] in W and W[u['weapon']]['family'] in raw[u['cls']]['families'],f'{i}: {u}')
        for k in q['skills_by_rank'].values(): ok(all(x in K for x in k),f'{i}: スキルID {k}')
        for k in q['counters']: ok(not k.get('weapon') or k['weapon'] in W,f'{i}: 対策の武器'); ok(not k.get('acc') or k['acc'] in D.A,f'{i}: 対策の装飾品'); ok(not k.get('item') or k['item'] in D.I,f'{i}: 対策の道具')
    for i,m in f['monsters'].items():
        ok(m['class_skill'] in K,f"{i}: スキルID {m['class_skill']}"); ok('monster' in m['traits'],f'{i}: 魔物の属性がない'); p=None
        for l in range(1,41): s=m['stats_by_level'][str(l)]; ok(p is None or all(s[k]>=p[k] for k in S),f'{i} Lv{l}: 能力が下がる'); p=s
    for j in(e,b,f): ok('未承認' in j['_meta']['approval'] and all(j['_meta'].get('approval_status',{}).get(k) for k in('approved','adoption_candidate','unapproved_proposal')),'承認の状態が書かれていない')
    return bad
def pct(x,j): return f'{x:.2f}倍' if j['id'] in('J2b',) else f'{x*100:.1f}%'
def table(name,rows,gs,seeds,fn):
    out={}; print(f'\n■ {name}')
    J={(g,s):fn([r for r in rows if r['g']==g and r['seed']==s]) for g in gs for s in seeds}; ids=[j['id'] for j in J[gs[0],seeds[0]]]
    for n,i in enumerate(ids):
        js={k:v[n] for k,v in J.items()}; j0=js[gs[0],seeds[0]]; lim=' '.join(f'{pct(j0[k],j0)}{t}' for k,t in(('low','以上'),('high','以下')) if j0[k] is not None); cell=[]
        for g in gs:
            a=[js[g,s] for s in seeds]; good=all(x['ok'] for x in a); cell.append(('○' if good else '×')+f" {pct(min(x['min'] for x in a),j0)}〜{pct(max(x['max'] for x in a),j0)}"); out[i,g]=dict(ok=good,agree=len({x['ok'] for x in a})==1,min=min(x['min'] for x in a),max=max(x['max'] for x in a),bad=sorted({str(b) for x in a for b in x['bad']}),name=j0['name'],low=j0['low'],high=j0['high'])
        print(f"  {i:5s}{j0['name']}（{lim}）: "+' ｜ '.join(cell)); 
        for g in gs:
            if out[i,g]['bad']: print(f"        ×の場所（{(g-1)*100:+.1f}%）: {', '.join(out[i,g]['bad'][:14])}{' ほか' if len(out[i,g]['bad'])>14 else ''}")
    return out
def main():
    p=argparse.ArgumentParser(description=__doc__,formatter_class=argparse.RawDescriptionHelpFormatter); p.add_argument('--full',action='store_true'); p.add_argument('--check',action='store_true'); p.add_argument('--only',default='25,enemy,boss,faction'); p.add_argument('--drift'); p.add_argument('--seeds'); p.add_argument('--trials',type=int); p.add_argument('--chapters'); p.add_argument('--jobs',type=int,default=os.cpu_count()); p.add_argument('--out'); a=p.parse_args(); t=time.time()
    bad=integrity(); print('JSONの整合:','問題なし' if not bad else f'{len(bad)}件の問題'); [print('  -',b) for b in bad[:40]]
    if a.check: sys.exit(bool(bad))
    gs=[float(x) for x in a.drift.split(',')] if a.drift else ([.85,.9,.925,.95,1.,1.05,1.075,1.1,1.15] if a.full else [.95,1.,1.05]); seeds=[int(x) for x in a.seeds.split(',')] if a.seeds else ([1,2,3] if a.full else [1]); on=a.only.split(','); N=a.trials or (2000 if a.full else 1000); core3=[g for g in gs if .949<g<1.051]; res=dict(drift=gs,seeds=seeds,trials=N); K={}
    ch=[int(x) for x in a.chapters.split(',')] if a.chapters else None; ec=ch or list(range(1,26)); bc=ch or (list(range(2,26)) if a.full else [6,14,22]); jc=ch or (list(range(2,26)) if a.full else [7,14,23]); gc=ch or (bc if a.full else [16]); ty=R4().bossj['templates']
    with Pool(a.jobs) as P:
        q25=P.map_async(t25,[(c,g,s,N,True) for g in gs for s in seeds for c in CASES if c=='candidate' or g in core3],chunksize=1) if '25' in on else None
        qH=P.map_async(tH,[(g,s,N,ec[i::5]) for g in gs for s in seeds for i in range(5) if ec[i::5]],chunksize=1) if 'enemy' in on else None
        qJ=P.map_async(tJ,[(c,g,N,s) for g in gs for s in seeds for c in jc],chunksize=1) if 'faction' in on else None
        qI=P.map_async(tI,[(i,c,g,min(N,1000),s) for s in (seeds if a.full else seeds[:1]) for g in core3 for i,x in ty.items() for c in (gc if x['kind']=='grand' else bc) if (x['kind']!='grand' or c>=6) and (s==seeds[0] or c in(6,14,22))],chunksize=1) if 'boss' in on else None
        if q25:
            R=q25.get(); res['25']=R; print('\n■ 25項目の最終判定（○×は使った種すべてで判定。値は1つ目の種。並びは Lv1/10/20/35 など）')
            for c,(nm,*_) in CASES.items():
                g_=[g for g in gs if any(r['case']==c and r['g']==g for r in R)]; print(f'  [{nm}]')
                for i in range(len(R[0]['judge'])):
                    js={g:[r['judge'][i] for r in R if r['case']==c and r['g']==g] for g in g_}; j0=js[g_[0]][0]; K[c,i]={g:all(x['ok'] for x in v) for g,v in js.items()}
                    print(f"    {j0['id']:4s}{j0['name']}: "+' ｜ '.join(f"{(g-1)*100:+.1f}% {'○' if K[c,i][g] else '×'} "+'/'.join('-' if v is None else f'{v:.0f}' if j0['id'] in('C7','D4') else f'{v*100:.0f}%' for v in js[g][0]['values'].values()) for g in core3))
                for g in g_: print(f"    → 成長{(g-1)*100:+.1f}%: {sum(K[c,i][g] for i in range(len(R[0]['judge'])))}/{len(R[0]['judge'])} 合格"+(f"（不合格 {', '.join(R[0]['judge'][i]['id'] for i in range(len(R[0]['judge'])) if not K[c,i][g])}）" if not all(K[c,i][g] for i in range(len(R[0]['judge']))) else ''))
        if qH: res['H']=[r for x in qH.get() for r in x]; res['H_judge']=table('H 汎用敵',res['H'],gs,seeds,judge_h)
        if qJ: res['J']=qJ.get(); res['J_judge']=table('J 勢力と魔物',res['J'],gs,seeds,judge_j)
        if qI: res['I']=qI.get(); res['I_judge']=table('I ボス（味方に一番有利な編成と順番の上限）',[r for r in res['I'] if r['seed']==seeds[0]],core3,seeds[:1],judge_i)
    if {'25','enemy','boss','faction'}<=set(on) and len(core3)==3:
        n=len(res['25'][0]['judge']); k1=all(K['candidate',i][g] for i in range(n) for g in core3); k0=all(K['candidate',i][1.] for i in range(n)); k2=all(v['ok'] for q in('H_judge','I_judge','J_judge') for (i,g),v in res[q].items() if g in core3 and i!='J1x'); nost=all(K['candidate_nostaff',i][g] for i in range(n) for g in core3); K1=dict(k1=k1,zero=k0,k2=k2,without_staff=nost); res['K']=K1
        print(f"\n■ 判定\n  K1（25項目が±5%で全部合格）: {'○' if k1 else '×'}\n  K2（敵・ボス・勢力が±5%で全部合格）: {'○' if k2 else '×'}\n  妨害杖の式がない場合: {'○' if nost else '×（C5a・C5bは敵の能力では直せない）'}"); print('  結論:','条件つき（妨害杖の命中の式と一緒なら合格）' if k1 and not nost else '正式承認を勧める' if k1 else '条件つき' if k0 else 'まだ')
    print(f'\n{time.time()-t:.0f}秒')
    if a.out: json.dump({k:({f'{i}|{g}':x for (i,g),x in v.items()} if k.endswith('_judge') else v) for k,v in res.items()},open(a.out,'w',encoding='utf-8'),ensure_ascii=False,default=lambda x:float(x))
if __name__=='__main__': main()
