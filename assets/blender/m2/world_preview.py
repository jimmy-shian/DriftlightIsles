import sys,os
sys.path.insert(0,os.path.dirname(__file__))
from studio import *
from audit import read,array,np,models,base
world=models/'world_m1'
old='before' in sys.argv
if old:world=base
def load(name):
    d,b=read(world/(name+'.glb'))
    for node in d['nodes']:
        for q in d['meshes'][node['mesh']]['primitives']:
            a=q['attributes']
            get=lambda k:array(d,b,a[k])
            v=get('POSITION')[:,[0,2,1]].copy()
            v[:,1]*=-1
            n=get('NORMAL')[:,[0,2,1]].copy()
            n[:,1]*=-1
            f=array(d,b,q['indices']).reshape(-1,3)
            c=get('COLOR_0')[:,:3]
            c=c.astype(float)/np.iinfo(c.dtype).max if c.dtype.kind=='u' else c.copy()
            if name in ('home_ground','home_rocks','home_rocks_far','boulders','isle_ground','pillars_warm','pillars_cool','far_isle'):
                u=get('TEXCOORD_0')
                k=u[:,1:2]
                gray=(k>1.5)|(name=='pillars_cool')
                k=np.where(gray,k-2,k)
                light=np.where(gray,rgb('CCC4BE'),rgb('E4D1B6'))
                dark=np.where(gray,rgb('827874'),rgb('946D52'))
                rock=dark+(light-dark)*np.clip(k,0,1)
                cover=np.clip((n[:,2:3]+(u[:,:1]-.5)*3-.58)/.25,0,1)
                c=c*cover+rock*(1-cover)
            if name in ('clouds','foam'):c[:]=rgb('FFF9ED')
            me=bpy.data.meshes.new(node['name'])
            me.from_pydata(v.tolist(),[],f.tolist())
            me.shade_smooth()
            if name!='turf':
                me.normals_split_custom_set_from_vertices(n.tolist())
            col=me.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='POINT')
            col.data.foreach_set('color',np.column_stack((c,np.ones(len(v)))).astype('f').ravel())
            material=mat('grass' if name=='turf' else 'preview')
            if name=='turf':
                t=material.node_tree
                bs=t.nodes.get('Principled BSDF')
                t.links.new(bs.inputs[0].links[0].from_socket,bs.inputs['Emission Color'])
                bs.inputs['Emission Strength'].default_value=.46
            me.materials.append(material)
            o=bpy.data.objects.new(node['name'],me)
            scene.collection.objects.link(o)
            o['group']=name
scene.view_settings.exposure=-.48
for p in sorted(world.glob('*.glb')):
    if not p.stem.startswith('solid'):load(p.stem)
def shot(name,p,t,width,far=False):
    if 'only' in sys.argv and name not in sys.argv:return
    for o in scene.objects:
        if o.type=='MESH':
            g=o['group']
            o.hide_render=(name=='underside' and g=='clouds') or (g in ('clutter_near','home_rocks','turf') if far else g in ('clutter_far','home_rocks_far'))
    delta=V(p)-V(t)
    render(('m1_' if old else '')+name,V(t)+delta.normalized()*max(delta.length,width*1.95),t,width,1120,748)
shot('home',(86,-287,105),(0,0,-16),312,True)
shot('isle',(-208,-93,95),(-365,110,0),176,True)
shot('altar',(43,-31,16),(31,-8,3),32)
shot('shore',(6,-52,45),(-14,26,9),90)
shot('bridge',(-9,-59,13),(-21,-42,1.5),22)
shot('stairs',(47,3,14),(53,13,7),24)
shot('underside',(88,-260,-165),(0,0,-32),305,True)
shot('clouds',(320,285,159),(200,700,5),355,True)
