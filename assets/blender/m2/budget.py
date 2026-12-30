from audit import *
def table(world,name):
    d=read(world/(name+'.glb'))[0]
    rows={}
    for node in d['nodes']:
        q=d['meshes'][node['mesh']]['primitives'][0]
        a=d['accessors'][q['attributes']['POSITION']]
        rows[node['name'].split('.')[0].split('_')[-1]]=(np.array(a['min']),np.array(a['max']),d['accessors'][q['indices']]['count']//3)
    return rows
def estimate(world,points):
    detail=('home_rocks','home_rocks_far','clutter_near','clutter_far','turf')
    fixed=sum(count(read(p)[0]) for p in world.glob('*.glb') if p.stem not in detail and not p.stem.startswith('solid'))
    result=np.full(len(points),fixed)
    for near,far,limit in [('home_rocks','home_rocks_far',72),('clutter_near','clutter_far',44),('turf',None,48)]:
        proxy=table(world,far) if far else {}
        for k,(lo,hi,num) in table(world,near).items():
            low,high,small=proxy[k] if far else (lo,hi,0)
            lo,hi=np.minimum(lo,low),np.maximum(hi,high)
            distance=np.linalg.norm(points-(lo+hi)/2,axis=1)
            swap=limit+(.5*np.linalg.norm(hi-lo)+3 if far else 0)
            result+=np.where(distance<=swap,num,small)
    return result
if __name__=='__main__':
    points=np.array([(x,y,z) for x in range(-460,151,10) for y in (-85,-40,4,12,30,70,140,300) for z in range(-200,151,10)])
    a,b=estimate(base,points),estimate(models/'world_m1',points)
    i=np.argmax(b/a)
    print(len(points),a.min(),a.max(),b.min(),b.max(),(b/a).min(),(b/a).max(),points[i],a[i],b[i],sum(b/a>1.4))
