import bpy,bmesh,sys,math
from math import sin,cos,pi,tau
from pathlib import Path
from mathutils import Vector,Matrix
root=Path(__file__).resolve().parents[3]
out=root/'game/assets/models'
screens=root/'docs/screens_m2'
screens.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
V=Vector
def rgb(h):
    return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))
def mat(n):
    if n in bpy.data.materials:return bpy.data.materials[n]
    m=bpy.data.materials.new(n)
    m.use_nodes=True
    t=m.node_tree
    c=t.nodes.new('ShaderNodeVertexColor')
    c.layer_name='Col'
    bs=t.nodes.get('Principled BSDF')
    bs.inputs['Roughness'].default_value=.82
    t.links.new(c.outputs[0],bs.inputs[0])
    return m
def begin():
    global vs,fs,cs,ms
    vs,fs,cs,ms=[],[],[],[]
def part(v,f,c,b=0,seg=2,kind='plain'):
    if b:
        bm=bmesh.new()
        pts=[bm.verts.new(q) for q in v]
        for face in f:bm.faces.new([pts[i] for i in face])
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        edges=[e for e in bm.edges if e.calc_face_angle(0)>.58]
        bmesh.ops.bevel(bm,geom=edges,offset=b,segments=seg,affect='EDGES',profile=.5,clamp_overlap=True)
        bm.verts.index_update()
        v=[tuple(p.co) for p in bm.verts]
        f=[[p.index for p in face.verts] for face in bm.faces]
        bm.free()
    a=len(vs)
    vs.extend(v)
    fs.extend([tuple(i+a for i in face) for face in f])
    ms.extend([kind]*len(f))
    lo=min(q[2] for q in v)
    dz=max(q[2] for q in v)-lo
    x,y=map(rgb,c.split('/') if '/' in c else [c,c])
    for p in v:
        t=(p[2]-lo)/max(.00001,dz)
        cs.append((*[(u*(1-t)+w*t)*(.83+.17*t) for u,w in zip(x,y)],1))
def box(x,y,z,w,d,h,c,b=.035,s=2):
    part([(x+i*w/2,y+j*d/2,z+k*h) for k in (0,1) for i,j in ((1,1),(-1,1),(-1,-1),(1,-1))],[(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)],c,b,s)
def spin(p,rows,c,n=12,axis=(0,0,1),scale=(1,1,1),kind='plain'):
    rot=V(axis).to_track_quat('Z','Y') if tuple(axis)!=(0,0,1) else Matrix.Identity(3)
    v=[];f=[];last=[]
    for r,z,*shift in rows:
        ring=[]
        for i in range(n if r else 1):
            a=tau*i/n
            ring.append(len(v))
            v.append(tuple(V(p)+rot@V(((r*cos(a)+(shift or [0])[0])*scale[0],r*sin(a)*scale[1],z*scale[2]))))
        if last:
            for i in range(n):
                j=(i+1)%n
                f.append(tuple(dict.fromkeys((last[i%len(last)],last[j%len(last)],ring[j%len(ring)],ring[i%len(ring)]))))
        elif r:f.append(tuple(reversed(ring)))
        last=ring
    if len(last)>1:f.append(tuple(last))
    part(v,f,c,kind=kind)
def oval(p,size,c,n=8,k=5,axis=(0,0,1),kind='plain'):
    spin(p,[(0,-1)]+[(sin(pi*i/k),-cos(pi*i/k)) for i in range(1,k)]+[(0,1)],c,n,axis,size,kind)
def rod(a,b,r,c,n=10,kind='plain'):
    h=(V(b)-V(a)).length
    t=min(r*.42,h*.32)
    spin(a,[(r*.73,0),(r,t),(r,h-t),(r*.73,h)],c,n,V(b)-V(a),kind=kind)
def finish(name):
    m=bpy.data.meshes.new(name)
    m.from_pydata(vs,[],fs)
    m.update()
    assert not m.validate()
    col=m.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='POINT')
    col.data.foreach_set('color',[v for c in cs for v in c])
    kinds=list(dict.fromkeys(ms))
    for k in kinds:m.materials.append(mat('zone_'+k))
    for face,k in zip(m.polygons,ms):
        face.material_index=kinds.index(k)
        face.use_smooth=True
    o=bpy.data.objects.new(name,m)
    scene.collection.objects.link(o)
    begin()
    return o
def export(group,name,objs,limit):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    count=sum(len(o.data.loop_triangles) for o in objs)
    print('TRIS',name,count,flush=True)
    assert count<=limit
    path=out/group
    path.mkdir(parents=True,exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path/(name+'.glb')),use_selection=True,export_vertex_color='ACTIVE',export_animations=False,export_yup=True)
def render(name,pos,target,width,w,h):
    if not scene.camera:
        data=bpy.data.cameras.new('lens')
        cam=bpy.data.objects.new('camera',data)
        scene.collection.objects.link(cam)
        scene.camera=cam
        data.type='ORTHO'
        data.clip_end=4000
        sun=bpy.data.lights.new('day','SUN')
        sun.energy=2.65
        sun.angle=.28
        light=bpy.data.objects.new('sun',sun)
        scene.collection.objects.link(light)
        light.rotation_euler=(.52,-.64,-.18)
        scene.world=bpy.data.worlds.new('sky')
        scene.world.color=(.72,.81,.9)
        scene.render.engine='CYCLES'
        scene.cycles.samples=5
        scene.cycles.max_bounces=2
        scene.cycles.use_denoising=True
        scene.view_settings.view_transform='Standard'
    cam=scene.camera
    cam.location=pos
    cam.rotation_euler=(V(target)-V(pos)).to_track_quat('-Z','Y').to_euler()
    cam.data.ortho_scale=width
    scene.render.resolution_x=w
    scene.render.resolution_y=h
    scene.render.resolution_percentage=100
    scene.render.filepath=str(screens/('art_'+name+'.png'))
    bpy.ops.render.render(write_still=True)
def board(name,items,cols,view=(.36,1,.46)):
    q=(-V(view)).to_track_quat('-Z','Y')
    rows=math.ceil(len(items)/cols)
    for i,objs in enumerate(items):
        pts=[q.inverted()@v.co for o in objs for v in o.data.vertices]
        lo=V([min(p[j] for p in pts) for j in range(3)])
        hi=V([max(p[j] for p in pts) for j in range(3)])
        scale=min(2.72/(hi.x-lo.x),2.32/(hi.y-lo.y))
        for o in objs:
            o.scale=(scale,)*3
            o.location=q@(V(((i%cols-(cols-1)/2)*3.1,((rows-1)/2-i//cols)*2.7,0))-(hi+lo)*scale/2)
    render(name,V(view)*30,(0,0,0),max(cols*3.1,rows*2.7),cols*330,rows*288)
begin()
