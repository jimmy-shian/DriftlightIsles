from audit import *
def surface(tris,x,z):
    t=tris
    a,b,c=t[:,0],t[:,1]-t[:,0],t[:,2]-t[:,0]
    x,z=x-a[:,0],z-a[:,2]
    det=b[:,0]*c[:,2]-c[:,0]*b[:,2]
    with np.errstate(divide='ignore',invalid='ignore'):
        u=(x*c[:,2]-z*c[:,0])/det
        v=(z*b[:,0]-x*b[:,2])/det
        ok=(u>=-1e-5)&(v>=-1e-5)&(u+v<=1.00001)
    return np.max(a[ok,1]+b[ok,1]*u[ok]+c[ok,1]*v[ok],initial=-1000)
def region(t,x,z,r):
    return t[(t[:,:,0].max(1)>x-r)&(t[:,:,0].min(1)<x+r)&(t[:,:,2].max(1)>z-r)&(t[:,:,2].min(1)<z+r)]
world=models/'world_m1'
water=dict(faces(world/'water.glb'))
layout=json.loads((world/'layout.json').read_text())
for key in ('spawn','isle_landing'):
    x,y,z=layout[key]
    t=next(faces(world/('solid_home.glb' if key=='spawn' else 'solid_isle.glb')))[1]
    print(key,y,surface(t,x,z))
for name,center,direction in [('pond_w',(2,-22),(0,1)),('stream_w',(-13,21),(1,0)),('isle_spring',(-385.294,-91.022),(.557, .831))]:
    isle=name=='isle_spring'
    ground=np.concatenate([t for _,t in faces(world/('isle_ground.glb' if isle else 'home_ground.glb'))])
    solid=next(faces(world/('solid_isle.glb' if isle else 'solid_home.glb')))[1]
    t=water[name]
    if isle:
        center=t.mean(axis=(0,1))[[0,2]]
        direction=np.array([.68,.733])
    if 'fishing_spots' not in layout:
        print(name,center)
        for i in np.arange(16 if name=='pond_w' else 0,23 if name=='pond_w' else 6,.5):
            x,z=np.array(center)+np.array(direction)*i
            print(i,round(x,3),round(z,3),*(round(float(surface(a,x,z)),3) for a in (t,ground,solid)))
    else:
        spot=next(s for s in layout['fishing_spots'] if s['habitat']==('spring' if isle else name[:-2]))
        x,y,z=spot['center']
        w,g,s=[region(a,x,z,4) for a in (t,ground,solid)]
        wet=[]
        for angle in np.arange(64)*np.pi/32:
            for r in np.linspace(0,spot['radius'],6):
                p=x+r*np.cos(angle),z+r*np.sin(angle)
                wet.append(abs(surface(w,*p)-y)<.001 and surface(g,*p)<y)
        banks=[]
        for angle in np.arange(32)*np.pi/16:
            dx,dz=2.45*np.cos(angle),2.45*np.sin(angle)
            vals=[surface(s,x+dx+u,z+dz+v) for u,v in ((0,0),(.28,0),(-.28,0),(0,.28),(0,-.28))]
            if min(vals)>y-(.5 if isle else 0) and max(vals)-min(vals)<.42 and max(vals)<y+1.4 and (surface(g,x+dx,z+dz)>y or surface(w,x+dx,z+dz)<-999):
                banks.append((round(x+dx,3),round(z+dz,3)))
        print(name,sum(wet),len(wet),banks[:2])
        assert all(wet) and banks
