"""納品用のZIPを作る。r03 の写しが元と同じかも確かめる（元がある場所でだけ）"""
import os,zipfile,hashlib
H=os.path.dirname(os.path.dirname(os.path.abspath(__file__))); Z=H+'/ALVERIA-BAL-R04_final.zip'; h=lambda p:hashlib.sha256(open(p,'rb').read()).hexdigest()
O=os.path.join(os.path.dirname(H),'ALVERIA-BAL-R03')
if os.path.isdir(O):
    for a,b in(('balance_sim.py',)*2,('classes_master.json',)*2,('weapons_items_master.json',)*2,('CRITERIA_R03.md','CRITERIA.md')): assert h(f'{H}/r03/{a}')==h(f'{O}/{b}'),a
with zipfile.ZipFile(Z,'w',zipfile.ZIP_DEFLATED) as z:
    for d,ds,fs in os.walk(H):
        ds[:]=sorted(x for x in ds if x!='__pycache__')
        for f in sorted(fs):
            p=os.path.join(d,f)
            if p!=Z and not f.endswith('.pyc'): z.write(p,'ALVERIA-BAL-R04/'+os.path.relpath(p,H))
print(Z,os.path.getsize(Z),len(zipfile.ZipFile(Z).namelist()))
