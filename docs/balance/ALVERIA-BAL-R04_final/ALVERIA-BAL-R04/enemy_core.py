"""BAL-R04 共通部品。r03/balance_sim.py の計算はそのまま使い、敵側の能力だけを enemy_scaling の表に差し替える。"""
import os,sys,json,math
sys.dont_write_bytecode=True
HERE=os.path.dirname(os.path.abspath(__file__)); R03=os.path.join(HERE,'r03'); sys.path.insert(0,R03)
import numpy as np, balance_sim as B
S=B.S
def r5(x): return int(math.floor(x+.5+1e-9))
def curve(lvs,rows,lv,g=1.0):
    """能力1つずつ直線補間。g は Lv1 からの伸び全部に掛かる倍率（±5%の試験）"""
    lv=max(lvs[0],min(lv,lvs[-1])); i=max(k for k in range(len(lvs)) if lvs[k]<=lv); i=min(i,len(lvs)-2); f=(lv-lvs[i])/(lvs[i+1]-lvs[i])
    return {s:rows[0][k]+(rows[i][k]+(rows[i+1][k]-rows[i][k])*f-rows[0][k])*g for k,s in enumerate(S)}
class Data(B.Data):
    """tpl: {型:{'rows':..}}, cmap: 兵種→型"""
    def setup(s,lvs,tpl,cmap): s.lvs=lvs; s.tpl=tpl; s.cmap=cmap; s.g=1.0; s.jitter=0; return s
    def enemy(s,tpl,lv,cls=None,g=None):
        c=curve(s.lvs,s.tpl[tpl]['rows'],lv,s.g if g is None else g); u={k:np.array([max(r5(v),0)],dtype=np.int64) for k,v in c.items()}; u['cls']=cls; u['maxhp']=u['hp']; return u
    def unit(s,cid,lv,side='player',N=None,rng=None):
        if side!='player' and cid in getattr(s,'cmap',{}):
            u=s.enemy(s.cmap[cid],lv,cid)
            if s.jitter and N: 
                for k in S: u[k]=np.maximum(u[k]+rng.integers(-s.jitter,s.jitter+1,N),0)
                u['maxhp']=u['hp']
            return u
        return super().unit(cid,lv,side,N,rng)
