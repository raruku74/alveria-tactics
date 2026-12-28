#!/usr/bin/env python3
"""results/ と3つのJSONから比較グラフを描く。必要: matplotlib と日本語フォント（IPAゴシックなど）"""
import json,os,sys,re
import matplotlib; matplotlib.use('Agg'); import matplotlib.pyplot as plt, matplotlib.font_manager as fm, numpy as np
from matplotlib.lines import Line2D
from matplotlib.patches import Patch
H=os.path.dirname(os.path.abspath(__file__)); R=lambda n:json.load(open(f'{H}/results/{n}.json',encoding='utf-8')); J=lambda n:json.load(open(f'{H}/{n}_master.json',encoding='utf-8')); OUT=H+'/charts'; os.makedirs(OUT,exist_ok=True)
names={f.name for f in fm.fontManager.ttflist}; FONT=next((n for n in('Noto Sans CJK JP','Noto Sans JP','IPAPGothic','IPAexGothic','Yu Gothic','Hiragino Sans','Meiryo') if n in names),None)
if FONT is None: sys.exit('日本語フォントが見つからない')
C=['#257de0','#f47230','#00b894','#f2a600']; INK='#191919'; SUB='#666666'; GRID='#e6e6e6'; MUTE='#b9b9b9'; GOOD='#0a7d33'; BAD='#c62f30'
plt.rcParams.update({'font.family':FONT,'font.size':11,'text.color':INK,'axes.edgecolor':GRID,'axes.labelcolor':SUB,'xtick.color':SUB,'ytick.color':SUB,'axes.spines.top':False,'axes.spines.right':False,'axes.spines.left':False,'axes.grid':True,'grid.color':GRID,'grid.linewidth':.8,'axes.axisbelow':True,'xtick.major.size':0,'ytick.major.size':0,'figure.facecolor':'white','savefig.dpi':150,'axes.unicode_minus':False,'lines.solid_capstyle':'round'})
def head(f,t,s,y=.985): f.text(.012,y,t,fontsize=15,va='top'); f.text(.012,y-.42/f.get_figheight(),s,fontsize=10.5,color=SUB,va='top')
def save(f,n): f.savefig(f'{OUT}/{n}.png'); plt.close(f); print(n)
def ref(ax,y,t,x=1,va='bottom'): ax.axhline(y,color=SUB,lw=1.5,ls=(0,(4,3)),zorder=1.5); ax.annotate(t,(x,y),xycoords=('axes fraction','data'),ha='right',va=va,fontsize=9,color=SUB,xytext=(0,2 if va=='bottom' else -2),textcoords='offset points')
pc=matplotlib.ticker.FuncFormatter(lambda v,_:f'{v*100:.0f}%')
def growth():
    e=J('enemy_scaling')['templates']; pick=[('sword','前衛（剣兵）'),('armor','重装'),('cavalry','騎馬（騎兵）'),('dragon','飛行（竜騎兵）'),('bow','弓弩（弓兵）'),('mage','魔道士（一般）'),('thief','盗賊'),('staff','杖使い')]; f,ax=plt.subplots(2,4,figsize=(13,7),sharex=True,sharey=True); f.subplots_adjust(.05,.08,.985,.82,.12,.24); head(f,'汎用敵の能力は、味方が昇格するLv15とLv30で一段上がり、ほかはなだらかに伸びる','レベルごとの能力（enemy_scaling_master.json の代表8型）。攻撃は力と魔力の高いほう')
    x=range(1,41)
    for a,(i,n) in zip(ax.flat,pick):
        s=e[i]['stats_by_level']; L=[[s[str(l)]['hp'] for l in x],[max(s[str(l)]['str'],s[str(l)]['mag']) for l in x],[s[str(l)]['def'] for l in x],[s[str(l)]['spd'] for l in x]]
        for y,c in zip(L,C): a.plot(x,y,color=c,lw=2)
        a.set_title(n,loc='left',fontsize=11.5); a.set_xlim(1,40); a.set_ylim(0,75); a.set_xticks([1,10,20,30,40]); a.annotate(f'HP {L[0][-1]}',(40,L[0][-1]),ha='right',va='bottom',fontsize=9,color=SUB,xytext=(0,3),textcoords='offset points')
    for a in ax[1]: a.set_xlabel('敵のレベル')
    f.legend(handles=[Line2D([],[],color=c,lw=2,label=l) for c,l in zip(C,('HP','攻撃','守備','速さ'))],loc='upper right',ncol=4,frameon=False,bbox_to_anchor=(.99,.9)); save(f,'01_enemy_growth')
def flow(h):
    f,ax=plt.subplots(1,2,figsize=(13,5.6)); f.subplots_adjust(.055,.12,.985,.77,.13); head(f,'倒しやすさも危なさも、25章を通して決めた幅の中に収まる','薄い帯は敵の成長を±5%ずらした時の動き。右の図の「倒れる確率」は、満タンの味方が平地で続けて攻撃された時')
    def g(a,ks,yl):
        for (k,n),c in zip(ks,C):
            m={q:[np.mean([r[k] for r in h if r['chapter']==ch and abs(r['g']-q)<1e-6]) for ch in range(1,26)] for q in(.95,1.,1.05)}; x=range(1,26); a.fill_between(x,np.min(list(m.values()),0),np.max(list(m.values()),0),color=c,alpha=.15,lw=0); a.plot(x,m[1.],color=c,lw=2)
        a.set_xlim(1,25); a.set_ylim(0,1); a.yaxis.set_major_formatter(pc); a.set_xticks([1,5,10,15,20,25]); a.set_xlabel('章'); a.set_title(yl,loc='left',fontsize=11.5); a.legend(handles=[Line2D([],[],color=c,lw=2,label=n) for (k,n),c in zip(ks,C)],loc='lower left',bbox_to_anchor=(0,1.06),ncol=3,frameon=False,borderaxespad=0,handlelength=1.4)
    g(ax[0],[('k1','1人'),('k2','2人'),('k3','3人')],'標準武器で汎用敵（重装以外）を倒す確率'); g(ax[1],[('front3','前衛に小隊3体'),('back2','後衛に2体'),('armor3','重装に小隊3体')],'敵に続けて攻撃されて倒れる確率'); ax[1].annotate('重装は全章でほぼ0%',(25,0),ha='right',va='bottom',fontsize=9.5,color=SUB,xytext=(-2,5),textcoords='offset points'); ax[1].set_ylim(-.008,1); save(f,'02_chapters')
TYPE=[('chapter_armor','重装'),('chapter_sword','剣'),('chapter_cavalry','騎馬'),('chapter_mage','魔道士'),('chapter_flier','飛行')]
def before(I,M):
    f,ax=plt.subplots(1,4,figsize=(13,5.2),sharey=True); f.subplots_adjust(.065,.09,.985,.76,.1); head(f,'3人の速攻はほぼ止まり、5〜6人なら同じターンに倒せる','章ボス5型を1ターンで倒せる確率（第6・14・22章のうち一番高い値、5・6人は一番低い値）。味方に一番有利な編成と順番の上限')
    for a,(t,k,low,ag) in zip(ax,(('標準武器の3人',2,0,max),('特効・勇者も使う3人',None,1,max),('標準武器の5人',4,2,min),('標準武器の6人',5,3,min))):
        old=[ag(m['at']['1'][low] for m in M if m['mech']=='none' and m['template']==i and m['g']==1.) for i,_ in TYPE]; new=[ag((r['full'][2] if k is None else r['std'][k]) for r in I if r['template']==i and abs(r['g']-1)<1e-6 and r['chapter'] in(6,14,22)) for i,_ in TYPE]; y=np.arange(5)[::-1]
        a.barh(y+.19,old,.33,color=MUTE); a.barh(y-.19,new,.33,color=C[0]); a.set_yticks(y,[n for _,n in TYPE]); a.tick_params(axis='y',labelcolor=INK); a.set_xlim(0,1.17); a.set_xticks([0,.5,1]); a.xaxis.set_major_formatter(pc); a.grid(axis='y',visible=False); a.set_title(t,loc='left',fontsize=11.5)
        for q,v in zip(y-.19,new): a.annotate(f'{v*100:.0f}%',(v,q),xytext=(4,0),textcoords='offset points',va='center',fontsize=9.5,color=INK)
    f.legend(handles=[Patch(color=MUTE,label='対策なし（同じレベルの敵のHPのまま、盾4枚）'),Patch(color=C[0],label='今回の案')],loc='upper right',ncol=2,frameon=False,bbox_to_anchor=(.99,.88)); save(f,'03_boss_before_after')
def mechs(M):
    ms=[('none','HPだけを増やす'),('sh5','盾を5枚にする'),('guard','特効を防ぐ守り'),('escort','護衛の隣接スキル'),('half','盾が残る間は被ダメ半分'),('cap','盾は1人1枚'),('caphalf','1人1枚＋半分'),('all','1人1枚＋半分＋特効×3なし')]; f,ax=plt.subplots(1,5,figsize=(13.4,6),sharey=True); f.subplots_adjust(.185,.11,.99,.79,.09); head(f,'5つの型すべてで基準を満たせるのは、一番下の組み合わせだけ','横棒は「3人では倒せず、5〜6人なら倒せる」HPの幅（汎用敵の同じレベルのHPを1とした倍率）。3つの章と成長±5%の全部で成り立つ幅。×は成り立つHPがない')
    for a,(i,n) in zip(ax,TYPE):
        for y,(m,_) in zip(range(len(ms))[::-1],ms):
            cs=[]
            for c in(6,14,22):
                q=[r for r in M if r['mech']==m and r['template']==i and r['chapter']==c]; cs.append((max(max(r['lo'].values()) for r in q),min(min(r['hi'].values()) for r in q)))
            for d,(lo,hi),lb in zip((.24,0,-.24),cs,(6,14,22)):
                if hi>lo: a.plot([lo,hi],[y+d]*2,color=C[0] if m=='all' else '#8f8f8f',lw=4,solid_capstyle='butt')
                else: a.plot([min(hi,6.3)],[y+d],marker='x',color=BAD,ms=5,mew=1.4)
        a.set_xlim(0,6.6); a.set_xticks([0,2,4,6],['0','2倍','4倍','6倍']); a.set_title(n,loc='left',fontsize=11.5); a.grid(axis='y',visible=False)
    ax[0].set_yticks(range(len(ms))[::-1],[n for _,n in ms]); ax[0].tick_params(axis='y',labelcolor=INK); f.text(.99,.02,'各行の3本は上から第6・14・22章',ha='right',fontsize=9.5,color=SUB); f.legend(handles=[Line2D([],[],color=C[0],lw=4,label='今回の案'),Line2D([],[],color='#8f8f8f',lw=4,label='ほかの方法'),Line2D([],[],color=BAD,marker='x',ls='',label='成り立たない')],loc='upper right',ncol=3,frameon=False,bbox_to_anchor=(.995,.895)); save(f,'04_boss_options')
def margin(D):
    it=D['items']; gs=sorted({r['g'] for r in it}); ids=[(j['id'],j['name']) for j in it[0]['judge']]; f,a=plt.subplots(figsize=(11.5,10.4)); f.subplots_adjust(.42,.05,.985,.87); head(f,'採用候補は、敵の成長が±5%ずれても25項目すべて合格','○は種2つとも合格、×は1つでも不合格。採用候補の3武器＋回避の合計+15上限＋妨害杖の命中の式'); a.grid(False)
    for x,g in enumerate(gs):
        if .949<g<1.051: a.axvspan(x-.5,x+.5,color='#eef4fc',zorder=0,lw=0)
        for y,(i,_) in enumerate(ids):
            k=all(j['ok'] for r in it if r['g']==g for j in r['judge'] if j['id']==i); a.text(x,y,'○' if k else '×',ha='center',va='center',fontsize=12 if k else 14,color=GOOD if k else BAD)
    a.set_xlim(-.5,len(gs)-.5); a.set_ylim(len(ids)-.5,-.5); a.set_xticks(range(len(gs)),[f'{(g-1)*100:+.1f}%'.replace('.0','').replace('+0%','0%') for g in gs]); a.xaxis.tick_top(); a.set_yticks(range(len(ids)),[f'{i}  '+re.sub(r'\s*≥\s*([^（・]+)',r' \1以上',re.sub(r'\s*≤\s*([^（・]+)',r' \1以下',n)) for i,n in ids]); a.tick_params(axis='y',labelcolor=INK,labelsize=10); a.spines['bottom'].set_visible(False)
    for y in range(1,len(ids)): a.axhline(y-.5,color=GRID,lw=.7)
    f.text(.42,.022,'青い帯が±5%の範囲。帯の外は参考',fontsize=9.5,color=SUB); save(f,'05_25items_margin')
def monsters(Jr):
    m=J('factions_monsters')['monsters']; f,a=plt.subplots(figsize=(10.5,5)); f.subplots_adjust(.2,.13,.97,.76); head(f,'魔物には、光魔法が炎の魔道士の約1.7倍効く（ゴーレムだけは差が小さい）','1回の戦闘で魔物が失うHP（第2〜25章の平均、最大HPに対する割合）'); ids=list(m); y=np.arange(len(ids))[::-1]
    for q,i in zip(y,ids):
        v=[np.mean([r['monsters'][i][k] for r in Jr if abs(r['g']-1)<1e-6]) for k in('mage_fire','light')]; a.plot(v,[q,q],color=MUTE,lw=2,zorder=1); a.scatter(v,[q,q],s=95,color=[C[1],C[0]],edgecolor='white',linewidth=2,zorder=3); a.annotate(f'{v[1]*100:.0f}%',(v[1],q),xytext=(8,0),textcoords='offset points',va='center',fontsize=10); a.annotate(f'{v[0]*100:.0f}%',(v[0],q),xytext=(-8,0),textcoords='offset points',va='center',ha='right',fontsize=10)
    a.set_yticks(y,[m[i]['name'] for i in ids]); a.tick_params(axis='y',labelcolor=INK); a.set_xlim(0,1.05); a.set_ylim(-.6,len(ids)-.4); a.xaxis.set_major_formatter(pc); a.grid(axis='y',visible=False); f.legend(handles=[Line2D([],[],marker='o',ls='',ms=9,color=C[0],label='光魔法（僧侶系。第9章までは魔道士）'),Line2D([],[],marker='o',ls='',ms=9,color=C[1],label='炎魔法（魔道士）')],loc='upper left',ncol=2,frameon=False,bbox_to_anchor=(.19,.86)); save(f,'06_monsters_light')
def ai():
    F=J('factions_monsters'); fs=F['factions']; A=F['ai_types']; f,a=plt.subplots(figsize=(11,6.4)); f.subplots_adjust(.24,.04,.985,.8); head(f,'戦い方の違いは、能力ではなくAIと兵種の割合で出す','勢力ごとのAIの割合（%）。すべて提案。能力の表は全勢力で共通'); from matplotlib.colors import LinearSegmentedColormap; cm=LinearSegmentedColormap.from_list('b',['#f1f6fd','#257de0','#0f3f7d']); M=np.array([[q['ai_mix'].get(k,0) for k in A] for q in fs.values()]); a.grid(False); a.imshow(M,cmap=cm,vmin=0,vmax=70,aspect='auto')
    for (y,x),v in np.ndenumerate(M): a.text(x,y,str(v),ha='center',va='center',color='white' if v>=30 else INK,fontsize=11)
    a.set_xticks(range(len(A)),[q['name'] for q in A.values()]); a.xaxis.tick_top(); a.set_yticks(range(len(fs)),[q['name'] for q in fs.values()]); a.tick_params(labelcolor=INK); a.set_xticks(np.arange(.5,len(A)-1),minor=True); a.set_yticks(np.arange(.5,len(fs)-1),minor=True); a.grid(which='minor',color='white',lw=2); a.tick_params(which='minor',length=0)
    for s in a.spines.values(): s.set_visible(False)
    save(f,'07_faction_ai')
if __name__=='__main__':
    V=R('verify_full'); growth(); flow(V['H']); M=R('mechanism'); before(V['I'],M); mechs(M); margin(R('drift')); monsters(V['J']); ai()
