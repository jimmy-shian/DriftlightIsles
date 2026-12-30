import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
SAMPLE = os.path.join(HERE, "..", "style_sample_v01")
sys.path.insert(0, HERE)
sys.path.insert(0, SAMPLE)
from kit import *
import bmesh
import island
import traveler
import rock_mesh
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "models", "arch_zone")
CENTER = Vector((-43.0, 23.0, 0.0))
RADIUS = 28.0
TAU = 2 * math.pi
YUP = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
BUDGET = {"slab": 110, "cherry": 5200, "bush": 420, "stone": 150}
SURFACES = {"glow": "zone_glow", "dark": "zone_dark", "plain": "zone_plain"}
report = {}
layout = {}


def averaged(me):
    total = [Vector((0, 0, 0, 0)) for _ in me.vertices]
    data = me.color_attributes["Col"].data
    for lp in me.loops:
        c = data[lp.index].color
        total[lp.vertex_index] += Vector((c[0], c[1], c[2], 1))
    return [Vector(t[:3]) / max(t[3], 1) for t in total]


def components(bm):
    left, out = set(bm.verts), []
    while left:
        stack, part = [left.pop()], []
        while stack:
            v = stack.pop()
            part.append(v)
            for e in v.link_edges:
                o = e.other_vert(v)
                if o in left:
                    left.remove(o)
                    stack.append(o)
        out.append(part)
    return out


def trim(me, name):
    bm = bmesh.new()
    bm.from_mesh(me)
    dead = set()
    if name == "slab":
        dead = {v for v in bm.verts if v.co.z < -.16}
    elif name in ("cherry", "bush"):
        parts = components(bm)
        trees = []
        for part in parts:
            index = {v: i for i, v in enumerate(part)}
            faces = {f for v in part for f in v.link_faces}
            trees.append(BVHTree.FromPolygons([v.co.copy() for v in part], [[index[v] for v in f.verts] for f in faces]))
        for i, part in enumerate(parts):
            for v in part:
                for j, tree in enumerate(trees):
                    if i == j or name == "cherry" and j == 0:
                        continue
                    at, normal, _, _ = tree.find_nearest(v.co)
                    if (v.co - at).dot(normal) < -.10:
                        dead.add(v)
                        break
    faces = [f for f in bm.faces if all(v in dead for v in f.verts)]
    bmesh.ops.delete(bm, geom=faces, context="FACES")
    bmesh.ops.triangulate(bm, faces=bm.faces)
    out = bpy.data.meshes.new(me.name + "_trim")
    bm.to_mesh(out)
    bm.free()
    return out


def reduce(me, name):
    src = trim(me, name)
    count = len(src.polygons)
    o = bpy.data.objects.new("reduce", src)
    bpy.context.scene.collection.objects.link(o)
    mod = o.modifiers.new("dec", "DECIMATE")
    mod.ratio = min(1, BUDGET[name] / count)
    mod.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get()
    low = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
    bpy.data.objects.remove(o)
    cols, nors = averaged(src), [v.normal.copy() for v in src.vertices]
    pts, faces = [v.co.copy() for v in src.vertices], [tuple(p.vertices) for p in src.polygons]
    tree = BVHTree.FromPolygons(pts, faces)
    tint, normal = [], []
    for v in low.vertices:
        at, _, i, _ = tree.find_nearest(v.co)
        w = poly_3d_calc([pts[k] for k in faces[i]], at)
        tint.append(sum((cols[k] * q for k, q in zip(faces[i], w)), Vector((0, 0, 0))))
        normal.append(sum((nors[k] * q for k, q in zip(faces[i], w)), Vector((0, 0, 0))).normalized())
    data = low.color_attributes["Col"].data
    for lp in low.loops:
        data[lp.index].color = (*tint[lp.vertex_index], 1)
    low.shade_smooth()
    low.normals_split_custom_set_from_vertices(normal)
    return low


def face_out(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    inward = bm.calc_volume(signed=True) < 0
    bm.free()
    if inward:
        me.flip_normals()


def octant(n):
    x, y, z = n.x, n.z, -n.y
    s = abs(x) + abs(y) + abs(z) or 1
    x, y, z = x / s, y / s, z / s
    if z < 0:
        x, y = (1 - abs(y)) * (1 if x >= 0 else -1), (1 - abs(x)) * (1 if y >= 0 else -1)
    return x * .5 + .5, y * .5 + .5


def surface(kind):
    m = bpy.data.materials.get(kind) or bpy.data.materials.new(kind)
    return m


def export(name, me, ink):
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return export_object(name, o, ink)


def export_object(name, o, ink):
    me = o.data
    me.name = name
    o.name = name
    bm_free = [m.name.split(".")[0] if m else "" for m in me.materials]
    kinds = [SURFACES.get(n, "zone_surface") for n in bm_free] or ["zone_surface"]
    order = list(dict.fromkeys(kinds[p.material_index] if p.material_index < len(kinds) else "zone_surface" for p in me.polygons))
    index = [order.index(kinds[p.material_index] if p.material_index < len(kinds) else "zone_surface") for p in me.polygons]
    me.materials.clear()
    for k in order:
        me.materials.append(surface(k))
    me.polygons.foreach_set("material_index", index)
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    if ink:
        uv = me.uv_layers.new(name="ink")
        enc = [octant(v.normal) for v in me.vertices]
        for lp in me.loops:
            u, v = enc[lp.vertex_index]
            uv.data[lp.index].uv = (u, 1 - v)
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.color_attributes.render_color_index = me.color_attributes.find("Col")
    for q in bpy.context.selected_objects:
        q.select_set(False)
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT")
    report[name] = sum(len(p.vertices) - 2 for p in me.polygons)
    return o


def transform(m):
    m = YUP @ Matrix.Translation(-CENTER) @ m @ YUP.inverted()
    return [round(m[r][c], 5) for c in range(3) for r in range(3)] + [round(m[r][3], 5) for r in range(3)]


def painted(name, shape, colors, normals=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(shape[0], [], shape[1])
    data = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
    for lp in me.loops:
        data[lp.index].color = (*colors[lp.vertex_index], 1)
    me.shade_smooth()
    if normals:
        me.normals_split_custom_set_from_vertices(normals)
    return me


def ground(paint, pal):
    rings, seg = 24, 72
    v, f, c, up = [(CENTER.x, CENTER.y, island.height(CENTER.x, CENTER.y))], [], [], []
    rim = [RADIUS * (1 + .05 * noise.noise(Vector((math.cos(TAU * i / seg) * 2, math.sin(TAU * i / seg) * 2, 3)))) for i in range(seg)]
    for j in range(1, rings + 1):
        for i in range(seg):
            a = TAU * i / seg
            r = rim[i] * j / rings
            x, y = CENTER.x + math.cos(a) * r, CENTER.y + math.sin(a) * r
            v.append((x, y, island.height(x, y)))
    under = [(1.01, -.9), (.985, -1.8), (.97, -4.5), (.88, -6), (.80, -10), (.60, -14), (.36, -19), (.12, -24)]
    for k, z in under:
        for i in range(seg):
            a = TAU * i / seg
            d = Vector((math.cos(a), math.sin(a), 0))
            r = rim[i] * k * (1 + (.16 * noise.noise(d * 4 + Vector((0, 0, z * .1))) if z < -2 else 0))
            x, y = CENTER.x + d.x * r, CENTER.y + d.y * r
            v.append((x, y, island.height(CENTER.x + d.x * rim[i], CENTER.y + d.y * rim[i]) + z))
    n = rings + len(under)
    f += [(0, 1 + i, 1 + (i + 1) % seg) for i in range(seg)]
    for j in range(n - 1):
        for i in range(seg):
            m = (i + 1) % seg
            f.append((1 + j * seg + i, 1 + (j + 1) * seg + i, 1 + (j + 1) * seg + m, 1 + j * seg + m))
    f.append(tuple(1 + (n - 1) * seg + i for i in reversed(range(seg))))
    me = painted("ground", (v, f), [(1, 1, 1)] * len(v))
    for i, p in enumerate(me.vertices):
        if i <= rings * seg:
            q = paint(p.co, Vector((0, 0, 1)))
        elif i <= (rings + 1) * seg:
            q = tuple(pal["lip"][:3])
        else:
            t = noise.noise(Vector((p.co.x * .12, p.co.y * .12, p.co.z * .3)))
            q = tuple(Vector(pal["rock"][:3]).lerp(Vector(pal["rock_light" if t > 0 else "rock_dark"][:3]), min(1, abs(t) * 2.2)))
        c.append(q)
    data = me.color_attributes["Col"].data
    for lp in me.loops:
        data[lp.index].color = (*c[lp.vertex_index], 1)
    return me


def ridge(paint, tall):
    line = []
    pts = [Vector(p) for p in island.CLIFF]
    for a, b in zip(pts, pts[1:]):
        k = max(2, int((b - a).length / 1.4))
        line += [a.lerp(b, i / k) for i in range(k)]
    for _ in range(3):
        line = [line[0]] + [(line[i - 1] + line[i] * 2 + line[i + 1]) / 4 for i in range(1, len(line) - 1)] + [line[-1]]
    line = [p for p in line if (p - CENTER.xy).length < RADIUS - 1.5]
    steps = [(-.5, 0), (0, .0), (.25, .10), (.5, .22), (.8, .36), (1.1, .50), (1.5, .64), (1.9, .78), (2.3, .89), (2.8, .97), (3.4, 1), (5, 1), (7, .98), (8.4, .86), (9, .5), (9.4, .0)]
    v, f = [], []
    n = len(steps)
    for i, p in enumerate(line):
        d = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        out = Vector((-d.y, d.x))
        end = min(i, len(line) - 1 - i) / 5
        k = max(0, min(1, end)) ** .5
        for off, up in steps:
            q = p + out * off
            low = tall["low"](q.x, q.y) - .6
            top = tall["high"](p.x + out.x * 5, p.y + out.y * 5) - 1
            lump = 1.1 * noise.noise(Vector((q.x * .13, q.y * .13, up * 1.6))) if .05 < up < .99 else 0
            v.append((q.x - out.x * lump, q.y - out.y * lump, low + (top - low) * up * k))
    for i in range(len(line) - 1):
        for j in range(n - 1):
            f.append((i * n + j, (i + 1) * n + j, (i + 1) * n + j + 1, i * n + j + 1))
    me = painted("ridge", (v, f), [(1, 1, 1)] * len(v))
    tint = [paint(p.co, Vector((0, 0, 1))) for p in me.vertices]
    data = me.color_attributes["Col"].data
    for lp in me.loops:
        data[lp.index].color = (*tint[lp.vertex_index], 1)
    return me


def patch(me, keep_ratio, chunk):
    rnd = random.Random(9)
    data = me.color_attributes["Col"].data
    v, f, c = [], [], []
    polys = me.polygons
    for s in range(0, len(polys), chunk):
        group = [polys[k] for k in range(s, min(s + chunk, len(polys)))]
        p = me.vertices[group[0].vertices[0]].co
        if (p.xy - CENTER.xy).length > RADIUS - 1.6 or rnd.random() > keep_ratio:
            continue
        for q in group:
            b = len(v)
            for li in q.loop_indices:
                v.append(me.vertices[me.loops[li].vertex_index].co - CENTER)
                c.append(tuple(data[li].color[:3]))
            f.append(tuple(range(b, len(v))))
    return painted(me.name + "_patch", (v, f), c, [Vector((0, 0, 1))] * len(v))


def main():
    os.makedirs(OUT, exist_ok=True)
    st = Stage("D")
    island.build(st)
    dry = island.height
    placed, source = {}, {}
    for o in list(st.scene.objects):
        if o.type != "MESH":
            continue
        name = o.data.name
        kind = name.split("_")[0]
        at = o.matrix_world.translation
        reach = RADIUS + .5 if kind in ("crag", "grey") else RADIUS - 2
        if (at.xy - CENTER.xy).length > reach or kind not in (*BUDGET, "crag", "grey", "arch", "lantern"):
            continue
        source[name] = o.data
        placed.setdefault(name, []).append(o.matrix_world.copy())
    tufts, blooms = st.scene.objects["grass_tufts"].data, st.scene.objects["wild_flowers"].data
    hero = Vector((-40.6, 13.2))
    hero_m = trs(hero.x, hero.y, dry(hero.x, hero.y) + .10, rz=math.pi + island.ARCH_RZ - .12)

    for name, me in source.items():
        kind = name.split("_")[0]
        if kind in ("crag", "grey"):
            seed = int(name.split("_")[1]) + (20 if kind == "grey" else 0)
            v, f, bias = rock_mesh.pillar(seed)
            tint = tuple(st.pal["grass" if kind == "crag" else "rock_cool"][:3])
            o = bpy.data.objects.new(name, rock_mesh.rock(name, v, f, tint, bias))
            report[name] = rock_mesh.ship(name, [o], "zone_rock" if kind == "crag" else "zone_rock_cool", OUT)
        else:
            export(name, reduce(me, kind) if kind in BUDGET else me, True)
        layout[name] = [transform(m) for m in placed[name]]

    body = traveler.build(st, None, 0, low=True)
    for q in bpy.context.selected_objects:
        q.select_set(False)
    for o in body:
        while len(o.data.materials) > 1:
            o.data.materials.pop(index=1)
        if o.data.name.split(".")[0] in ("seam", "leaf"):
            o.data.materials[0] = surface("plain")
        face_out(o.data)
        o.select_set(True)
    bpy.context.view_layer.objects.active = body[0]
    bpy.ops.object.join()
    export_object("traveler", bpy.context.view_layer.objects.active, True)
    layout["traveler"] = [transform(hero_m)]

    grass, flowers = patch(tufts, 1.0, 4), patch(blooms, 1.0, 6)
    real_cliff = island.cliff_d
    island.water_d = lambda p: 99.0
    high = lambda x, y: dry(x, y)
    island.cliff_d = lambda p: -99.0
    low_h = lambda x, y: dry(x, y)
    paint = island.ground_paint(st)
    shift = Matrix.Translation(-CENTER)
    me = ground(paint, st.pal)

    def top(x, y):
        island.cliff_d = real_cliff
        h = high(x, y)
        island.cliff_d = lambda p: -99.0
        return h

    wall = ridge(paint, {"low": low_h, "high": top})
    for q in (me, wall):
        q.transform(shift)
    for q in (me, wall):
        uv = q.uv_layers.new(name="bias").data
        for lp in q.loops:
            uv[lp.index].uv = (.5, .5)
    for name, q in (("ground", me), ("ridge", wall)):
        report[name] = rock_mesh.ship(name, [bpy.data.objects.new(name, q)], "zone_rock", OUT)
    for name, q in (("grass", grass), ("flowers", flowers)):
        export(name, q, False)
    for name in ("ground", "ridge", "grass", "flowers"):
        layout[name] = [transform(Matrix.Translation(CENTER))]

    hz = dry(hero.x, hero.y)
    eye, aim = Vector((hero.x + 2.3, hero.y - 6.0, hz + 2.5)), Vector((hero.x - .9, hero.y + 6, hz + 1.95))
    put = lambda p: [round(k, 4) for k in (YUP @ (p - CENTER))]
    layout_doc = {"instances": layout, "camera": {"eye": put(eye), "aim": put(aim)}}
    with open(os.path.join(OUT, "layout.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(layout_doc, fh, indent=1)
    total = sum(report[n] * len(layout[n]) for n in layout)
    for n in sorted(report):
        print("PART", n, report[n], "x", len(layout[n]))
    print("ZONE_TRIS", total)


if __name__ == "__main__":
    main()
