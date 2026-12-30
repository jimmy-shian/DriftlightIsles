from kit import *
import os

TAU = 2 * math.pi
PROFILE = [(1.06, -.12), (1.03, .02), (.97, .13), (.95, .24), (.94, .285), (.86, .305), (.84, .42), (.83, .55), (.82, .585), (.75, .605), (.73, .74), (.72, .83), (.69, .90), (.62, .945), (.44, .972), (.2, .985)]
ROOT = [(.05, -.74), (.22, -.64), (.40, -.50), (.46, -.47), (.62, -.35), (.80, -.22), (.86, -.19), (.98, -.06)]


def pillar(seed, root=False, sides=20):
    k0 = seed * 5.3
    prof = ROOT + PROFILE[1:] if root else PROFILE
    corners = 5 + seed % 3
    turn = noise.noise(Vector((k0, 1, 1))) * 3
    v, f, bias = [], [], []
    for rad, z in prof:
        for i in range(sides):
            a = TAU * i / sides
            d = Vector((math.cos(a), math.sin(a), 0))
            w = (a + turn) % (TAU / corners) - TAU / corners / 2
            facet = math.cos(math.pi / corners) / math.cos(w)
            body = 1 + .55 * (facet - .9)
            lobe = .30 * noise.noise(d * 1.1 + Vector((k0, 0, z * .5))) + .12 * noise.noise(d * 2.4 + Vector((0, k0, z * .8)))
            step = .035 * noise.noise(d * 1.6 + Vector((k0, 3, 0))) if .1 < z < .93 else 0
            tilt = .06 * noise.noise(d * 1.2 + Vector((k0, 3, 0))) * max(0, min(1, z * 1.4))
            q = rad * body * (1 + lobe)
            v.append((d.x * q + .09 * z * z, d.y * q, z + tilt + step))
            bias.append(1.0 if z > .96 else .5 if z > .25 else 0.0)
    for j in range(len(prof) - 1):
        for i in range(sides):
            m = (i + 1) % sides
            f.append((j * sides + i, j * sides + m, (j + 1) * sides + m, (j + 1) * sides + i))
    f.append(tuple((len(prof) - 1) * sides + i for i in range(sides)))
    if root:
        f.append(tuple(reversed(range(sides))))
    return v, f, bias


def rock(name, v, f, colors, bias):
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    data = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
    uv = me.uv_layers.new(name="bias").data
    for lp in me.loops:
        c = colors if isinstance(colors, tuple) else colors[lp.vertex_index]
        data[lp.index].color = (c[0], c[1], c[2], 1)
        uv[lp.index].uv = (bias if isinstance(bias, float) else bias[lp.vertex_index], .5)
    me.shade_smooth()
    return me


def ship(name, objects, kind, out):
    m = bpy.data.materials.get(kind) or bpy.data.materials.new(kind)
    for q in bpy.context.selected_objects:
        q.select_set(False)
    for o in objects:
        if o.name not in bpy.context.scene.collection.objects:
            bpy.context.scene.collection.objects.link(o)
        o.data.materials.clear()
        o.data.materials.append(m)
        o.data.polygons.foreach_set("material_index", [0] * len(o.data.polygons))
        o.data.color_attributes.active_color = o.data.color_attributes["Col"]
        o.data.color_attributes.render_color_index = o.data.color_attributes.find("Col")
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT")
    return sum(len(p.vertices) - 2 for o in objects for p in o.data.polygons)
