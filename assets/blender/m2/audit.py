import json,struct
from pathlib import Path
import numpy as np
root=Path(__file__).resolve().parents[3]
base=root/'build/backup_m1_final/assets/models/world_m1'
models=root/'game/assets/models'
def read(p):
    with p.open('rb') as f:
        f.seek(12)
        n=struct.unpack('<I',f.read(4))[0]
        f.seek(20)
        d=json.loads(f.read(n))
        f.seek(8,1)
        return d,f.read()
def array(d,b,i):
    a=d['accessors'][i]
    v=d['bufferViews'][a['bufferView']]
    return np.frombuffer(b,{5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']],count=a['count']*{'VEC3':3,'SCALAR':1,'VEC2':2,'VEC4':4}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def count(d):
    return sum(d['accessors'][p['indices']]['count']//3 for m in d['meshes'] for p in m['primitives'])
def names(d):
    return sorted(n['name'] for n in d['nodes'])
def faces(p):
    d,b=read(p)
    for node in d['nodes']:
        for q in d['meshes'][node['mesh']]['primitives']:
            v=array(d,b,q['attributes']['POSITION'])
            yield node['name'],v[array(d,b,q['indices']).reshape(-1,3)]
if __name__=='__main__':
    a=b=0
    for p in sorted(base.glob('*.glb')):
        q=models/'world_m1'/p.name
        x,y=read(p)[0],read(q)[0]
        assert names(x)==names(y),(p.name,set(names(x))^set(names(y)))
        if not p.name.startswith('solid'):
            a+=count(x)
            b+=count(y)
        else:assert p.read_bytes()==q.read_bytes()
        print(p.stem,count(x),count(y))
    original=json.loads((base/'layout.json').read_text())
    current=json.loads((models/'world_m1/layout.json').read_text())
    assert original.items()<=current.items()
    assert b<=a*1.4
    print(a,b,b/a)
    for group in ('build','fishing','traveler'):
        for p in (models/group).glob('*.glb'):
            d,data=read(p)
            assert all(not any(k in n for k in ('scale','rotation','translation','matrix')) for n in d['nodes'])
            assert len(d['nodes'])==(2 if p.stem=='wings' else 1)
            assert all('COLOR_0' in q['attributes'] for m in d['meshes'] for q in m['primitives'])
            pts=np.concatenate([v.reshape(-1,3) for _,v in faces(p)])
            assert count(d)<=(600 if group=='fishing' else 800)
            assert all(m['name'] in ('zone_plain','zone_glow','zone_foliage') for m in d['materials'])
            if group=='build':assert abs(pts[:,1].min())<1e-5
            if p.stem=='wings':assert names(d)==['wing_l','wing_r']
            if p.stem.startswith('fish_'):assert .3<=np.ptp(pts[:,2])<=.6
            if p.stem=='wall_door':
                t=next(faces(p))[1]
                r=np.roll(t,1,axis=1)
                for h in np.linspace(.0001,1.9,191):
                    mask=(t[:,:,1]>h)!=(r[:,:,1]>h)
                    u,v=t[mask],r[mask]
                    half=np.min(abs(u[:,0]+(v[:,0]-u[:,0])*(h-u[:,1])/(v[:,1]-u[:,1])))
                    assert half>=.55
            print(p.stem,count(d),names(d),np.ptp(pts,axis=0).round(4),pts.min(axis=0).round(4))
    for n,t in faces(base/'water.glb'):
        print(n,t.min(axis=(0,1)),t.max(axis=(0,1)))
