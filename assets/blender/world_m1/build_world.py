import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
if "--" not in sys.argv:
    sys.argv += ["--", "D"]
sys.path.insert(0, os.path.join(HERE, "..", "arch_zone_v01"))
import build_zone as bz
from build_zone import *
import numpy as np
from mathutils.geometry import delaunay_2d_cdt

import home_v2
import unify

OUT = os.path.join(bz.ROOT, "game", "assets", "models", "world_m1")
bz.OUT = OUT
bz.CENTER = Vector((0, 0, 0))
ISLE_RIM = 256
CELL = 26.0
GRASS_CELL = 20.0
NEAR = {"slab": 90, "cherry": 3000, "bush": 280, "stone": 150, "tree": 2000, "pine": 520, "giant": 8000, "fir": 640, "oak": 1900, "sakura": 2600, "shrub": 340}
FAR = {"slab": 16, "stone": 40}
TRUNK = {"cherry": (.3, 3.0), "tree": (.3, 3.0), "pine": (.24, 3.0), "giant": (1.5, 10.0), "fir": (.26, 3.0), "oak": (.42, 3.0), "sakura": (.42, 3.0)}
ISLE = Matrix.Translation((-365, 110, 12)) @ Matrix.Rotation(1.28, 4, "Z")
UP = Vector((0, 0, 1))
rnd = random.Random(41)

HILL, HILL_STEPS = (-24, 14), [(17, 3.4), (11.5, 6.2)]
MOUND, MOUND_STEPS = (23, 8), [(21, 2.8), (15, 4.9), (9.5, 7.0)]
OUTLET = Vector((.86, -.51)).normalized()
BROOK = island.flow([(HILL[0] + OUTLET.x * 13.5, HILL[1] + OUTLET.y * 13.5), (-7, 2), (-3, -6), (-5, -16), (-1, -27), (2, -38), (3, -62)])
MOUND_DIR = Vector((-.55, -.83)).normalized()


def isle_radius(a):
    d = Vector((math.cos(a), math.sin(a), 0))
    oval = 1 / math.sqrt((d.x / 58) ** 2 + (d.y / 49) ** 2)
    return oval * (1 + .10 * noise.noise(d * 1.6 + Vector((7, 2, 0))) + .05 * noise.noise(d * 4.4))


def brook_d(p):
    return island.line_dist(p, BROOK) - 2.4


def tier_r(c, x, y):
    dx, dy = x - c[0], y - c[1]
    return math.hypot(dx, dy) * (1 + .07 * math.sin(3 * math.atan2(dy, dx) + c[0]))


def isle_height(x, y):
    h = 1.7 + 1.0 * island.nz(x, y, .04, 11) + .3 * island.nz(x, y, .11, 12)
    for c, steps in ((HILL, HILL_STEPS), (MOUND, MOUND_STEPS)):
        r = tier_r(c, x, y)
        for rad, top in steps:
            if r < rad:
                h = top + .22 * island.nz(x, y, .13, top)
    w = brook_d((x, y))
    if w < 4:
        h = -1.5 + (max(h, .8) + 1.5) * island.sstep(-2.2, 2.4, w)
    return h


def isle_terrain():
    n = ISLE_RIM
    outline = [(math.cos(a) * isle_radius(a), math.sin(a) * isle_radius(a)) for a in [TAU * i / n for i in range(n)]]
    pts, edges = list(outline), [(i, (i + 1) % n) for i in range(n)]
    keep = lambda p, m: math.hypot(*p) < isle_radius(math.atan2(p[1], p[0])) - m
    guide = []
    for c, steps in ((HILL, HILL_STEPS), (MOUND, MOUND_STEPS)):
        for rad, _ in steps:
            k = int(rad * 6)
            for e in home_v2.LIP:
                for i in range(k):
                    a = TAU * i / k
                    q = (rad + e) / (1 + .07 * math.sin(3 * a + c[0]))
                    guide.append((c[0] + math.cos(a) * q, c[1] + math.sin(a) * q))
    for a, b in zip(BROOK, BROOK[1:]):
        a, b = Vector(a), Vector(b)
        s = Vector((-(b - a).y, (b - a).x)).normalized()
        for e in (-5, -3.6, -2.2, 0, 2.2, 3.6, 5):
            guide.append(tuple(a + s * e))
    for p in guide:
        if keep(p, 1.2) and all(math.hypot(p[0] - q[0], p[1] - q[1]) > .082 for q in pts):
            pts.append(p)
    for j in range(-32, 33):
        for i in range(-32, 33):
            p = ((i + .5 * (j % 2)) * 2.4 + rnd.uniform(-.6, .6), j * 2.1 + rnd.uniform(-.6, .6))
            if keep(p, 1.3) and all(math.hypot(p[0] - q[0], p[1] - q[1]) > 1.2 for q in pts):
                pts.append(p)
    v2, _, tris, *_ = delaunay_2d_cdt([Vector(p) for p in pts], edges, [list(range(n))], 1, 1e-4)
    def rounded(p):
        h = isle_height(*p)
        for c, steps in ((HILL,HILL_STEPS),(MOUND,MOUND_STEPS)):
            r = tier_r(c,*p)
            for rad, top in steps:
                if abs(r-rad) < .73:
                    d = p - Vector(c)
                    edge = Vector(c) + d * (rad/r)
                    delta = d.normalized()
                    return home_v2.roll(h,r-rad,isle_height(*(edge+delta)),isle_height(*(edge-delta)))
        return h
    v = [(p.x, p.y, rounded(p)) for p in v2]
    f = []
    for t in tris:
        a, b, c = (v2[i] for i in t)
        f.append(tuple(t) if (b - a).cross(c - a) > 0 else tuple(reversed(t)))
    prof = [(1, 0), (1.005, -1.3), (.985, -2), (.98, -5.5), (.94, -7), (.93, -12), (.86, -14), (.80, -21), (.68, -24), (.58, -32), (.42, -36), (.32, -42), (.21, -45), (.11, -46.6), (.045, -47)]
    sv, sf = [], []
    for j, (k, z) in enumerate(prof):
        for x, y in outline:
            a = math.atan2(y, x)
            d = Vector((math.cos(a), math.sin(a), 0))
            deep = min(1, max(0, -z - 2) / 14)
            lobe = 1 + deep * (.12 * noise.noise(d * 2.6 + Vector((4, 0, z * .02))) + .045 * noise.noise(d * 5 + Vector((0, 5, z * .05))))
            low = z * (1 + .17 * deep * min(1, k * 1.6) * noise.noise(d * 2.2 + Vector((9, 9, 0))))
            top = isle_height(x, y)
            sv.append((x * k * lobe, y * k * lobe, top * max(0, 1 - max(0, j - 2) / 6) + low))
    rings = home_v2.soften_rings(np.array(sv).reshape(-1,n,3),4)
    rings[0] = sv[:n]
    rings[1:-1] = .5*rings[1:-1]+.25*(rings[:-2]+rings[2:])
    rim = rings[0]
    side = rim.copy()
    side[:,2] = 0
    side /= np.linalg.norm(side, axis=1)[:,None]
    rings = np.concatenate(([rim + side * k - (0,0,h) for k,h in [(0,0),(.31,.04),(.54,.17),(.68,.38),(.7,.64),(.58,.92)]], rings[1:]))
    sv = rings.reshape(-1,3).tolist()
    for j in range(len(rings) - 1):
        for i in range(n):
            m = (i + 1) % n
            sf.append((j * n + i, (j + 1) * n + i, (j + 1) * n + m, j * n + m))
    sf.append(tuple((len(rings) - 1) * n + i for i in reversed(range(n))))
    return (v, f), (sv, sf), outline


def giant_tree(st):
    s = ring_solid([(2.5, -.8), (1.95, .3), (1.45, 1.6), (1.2, 3.6), (1.1, 6), (1.0, 8.2), (.7, 10.4)], 12, "trunk", .10, 3)
    r = random.Random(6)
    s.v = [(x + .39 * math.sin(z * .66), y + .17 * math.sin(z * .92), z) for x, y, z in s.v]

    def limb(path, thick):
        n = 7
        v, f = [], []
        for j, p in enumerate(path):
            d = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
            a = d.cross(UP).normalized()
            b = a.cross(d)
            rad = thick * (1 - .72 * j / (len(path) - 1))
            v += [tuple(p + (a * math.cos(TAU * i / n) + b * math.sin(TAU * i / n)) * rad) for i in range(n)]
        for j in range(len(path) - 1):
            f += [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for i in range(n)]
        f += [tuple(range(n)), tuple(reversed(range(len(v) - n, len(v))))]
        s.add(v, f, "trunk")

    for k in range(7):
        a = TAU * k / 7 + r.uniform(-.2, .2)
        d = Vector((math.cos(a), math.sin(a), 0))
        limb([d * .8 + UP * 1.7, d * 1.9 + UP * .75, d * 3.1 + UP * .25, d * r.uniform(4.2, 5.4) - UP * .35], .62)
    crowns = [(0, 0, 14.6, 4.6)]
    for k in range(6):
        a = TAU * k / 6 + r.uniform(-.25, .25)
        d = Vector((math.cos(a), math.sin(a), 0))
        far, z = r.uniform(5.2, 6.8), r.uniform(9.6, 12.4)
        limb([d * .4 + UP * (5.6 + k % 3), d * 2.2 + UP * (7.4 + k % 3 * .8), d * far * .75 + UP * (z - .8), d * far + UP * z], .5)
        crowns.append((d.x * far, d.y * far, z + .4, r.uniform(2.9, 3.7)))
        b = a + .52
        crowns.append((math.cos(b) * 3.6, math.sin(b) * 3.6, r.uniform(12.6, 14), r.uniform(2.5, 3.2)))
    for k, (x, y, z, rad) in enumerate(crowns):
        b = ico(3, "leaf", .22, 70 + k, (rad, rad, rad * .62), 1.5)
        b.v = home_v2.leaf_cloud(b.v, k)
        b.c = island.shaded(b, ["leaf"], r)
        s.merge(b, trs(x, y, z))
        for j in range(2):
            a = 2.4 * k + j * 2.8
            bud = ico(2, "leaf", .16, 90 + k + j, (rad * .58, rad * .63, rad * .41))
            bud.v = home_v2.leaf_cloud(bud.v, a)
            bud.c = island.shaded(bud, ["leaf"], r)
            s.merge(bud, trs(x + math.cos(a) * rad * .79, y + math.sin(a) * rad * .79, z + rad * (.19 - j * .32)))
    return s


def shell_count(bm):
    if any(not e.is_contiguous for e in bm.edges) or any(not v.is_manifold for v in bm.verts):
        return 0
    if any(len(f.verts) != 3 or not f.calc_area() > 1e-10 for f in bm.faces):
        return 0
    if len({frozenset(f.verts) for f in bm.faces}) != len(bm.faces):
        return 0
    parts = components(bm)
    for part in parts:
        faces = {f for v in part for f in v.link_faces}
        origin = part[0].co
        volume = 0.0
        for f in faces:
            a, b, c = (v.co - origin for v in f.verts)
            volume += a.dot(b.cross(c))
        if not math.isfinite(volume) or abs(volume) < 1e-10:
            return 0
        if volume < 0:
            bmesh.ops.reverse_faces(bm, faces=list(faces))
    return len(parts)


def closed_lod(me, count):
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    shells = shell_count(bm)
    if not shells:
        bm.free()
        raise ValueError(f"{me.name} 的來源網格未封閉或有退化面")
    src = bpy.data.meshes.new(me.name + "_tri")
    bm.to_mesh(src)
    bm.free()
    src.update()
    obj = bpy.data.objects.new("closed_lod", src)
    bpy.context.scene.collection.objects.link(obj)
    try:
        mod = obj.modifiers.new("dec", "DECIMATE")
        mod.use_collapse_triangulate = True
        while count < len(src.polygons):
            mod.ratio = count / len(src.polygons)
            dg = bpy.context.evaluated_depsgraph_get()
            bm = bmesh.new()
            bm.from_object(obj, dg)
            if shell_count(bm) == shells:
                low = bpy.data.meshes.new(me.name + "_lod")
                bm.to_mesh(low)
                bm.free()
                break
            bm.free()
            count = math.ceil(count * 1.5)
        else:
            low = src.copy()
        low.update()
        pts = [v.co.copy() for v in src.vertices]
        faces = [tuple(p.vertices) for p in src.polygons]
        tree = BVHTree.FromPolygons(pts, faces, all_triangles=True)
        cols = averaged(src)
        tint, normals = [], []
        for v in low.vertices:
            at, _, i, _ = tree.find_nearest(v.co)
            face = faces[i]
            weights = poly_3d_calc([pts[k] for k in face], at)
            tint.append(sum((cols[k] * w for k, w in zip(face, weights)), Vector()))
            normal = sum((src.vertices[k].normal * w for k, w in zip(face, weights)), Vector()).normalized()
            normals.append(normal if normal.dot(v.normal) > .25 else v.normal.copy())
        col = low.color_attributes.get("Col")
        if col is None:
            col = low.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        data = col.data
        for lp in low.loops:
            data[lp.index].color = (*tint[lp.vertex_index], 1)
        low.shade_smooth()
        low.normals_split_custom_set_from_vertices(normals)
        return low
    finally:
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.meshes.remove(src)


def lower(me, kind, count):
    if kind in unify.BLOBS:
        return closed_lod(me, count)
    mode = "slab" if kind == "slab" else "stone"
    keep = dict(bz.BUDGET)
    bz.BUDGET[mode] = count
    low = reduce(me, mode)
    bz.BUDGET.update(keep)
    return low


def arrays(me):
    me.calc_loop_triangles()
    n = len(me.vertices)
    v, k = np.empty(n * 3), np.empty(n * 3)
    me.vertices.foreach_get("co", v)
    me.vertices.foreach_get("normal", k)
    t = np.empty(len(me.loop_triangles) * 3, dtype=np.int64)
    me.loop_triangles.foreach_get("vertices", t)
    if me.has_custom_normals:
        c = np.empty(len(me.loops) * 3)
        me.corner_normals.foreach_get("vector", c)
        at = np.empty(len(me.loops), dtype=np.int64)
        me.loops.foreach_get("vertex_index", at)
        k = k.reshape(-1, 3)
        k[at] = c.reshape(-1, 3)
    return v.reshape(-1, 3), k.reshape(-1, 3), t.reshape(-1, 3), np.array([tuple(q) for q in averaged(me)])


def burst(me):
    v, f, c = [], [], []
    data = me.color_attributes["Col"].data
    for p in me.polygons:
        b = len(v)
        for li in p.loop_indices:
            v.append(tuple(me.vertices[me.loops[li].vertex_index].co))
            c.append(tuple(data[li].color[:3]))
        f.append(tuple(range(b, len(v))))
    return painted(me.name + "_flat", (v, f), c)


def valid_triangles(v, t):
    a, b, c = v.astype(np.float32)[t].transpose(1, 0, 2)
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1)
    t = t[np.isfinite(area) & (area > 1e-10)]
    _, first = np.unique(np.sort(t, axis=1), axis=0, return_index=True)
    return t[np.sort(first)]


def bake(name, parts):
    vs, ns, ts, cs, base = [], [], [], [], 0
    for (v, n, t, c), m in parts:
        a = np.array(m)
        q = v @ a[:3, :3].T + a[:3, 3]
        r = n @ np.linalg.inv(a[:3, :3])
        r /= np.maximum(np.linalg.norm(r, axis=1, keepdims=True), 1e-9)
        vs.append(q); ns.append(r); ts.append(t + base); cs.append(c)
        base += len(v)
    v, n, t, c = (np.concatenate(k) for k in (vs, ns, ts, cs))
    if name.startswith(("near_", "far_")):
        t = valid_triangles(v, t)
    me = bpy.data.meshes.new(name)
    me.from_pydata(v.tolist(), [], t.tolist())
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
    rgba = np.concatenate([c, np.ones((len(c), 1))], axis=1)[t.reshape(-1)]
    col.foreach_set("color", rgba.astype(np.float32).ravel())
    me.shade_smooth()
    me.normals_split_custom_set_from_vertices(n.tolist())
    return me, n


def obj(name, me):
    me.name = name
    return bpy.data.objects.new(name, me)


def uv_by_vertex(me, name, table):
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    uv = me.uv_layers.new(name=name).data
    for lp in me.loops:
        uv[lp.index].uv = table[lp.vertex_index]


def ship(name, objects, kind):
    report[name] = rock_mesh.ship(name, objects, kind, OUT)


def ground_mesh(name, shape, colors, m, bias=.5):
    me = painted(name, (shape[0], shape[1]), colors)
    me.transform(m)
    uv_by_vertex(me, "bias", [(.83 if name == "isle_cliff" and i < 5*ISLE_RIM else bias, .5) for i in range(len(me.vertices))])
    return me


def ramp(a, b, width, thick=2.0):
    a, b = Vector(a), Vector(b)
    s = Vector((-(b - a).y, (b - a).x, 0)).normalized() * width / 2
    d = UP * thick
    v = [a - s, a + s, b + s, b - s, a - s - d, a + s - d, b + s - d, b - s - d]
    return [tuple(p) for p in v], [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]


def stairs(center, d, r0, r1, z0, z1, n):
    s = Shape()
    for k in range(n):
        t = k / (n - 1)
        rr = r0 + (r1 - r0) * t
        s.merge(block(3.2, abs(r1 - r0) / n * 1.2, 1.7, "stone_light" if k % 2 else "stone"), trs(center[0] + d.x * rr, center[1] + d.y * rr, z0 + (z1 - z0) * t - 1.55, rz=math.atan2(d.y, d.x) + math.pi / 2))
    return s


class Solid:
    def __init__(self):
        self.v, self.f = [], []

    def add(self, shape, m=Matrix.Identity(4)):
        b = len(self.v)
        self.v += [tuple(m @ Vector(p)) for p in shape[0]]
        self.f += [tuple(i + b for i in q) for q in shape[1]]

    def mesh(self, me, m):
        self.add(([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons]), m)

    def save(self, name):
        me = painted(name, (self.v, self.f), [(1, 1, 1)] * len(self.v))
        ship(name, [obj(name, me)], "zone_plain")


def waterfall(name, at, out, width, z0, z1, throw, pal, m):
    o = Vector((*out, 0)).normalized()
    side = Vector((-o.y, o.x, 0))
    rows, cols = 12, 12
    v, c, uv = [], [], []
    for j in range(rows + 1):
        t = j / rows
        for i in range(cols + 1):
            u = i / cols
            z = z0 + (z1 - z0) * max(0, (t - .12) / .88) ** 1.35
            k = -2.5 + 2.5 * min(1, t / .12) + throw * max(0, t - .1) ** .6
            v.append(tuple(m @ (Vector((*at, z)) + o * (k + .25 * noise.noise(Vector((i * .7, j * .2, z0)))) + side * (u - .5) * width * (1 + .25 * t))))
            n = noise.noise(Vector((i * .43, j * .33, z0)))
            c.append(pal["foam"] if j > 9 or n > .12 else pal["water"] if n > -.1 else pal["water_mid"])
            uv.append((u, 1 - t))
    w = cols + 1
    f = [(j * w + i, (j + 1) * w + i, (j + 1) * w + i + 1, j * w + i + 1) for j in range(rows) for i in range(cols)]
    me = painted(name, (v, f), c)
    uv_by_vertex(me, "flow", uv)
    return obj(name, me)


def soft_star(r, inner, depth, color, tall=1.35):
    v = [(0,-depth,0),(0,depth,0)]
    f = []
    for i in range(32):
        a = TAU*i/32
        k = r*(.45+.43*math.cos(2*a)**4)
        v.append((math.cos(a)*k,0,math.sin(a)*k*tall))
        j = (i+1)%32
        f.extend([(0,i+2,j+2),(1,j+2,i+2)])
    return Shape().add(v,f,color)


def soft_cloud(seed):
    r = random.Random(seed)
    cloud = Shape()
    for k in range(7):
        a = k * TAU / 6 + r.uniform(-.2, .2)
        d = r.uniform(.55, .79) if k else 0
        radius = r.uniform(.39, .62) if k else .81
        height = r.uniform(.53, .96) if k else r.uniform(1.19, 1.48)
        puff = ico(2, "cloud", .035, seed * 7 + k)
        puff.v = [(x * radius + math.cos(a) * d, y * radius + math.sin(a) * d * .83,
                   -.14 + (height * z if z > 0 else .34 * radius * z)) for x, y, z in puff.v]
        cloud.merge(puff)
    return cloud


def leaf_stock(v,c,f,grass):
    pts,cols,faces = [],[],[]
    for j,face in enumerate(f):
        if grass and j>=2:
            break
        if len(face)<3:
            continue
        a,b,d = (Vector(v[i]) for i in face[:3])
        if grass:
            root,tip,side = (a+b)*.5,d,(b-a)*1.35
        else:
            root,tip,side = a,d,(Vector(v[face[-1]])-b)*.52
            if len(face)==3:
                root,tip,side = (a+b)*.5,d,(b-a)*.5
        start = len(pts)
        if not pts:
            anchor = root - side * (.55 if grass else .28)
        contour = []
        for k in range(20):
            a = TAU * k / 20
            a -= .13 * math.sin(2 * a)
            t = .5 - .5 * math.cos(a)
            contour.append((math.sin(a) * (1.18 + .34 * t), t))
        for u,t in contour:
            pts.append(tuple(root.lerp(tip,t)+side*u))
            cols.append(tuple(x*(.72+.4*t) for x in c[face[0]]))
        faces.append(tuple(range(start,len(pts))) if grass or len(face)==3 else tuple(reversed(range(start,len(pts)))))
    return pts,cols,faces,anchor


def round_edges(me,width):
    bm = bmesh.new()
    bm.from_mesh(me)
    edges = [e for e in bm.edges if e.calc_face_angle(0)>.62]
    if edges:
        bmesh.ops.bevel(bm,geom=edges,offset=width,segments=3,profile=.5,affect="EDGES",clamp_overlap=True)
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.update()


def foliage_lod(me, kind, seed):
    base = arrays(me)
    if kind in ("fir", "pine"):
        far = arrays(home_v2.fir_mesh(seed, True))
    else:
        limit = 80 if kind in ("shrub", "bush") else 540 if kind == "giant" else 350
        far = arrays(lower(me, kind, limit))
    far = far[0], far[1], valid_triangles(far[0], far[2]), far[3]
    hull = unify.Hull(far[0], far[2], far[1])
    normal, push, colors = base[1].copy(), np.zeros(len(base[0])), base[3].copy()
    for i, p in enumerate(base[0]):
        normal[i], push[i], face = hull.reach(p)
        if not math.isfinite(push[i]) or not np.dot(normal[i], base[1][i]) > .1:
            normal[i], push[i] = base[1][i], 0.0
            continue
        colors[i] = far[3][far[2][face]].mean(axis=0)
    a, b, c = base[0][base[2]].transpose(1, 0, 2)
    longest = np.maximum.reduce([np.linalg.norm(e, axis=1) for e in (b - a, c - a, c - b)])
    altitude = np.linalg.norm(np.cross(b - a, c - a), axis=1) / np.maximum(longest, 1e-9)
    bound = np.full(len(push), .35)
    np.minimum.at(bound, base[2], .22 * altitude[:, None])
    np.clip(push, -bound, bound, out=push)
    return far, base + (normal, push, colors)


def main():
    os.makedirs(OUT, exist_ok=True)
    st = Stage("D")
    traveler.star = soft_star
    SOFTEN.update(altar=("smooth",),bridge=("smooth",),terrace=("smooth",),arch=("smooth",))
    island.build(st)
    pal = {k: tuple(v[:3]) for k, v in st.pal.items()}
    paint = island.ground_paint(st)
    layout = {}
    source, placed = {}, []
    for o in list(st.scene.objects):
        if o.type == "MESH":
            source[o.data.name] = o.data
            placed.append((o.data.name, o.matrix_world.copy()))
    home, isle = Solid(), Solid()
    placed = [(n, home_v2.seat(n, m)) for n, m in placed]
    parts = home_v2.build(paint)
    ship("home_ground", parts["ground"], "zone_rock_home")
    ship("home_rocks", home_v2.sectors("crag", parts["rocks"]), "zone_rock_home")
    ship("home_rocks_far", home_v2.sectors("crag", parts["rocks"].far), "zone_rock_home")
    ship("boulders", home_v2.sectors("boulder", parts["stones"]), "zone_rock_home")
    wade = lambda p, d, low: (p[0], p[1], max(p[2], low) if d(p) < 3.4 else p[2])
    home.add(([wade(p, island.water_d, -.7) for p in parts["floor"][0]], parts["floor"][1]))
    for shape in (parts["skirt"], parts["rocks"].solid(), parts["stones"].solid()):
        home.add(shape)
    source.update(home_v2.models(st))
    for kind, replacement, count in (("tree", "oak", 3), ("cherry", "sakura", 2), ("bush", "shrub", 3)):
        for index in range(count):
            source[f"{kind}_{index}"] = source[f"{replacement}_{index}"]
    for key in list(source):
        if key.startswith("pine_"):
            source[key] = home_v2.fir(int(key.split("_")[1])+11)
    grown, patches = home_v2.plants(parts["used"])
    clutter = [(n, m) for n, m in placed if n.startswith("slab") or n.split("_")[0] in NEAR and m.translation.length > 460] + grown

    (iv, jf), (sv, sf), iout = isle_terrain()
    home_water = island.water_d
    island.water_d = brook_d
    tint = [paint(Vector(p), UP) for p in iv]
    edge = [paint(Vector((p[0], p[1], 9)), UP) for p in sv]
    island.water_d = home_water
    ship("isle_ground", [obj("isle_top", ground_mesh("isle_top", (iv, jf), tint, ISLE)), obj("isle_cliff", ground_mesh("isle_cliff", (sv, sf), edge, ISLE, .25))], "zone_rock")
    isle.add(([wade(p, brook_d, -.6) for p in iv], jf), ISLE)
    isle.add((sv, sf), ISLE)

    pillars = {"zone_rock": [], "zone_rock_cool": []}
    for a, r, w, h in ((55, 14, 3.4, 9), (85, 13.5, 3.8, 12.5), (115, 14, 4.2, 15), (147, 13.5, 3.8, 11.5), (178, 14, 3.5, 9.5), (208, 14.5, 3.0, 7.5)):
        q = math.radians(a)
        pillars["zone_rock_cool"].append((21 + a % 3, False, ISLE @ trs(HILL[0] + math.cos(q) * r, HILL[1] + math.sin(q) * r, .3, a, (w, w * .85, h)), isle))
    for x, y, z, w, h in ((-205, 92, 2, 9, 34), (-262, 40, -14, 7, 28), (-322, 178, -8, 8, 40), (-425, 62, -10, 9, 44), (-300, 60, 4, 5, 20)):
        pillars["zone_rock"].append((41 + int(w) % 4, True, trs(x, y, z - h * .9, x, (w, w * .9, h)), isle))
    shapes = {}
    for kind, rows in pillars.items():
        sectors = {}
        for seed, root, m, solid in rows:
            if (seed, root) not in shapes:
                v, f, bias = rock_mesh.pillar(seed, root)
                rings = home_v2.pillar_rings(v, 20, seed, cool=kind == "zone_rock_cool")
                if root:
                    rings[0,:,:2] *= 3
                    rings[0,:,2] = -.659
                    rings[1,:,:2] *= 1.32
                    rings[1,:,2] = -.63
                v = rings.reshape(-1,3).tolist()
                shapes[seed, root] = rock_mesh.rock(f"p{seed}", v, f, pal["grass" if kind == "zone_rock" else "rock_cool"], bias), bias, rock_mesh.pillar(seed, root, 10)[:2]
            me, bias, rough = shapes[seed, root]
            at = m.translation
            sectors.setdefault((round(at.x / 70), round(at.y / 70)), []).append((me, bias, m))
            solid.add(rough, m)
        objects = []
        for i, group in enumerate(sectors.values()):
            me, _ = bake(f"pillar_{i}", [(arrays(q), m) for q, _, m in group])
            uv_by_vertex(me, "bias", [(b, .5) for _, bias, _ in group for b in bias])
            objects.append(obj(f"{kind}_{i}", me))
        ship("pillars_" + ("warm" if kind == "zone_rock" else "cool"), objects, kind)

    water = []
    for n in ("pond", "stream", "spring"):
        me = source[n]
        v = [v.co.copy() for v in me.vertices]
        if n == "stream":
            for p in v:
                reach = home_v2.radius(math.atan2(p.y, p.x)) * .985 / max(p.xy.length, 1e-6)
                if reach < 1:
                    p.x, p.y = p.x * reach, p.y * reach
        faces = [tuple(p.vertices) for p in me.polygons]
        colors = [Vector(c) for c in averaged(me)]
        if n == "pond":
            for i in range(27,33):
                for j in range(4):
                    k = i + 44 * j
                    amount = min(1, (i-27)/2, (32-i)/2)
                    colors[k] = colors[k].lerp(Vector(pal["water_mid"]),amount)
            mouth = v[28:32], colors[28:32]
            faces = [tuple(dict.fromkeys(308 if i >= 308 else i for i in face)) for face in faces]
            v, colors = v[:309], colors[:309]
        if n == "stream":
            cut = 32 * 11
            v, colors = mouth[0] + v[cut:], mouth[1] + colors[cut:]
            faces = [tuple(i-cut+4 for i in face) for face in faces if min(face) >= cut]
            for i in range(4,len(v)):
                t = island.sstep(0,8,(i-4)//11+1)
                v[i].z *= t
                colors[i] = Vector(pal["water_mid"]).lerp(colors[i],t)
            for i,(a,b) in enumerate(((0,3),(3,6),(6,10))):
                mid = (a+b)//2
                faces.append((i,mid+4,i+1))
                faces.extend((i + int(k >= mid),k+4,k+5) for k in range(a,b))
        q = painted(n + "_w", (v,faces), colors)
        uv_by_vertex(q, "flow", [(0, 0)] * len(q.vertices))
        water.append(obj(n + "_w", q))
    iedge = next(i for i, p in enumerate(BROOK) if math.hypot(*p) > isle_radius(math.atan2(p[1], p[0])))
    a, b = Vector(BROOK[iedge - 1]), Vector(BROOK[iedge])
    lip = next(a.lerp(b, k / 40) for k in range(41) if a.lerp(b, k / 40).length > isle_radius(math.atan2(*reversed(a.lerp(b, k / 40)))) - .1)
    line = [Vector(p) for p in BROOK[:iedge]] + [lip]
    line = [p.lerp(q, k / 3) for p, q in zip(line, line[1:]) for k in range(3)] + [line[-1]]

    def band(name, line, z, width):
        v, c = [], []
        for i, p in enumerate(line):
            d = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
            for k in range(7):
                q = p + Vector((-d.y, d.x)) * (k / 6 - .5) * width
                v.append(tuple(ISLE @ Vector((q.x, q.y, z))))
                c.append(pal["foam"] if k in (0, 6) else pal["water"] if k in (1, 5) else pal["water_mid"])
        f = [(j * 7 + i, j * 7 + i + 1, (j + 1) * 7 + i + 1, (j + 1) * 7 + i) for j in range(len(line) - 1) for i in range(6)]
        me = painted(name, (v, f), c)
        if sum(p.normal.z for p in me.polygons) < 0:
            me.flip_normals()
        uv_by_vertex(me, "flow", [(0, 0)] * len(me.vertices))
        return obj(name, me)

    water.append(band("brook", line, .03, 7.0))
    hill = Vector(HILL)
    water.append(band("isle_spring", [hill + OUTLET * k for k in (-5, -2, 1, 4, 7, 9.5, 11)], 6.46, 4.2))
    ship("water", water, "zone_water")
    falls = []
    for n in ("fall_pond",):
        me = source[n]
        assert len(me.vertices) == 13 * 21, (n, len(me.vertices))
        q = painted(n + "_w", ([v.co - Vector((0, 6.2 * ((i // 21) / 12) ** 2, 0)) for i, v in enumerate(me.vertices)], [tuple(p.vertices) for p in me.polygons]), [tuple(c) for c in averaged(me)])
        uv_by_vertex(q, "flow", [((i % 21) / 20, 1 - (i // 21) / 12) for i in range(len(q.vertices))])
        falls.append(obj(n + "_w", q))
    ea = math.atan2(-99, -33)
    brink = Vector((math.cos(ea), math.sin(ea)))
    falls.append(waterfall("fall_home", brink * (home_v2.radius(ea) + 1.6), brink, 8.4, .07, -78, 10, pal, Matrix.Identity(4)))
    rim = hill + OUTLET * 11.6
    falls.append(waterfall("fall_hill", rim, OUTLET, 4.2, 6.48, -.1, 2.2, pal, ISLE))
    falls.append(waterfall("fall_isle", lip * .995, lip - line[-4], 6.6, .05, -46, 4.5, pal, ISLE))
    ship("falls", falls, "zone_fall")

    foam = [(source[n], m) for n, m in placed if n.startswith("foam")]
    drop = hill + OUTLET * 14.6
    for _ in range(12):
        foam.append((source["foam_0"], ISLE @ trs(drop.x + rnd.uniform(-1.9, 1.9), drop.y + rnd.uniform(-1.9, 1.9), .05, rnd.random() * 6, rnd.uniform(.35, .75))))
    me, _ = bake("foam", [(arrays(q), m) for q, m in foam])
    ship("foam", [obj("foam", me)], "zone_cloud")

    for n in ("arch", "arch_rune", "altar", "altar_rune", "bridge", "terrace_stairs"):
        m = next(q for k, q in placed if k == n)
        if n in ("arch", "altar"):
            home.mesh(source[n], m)
        me = source[n].copy()
        me.transform(m)
        if not n.endswith("_rune"):
            round_edges(me,.07 if n=="bridge" else .15)
        else:
            me.shade_smooth()
        export(n, me, True)
    arch_m, altar_m, bridge_m = (next(q for k, q in placed if k == n) for n in ("arch", "altar", "bridge"))
    for q in range(4):
        home.add(ramp((0, -13.8, -.35), (0, -9.3, 1.17), 4.2), altar_m @ trs(0, 0, 0, rz=q * math.pi / 2 + .4))
    curve = [((k / 16 - .5) * 13.6, 1.75 * math.sin(math.pi * k / 16) + .19) for k in range(17)]
    for (x0, z0), (x1, z1) in zip(curve, curve[1:]):
        home.add(ramp((x0, 0, z0), (x1, 0, z1), 3.4, .3), bridge_m)
        for sy in (-1.7, 1.7):
            home.add(ramp((x0, sy, z0 + 1.05), (x1, sy, z1 + 1.05), .16, 1.1), bridge_m)
    d = Vector((island.ALTAR[0] + 6 - island.TERR[0], island.ALTAR[1] + 8 - island.TERR[1])).normalized()
    foot = lambda c, d, r, z: (c[0] + d.x * r, c[1] + d.y * r, z)
    home.add(ramp(foot(island.TERR, d, 45.5, 1.57), foot(island.TERR, d, 11.0, 13.2), 3.4))
    flight = stairs(MOUND, MOUND_DIR, 24.5, 8.2, 1.7, 7.1, 20)
    me = st.mesh("isle_stairs", flight, st.material("stone", wash=.7), vary=.07).copy()
    me.transform(ISLE)
    round_edges(me,.145)
    export("isle_stairs", me, True)
    isle.add(ramp(foot(MOUND, MOUND_DIR, 26.5, 1.2), foot(MOUND, MOUND_DIR, 7.7, 7.41), 3.2), ISLE)

    lamps = [m for n, m in placed if n == "lantern"]
    side = Vector((-MOUND_DIR.y, MOUND_DIR.x))
    for r in (25, 13.5):
        for s in (-2.6, 2.6):
            q = Vector(MOUND) + MOUND_DIR * r + side * s
            lamps.append(ISLE @ trs(q.x, q.y, isle_height(q.x, q.y) - .05, 0, 1.15))
    for n, up in (("lantern", 0), ("lantern_glow", 1.45)):
        flat = arrays(source[n])
        me, _ = bake(n + "s", [(flat, m @ trs(0, 0, up)) for m in lamps])
        export(n + "s", me, True)
    for m in lamps:
        (home if m.translation.x > -200 else isle).add((block(.7, .7, 2.2, "stone").v, block(.7, .7, 2.2, "stone").f), m)

    source["giant_0"] = st.mesh("giant_0", giant_tree(st), st.material("foliage", wash=.5), vary=.08)
    local, taken = [], [(MOUND, 5.5), (HILL, 4)]

    def free(x, y, pad):
        if math.hypot(x, y) > isle_radius(math.atan2(y, x)) - 2.2 - pad or brook_d((x, y)) < 1.8 + pad:
            return False
        if math.hypot(x - HILL[0], y - HILL[1]) < 18.5 + pad:
            return False
        w = Vector((x - MOUND[0], y - MOUND[1]))
        if 0 < w.dot(MOUND_DIR) < 28 and abs(w.dot(side)) < 3 + pad:
            return False
        r = tier_r(MOUND, x, y)
        return not any(abs(r - rad) < .9 + pad * .3 for rad, _ in MOUND_STEPS)

    def plant(kinds, count, lo, hi, gap, pad):
        got = tries = 0
        while got < count and tries < count * 60:
            tries += 1
            x, y = rnd.uniform(-58, 58), rnd.uniform(-52, 52)
            if not free(x, y, pad) or any(math.hypot(x - q[0], y - q[1]) < gap + e for q, e in taken):
                continue
            taken.append(((x, y), gap * .4))
            local.append((rnd.choice(kinds), trs(x, y, isle_height(x, y) - .12, rnd.random() * 6, rnd.uniform(lo, hi))))
            got += 1

    local.append(("giant_0", trs(*MOUND, isle_height(*MOUND) - .1)))
    plant(["tree_0", "tree_1", "tree_2"], 14, 1.35, 2.0, 5.5, 1.2)
    plant(["bush_0", "bush_1", "bush_2"], 30, .8, 1.6, 1.6, .5)
    plant(["stone_0", "stone_2", "stone_4"], 16, .5, 1.5, 1.6, .3)
    for i, p in enumerate(BROOK):
        for s in (-1, 1):
            q = Vector(p) + Vector((s * rnd.uniform(2.6, 3.9), rnd.uniform(-1, 1)))
            if math.hypot(*q) < isle_radius(math.atan2(q.y, q.x)) - 2 and 0 < brook_d(tuple(q)) < 1.6 and rnd.random() < .8:
                local.append((f"stone_{rnd.randrange(5)}", trs(q.x, q.y, isle_height(q.x, q.y), rnd.random() * 6, rnd.uniform(.45, 1.1))))
    walk = [(MOUND[0] + MOUND_DIR.x * 26, MOUND[1] + MOUND_DIR.y * 26), (10, -24), (13, -34)]
    for p, q in zip(walk, walk[1:]):
        p, q = Vector(p), Vector(q)
        for k in range(int((q - p).length / 1.2)):
            s = p.lerp(q, (k + .5) * 1.2 / (q - p).length)
            for w in (-.65, .65):
                x, y = s.x + w + rnd.uniform(-.2, .2), s.y + rnd.uniform(-.2, .2)
                local.append((f"slab_{rnd.randrange(5)}", trs(x, y, isle_height(x, y) + .02, rnd.random() * 6, rnd.uniform(.85, 1.1))))
    clutter += [(n, ISLE @ m) for n, m in local]

    near = {}
    for n in {n for n, _ in clutter}:
        kind = n.split("_")[0]
        near[n] = source[n] if kind in ("fir", "pine") else lower(source[n], kind, NEAR[kind])
    far = {}
    for n, me in near.items():
        detail = lower(source[n], "stone", 240) if n.startswith("stone_") else me
        kind = n.split("_")[0]
        if kind in ("fir", "pine", "oak", "sakura", "giant", "tree", "cherry", "bush", "shrub"):
            seed = int(n.split("_")[1]) + (11 if kind == "pine" else 3) if kind in ("pine", "fir") else 0
            whole, near[n] = foliage_lod(detail, kind, seed)
        else:
            whole, near[n] = unify.model(source[n], detail, kind, arrays, lower)
        far[n] = whole or arrays(lower(me, "stone", FAR[n.split("_")[0]]))
        print("UNIFY", n, "near", len(near[n][2]), "far", len(far[n][2]), "push", near[n][5].min().round(2), near[n][5].max().round(2))
    cells = {}
    for n, m in clutter:
        at, kind = m.translation, n.split("_")[0]
        cells.setdefault((math.floor(at.x / CELL), math.floor(at.y / CELL)), []).append((n, m))
        solid = home if at.x > -200 else isle
        if kind in TRUNK and at.length < 460:
            r, h = TRUNK[kind]
            ring = ring_solid([(r, -.3), (r * .85, h)], 8, "trunk")
            solid.add((ring.v, ring.f), m)
        elif kind == "stone" and m.to_scale().x > .8:
            v, _, t, _ = far[n]
            solid.add((v.tolist(), t.tolist()), m)
    groups = {"near": [], "far": []}
    for i, key in enumerate(sorted(cells)):
        for lod, table in (("near", near), ("far", far)):
            rows = [(table[n], m) for n, m in cells[key]]
            me = unify.bake(f"{lod}_{i}", rows, bake) if lod == "near" else bake(f"{lod}_{i}", rows)[0]
            groups[lod].append(obj(f"{lod}_{i}", me))
    ship("clutter_near", groups["near"], "zone_morph")
    ship("clutter_far", groups["far"], "zone_plain")

    me = source["far_isle"]
    m = next(q for k, q in placed if k == "far_isle")
    v = [tuple(m @ p.co) for p in me.vertices]
    q = ground_mesh("far_isle", (v, [tuple(p.vertices) for p in me.polygons]), [pal["grass"]] * len(v), Matrix.Identity(4))
    ship("far_isle", [obj("far_isle", q)], "zone_rock")

    turf = {}

    density = random.Random(918)

    def tile(v, c, f, at):
        g = turf.setdefault((math.floor(at[0] / GRASS_CELL), math.floor(at[1] / GRASS_CELL)), ([], [], []))
        if density.random() > .162 and g[0]:
            return
        b = len(g[0])
        g[0].extend(v); g[1].extend(c); g[2].extend(tuple(i + b for i in q) for q in f)

    stock = {}
    for n, chunk in (("grass_tufts", 4), ("wild_flowers", 6)):
        me = source[n]
        data = me.color_attributes["Col"].data
        stock[n] = []
        for s in range(0, len(me.polygons) - chunk + 1, chunk):
            v, c, f = [], [], []
            for k in range(s, s + chunk):
                p = me.polygons[k]
                f.append(tuple(range(len(v), len(v) + len(p.loop_indices))))
                for li in p.loop_indices:
                    v.append(tuple(me.vertices[me.loops[li].vertex_index].co))
                    c.append(tuple(data[li].color[:3]))
            x, y = (sum(p[k] for p in v) / len(v) for k in (0, 1))
            if len(stock[n]) < 400 and math.hypot(x - island.COURT[0], y - island.COURT[1]) > 32:
                z = island.height(x, y)
                stock[n].append(leaf_stock([(p[0] - x, p[1] - y, p[2] - z) for p in v], c, f, n=="grass_tufts"))
    home_v2.turf(stock, patches, tile)
    for _ in range(5200):
        x, y = rnd.uniform(-58, 58), rnd.uniform(-52, 52)
        if island.nz(x, y, .16, 3) < -.14 or not free(x, y, -.6):
            continue
        n = "wild_flowers" if rnd.random() < .3 and island.nz(x, y, .22, 8) > 0 else "grass_tufts"
        v, c, f, anchor = rnd.choice(stock[n])
        z = isle_height(x, y)
        v = [tuple(ISLE @ Vector((p[0] + x, p[1] + y, p[2] + z))) for p in v]
        tile(v, c, f, ISLE @ (Vector((x, y, z)) + anchor))
    ship("turf", [obj(f"turf_{i}", painted(f"turf_{i}", (v, f), c, [UP] * len(v))) for i, (v, c, f) in enumerate(turf.values())], "zone_foliage")

    cr = random.Random(12)
    puffs = [arrays(st.mesh(f"puff_{k}", soft_cloud(k+30), st.material("cloud", wash=.010, soft=True), smooth=True)) for k in range(3)]
    sky = {}

    def puff(x, y, z, rad):
        sky.setdefault(int((math.atan2(y, x) + math.pi) / TAU * 12) % 12, []).append((cr.choice(puffs), trs(x, y, z, cr.random() * 6, rad)))

    for k in range(150):
        a, d = k * 2.399963, 90 + 860 * math.sqrt((k + .5) / 150)
        puff(math.cos(a) * d, math.sin(a) * d, -128 + min(24, d * .04) + cr.uniform(-10, 8), cr.uniform(38, 58) * (1 + d / 900))
    for x, y, z, size, cnt, tall in ((200, 700, -90, 95, 18, 210), (-330, 560, -90, 95, 16, 170), (-760, 170, -90, 95, 16, 140), (560, 200, -90, 95, 14, 120), (-560, -380, -90, 95, 14, 110), (300, -640, -90, 95, 12, 100)):
        for _ in range(cnt):
            a, r, up = cr.random() * TAU, size * math.sqrt(cr.random()), cr.random() ** 1.4
            puff(x + math.cos(a) * r * (1 - .6 * up), y + math.sin(a) * r * (1 - .6 * up) * .8, z + up * tall, size * cr.uniform(.26, .46) * (1.05 - .45 * up))
    ship("clouds", [obj(f"cloud_s{k}", bake(f"cloud_s{k}", g)[0]) for k, g in sorted(sky.items())], "zone_cloud")

    for name,solid in (("solid_home",home),("solid_isle",isle)):
        if not os.path.exists(os.path.join(OUT,name+".glb")):
            solid.save(name)
    put = lambda p: [round(k, 4) for k in (YUP @ Vector(p))]
    pad = (12, -30)
    layout = {"spawn": put(altar_m @ Vector((3.2, -5.2, 1.7))), "look": put((*island.FALL, 8)), "isle_center": put(ISLE.translation), "isle_landing": put(ISLE @ Vector((*pad, isle_height(*pad)))),
              "arch": put(arch_m.translation), "altar": put(altar_m.translation), "terrace": put((*island.TERR, home_v2.height(*island.TERR)))}
    layout["fishing_spots"] = [
        {"center":[-15.449,0,-7.912],"radius":1.15,"habitat":"pond"},
        {"center":[-11.35,.03,19.5],"radius":1.05,"habitat":"stream"},
        {"center":[-382.536,18.46,-93.563],"radius":1.45,"habitat":"spring"}]
    with open(os.path.join(OUT, "layout.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(layout, fh, indent=1)
    for n in sorted(report):
        print("PART", n, report[n])
    print("COUNT", len(clutter), "CELLS", len(cells), "TURF", len(turf), "LAYOUT", layout)


if __name__ == "__main__":
    main()
