"""25章の想定表。章数が変わっても progress（0〜1）かレベルで引ける。すべて提案・仮定。"""
import math
def r5(x): return int(math.floor(x+.5+1e-9))
N=25
def rank_of(lv): return 'D' if lv<12 else 'C' if lv<28 else 'B'
def erank_of(lv): return 'D' if lv<15 else 'C' if lv<30 else 'B'   # 敵の一般兵。味方より少し遅れて次の武器になる
def tier_of(lv): return 1 if lv<15 else 2 if lv<30 else 3
def row(c,n=N):
    x=(c-1)/(n-1); lv=r5(1+36*x)
    top=14 if lv<15 else 40   # 味方が上級になる前の章では、敵も昇格後の能力（Lv15以上）にしない
    return dict(chapter=c,progress=round(x,4),player_level=lv,generic=lv,veteran=min(lv+1,top),elite=min(lv+2,top),mini_boss=min(lv+2,top),chapter_boss=min(lv+3,top),rank=rank_of(lv),enemy_rank=erank_of(lv),tier=tier_of(lv))
ROWS=[row(c) for c in range(1,N+1)]
