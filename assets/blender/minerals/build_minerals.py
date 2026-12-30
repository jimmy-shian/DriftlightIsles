import sys,random
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'m2'))
import studio
from studio import *
studio.screens=root/'docs/screens_dig'
studio.screens.mkdir(exist_ok=True,parents=True)
rock='8F8178/CDBFAC'
dim='7F736E/B7AA9B'
items=[]
def shard(p,lean,r,h,c,n=7):
    axis=V((lean[0],lean[1],1)).normalized()
    spin(p,[(r*.8,-h*.12),(r*.94,h*.1),(r,h*.4),(r*.97,h*.68),(r*.86,h*.74),(r*.16,h*.97),(0,h)],c,n,axis)
def lump(p,size,c,seed,n=11,k=7):
    random.seed(seed)
    a=len(studio.vs)
    oval(p,size,c,n,k)
    for i in range(a,len(studio.vs)):
        q=V(studio.vs[i])-V(p)
        w=1+.10*sin(q.x*9+seed)+.08*sin(q.y*11+seed*2)+.06*cos(q.z*13+seed)
        studio.vs[i]=tuple(V(p)+q*w)
def bed(seed,w=.34):
    lump((0,0,.02),(w,w*.86,.17),rock,seed)
    lump((w*.62,-w*.34,.0),(w*.42,w*.36,.12),dim,seed+3,9,5)
    lump((-w*.6,w*.42,.0),(w*.36,w*.4,.1),dim,seed+5,9,5)
def done(name,limit=900):
    o=finish(name)
    items.append([o])
    export('minerals',name,[o],limit)
def cluster(name,c,d,seed):
    bed(seed)
    random.seed(seed)
    shard((0,.02,.08),(.06,-.05),.105,.52,c)
    shard((.13,-.05,.08),(.42,-.16),.082,.38,d)
    shard((-.13,-.03,.08),(-.44,-.1),.086,.36,c)
    shard((.02,.15,.07),(.08,.5),.07,.31,d)
    shard((-.04,-.15,.07),(-.12,-.55),.066,.27,c)
    shard((.2,.1,.05),(.7,.42),.05,.21,c)
    done(name)
def vein(name,c,d,seed):
    lump((0,0,.06),(.36,.31,.24),rock,seed,13,8)
    lump((.26,-.13,.0),(.16,.14,.13),dim,seed+3,9,5)
    for x,y,z,s in ((.02,-.02,.27,.115),(.17,.09,.2,.095),(-.17,.05,.21,.1),(.09,-.2,.17,.09),(-.12,-.17,.17,.078),(-.05,.2,.18,.074),(.29,-.06,.1,.056)):
        lump((x,y,z),(s,s*.92,s*.74),c if (x+y)<.05 else d,seed+int(s*1000),9,6)
    done(name)
cluster('quartz','CFC9C6/FBF3E4','C6CCD2/F3F6F2',3)
cluster('amethyst','8E7CA8/D9C4E6','9A86B4/E6D3EC',8)
vein('copper_ore','B2694A/EDB083','6FA596/B4D8C0',12)
vein('iron_ore','7A5A55/C08C78','8E5F4E/D59C78',17)
bed(21,.33)
for x,y,z,s in ((0,.02,.16,.2),(.17,-.07,.12,.13),(-.17,-.05,.12,.14),(.03,-.19,.1,.1)):
    lump((x,y,z),(s,s*.9,s*.82),'6E9C86/C9E2C4' if x>=0 else '7DAA90/D8EBCF',int(s*100),11,7)
done('jade')
lump((0,0,.08),(.12,.1,.09),rock,31,9,6)
for x,y,z,s in ((.04,-.03,.14,.045),(-.05,.02,.13,.04),(.0,.05,.14,.035)):
    lump((x,y,z),(s,s,s*.8),'C39A62/F7DDA0',int(s*1000),8,5)
done('ore_chip',500)
rod((0,0,0),(0,0,.34),.042,'9C4A3C/D07A5E',10)
rod((0,0,.33),(0,0,.385),.047,'C38C49/F9D788',10)
rod((0,0,-.02),(0,0,.03),.047,'C38C49/F9D788',10)
rod((0,0,.38),(0,0,.5),.02,'8D949A/D5DADA',8)
rows=[]
for i in range(9):
    t=i/8
    w=.085*(1-.92*max(0,(t-.55)/.45)**2.2)*(0.55+.45*min(1,t/.12))
    rows.append((w,.49+.27*t,.028*(4*t*(1-t))))
v=[];f=[]
for s in (-1,1):
    for w,z,b in rows:
        for x in (-1,-.4,.4,1):
            v.append((x*w,b*(1-.6*x*x)+s*.007,z))
for s in range(2):
    for i in range(8):
        for j in range(3):
            a=s*36+i*4+j
            q=(a,a+1,a+5,a+4)
            f.append(q if s==0 else tuple(reversed(q)))
edge=[i*4 for i in range(9)]+[33,34]+[i*4+3 for i in range(8,-1,-1)]+[2,1]
for i in range(len(edge)):
    a,b=edge[i],edge[(i+1)%len(edge)]
    f.append((a,a+36,b+36,b))
part(v,f,'99A1A6/E3E6E1')
box(.05,0,.1,.02,.03,.17,'8D949A/D5DADA',.006,1)
done('knife',600)
board('minerals',items,4,view=(.4,1,.62))
