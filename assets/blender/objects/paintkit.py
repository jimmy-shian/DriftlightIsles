import math
import os
import random

import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "build", "objects", "sample"))
TAU = math.tau
UP = Vector((0, 0, 1))


def lin(h):
    h = h.lstrip("#")
    return Vector([(lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4)(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)])


def mix(a, b, t):
    return a + (b - a) * max(0.0, min(1.0, t))


def step(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def smooth(v, f):
    n = [Vector() for _ in v]
    for q in f:
        a, b, c = (Vector(v[q[k]]) for k in (0, 1, 2))
        k = (b - a).cross(c - a)
        for i in q:
            n[i] += k
    return n


class Mesh:
    def __init__(self, name, limit=800):
        self.name, self.limit = name, limit
        self.v, self.f, self.n, self.c, self.uv, self.m, self.mats = [], [], [], [], [], [], []

    def add(self, v, f, n, c, uv, mat):
        b = len(self.v)
        self.v += [tuple(p) for p in v]
        self.f += [tuple(i + b for i in q) for q in f]
        self.n += [tuple(Vector(p).normalized()) for p in (n or smooth(v, f))]
        self.c += [(*q[:3], q[3] if len(q) > 3 else 1.0) for q in (c if isinstance(c, list) else [c] * len(v))]
        self.uv += uv or [(0, 0)] * len(v)
        if mat not in self.mats:
            self.mats.append(mat)
        self.m += [self.mats.index(mat)] * len(f)

    def fit(self, size):
        for j, want in enumerate(size):
            if want is None:
                continue
            low, high = min(p[j] for p in self.v), max(p[j] for p in self.v)
            base = low if j == 2 else (low + high) / 2
            k = want / (high - low)
            self.v = [tuple((q - base) * k if i == j else q for i, q in enumerate(p)) for p in self.v]

    def tris(self):
        return sum(len(q) - 2 for q in self.f)

    def rows(self, turn=None):
        turn = turn or Matrix.Identity(4)
        flat = turn.to_3x3().inverted().transposed()
        size = turn.to_scale().x
        out = {}
        for q, m in zip(self.f, self.m):
            kind = self.mats[m]
            group, layer, flag = LAYERS[kind]
            g = out.setdefault(group, ([], [], [], [], [], [], {}))
            for i in q:
                if (i, m) in g[6]:
                    continue
                g[6][i, m] = len(g[0])
                g[0].append(tuple(turn @ Vector(self.v[i])))
                g[1].append(tuple((flat @ Vector(self.n[i])).normalized()))
                g[2].append(self.c[i])
                uv = self.uv[i]
                g[3].append(fold(flat @ uv) if isinstance(uv, Vector) else (uv[0] * size, uv[1] * size) if group == "zone_plant" else uv)
                g[4].append((layer + .5, 1 - flag))
            g[5].append(tuple(g[6][i, m] for i in q))
        return out

    def save(self, out=OUT):
        objects = build(self.name, [self.rows()])
        ship(self.name, [objects], out)
        low, high = [min(p[k] for p in self.v) for k in range(3)], [max(p[k] for p in self.v) for k in range(3)]
        print("OBJECT", self.name, self.tris(), "OVER" if self.tris() > self.limit else "ok", [round(q, 3) for q in low], [round(q, 3) for q in high], flush=True)


LAYERS = {"zone_wood": ("zone_craft", 0, 1), "zone_stone": ("zone_craft", 1, 1), "zone_thatch": ("zone_craft", 2, 1), "zone_herb": ("zone_herb", 7, 0), "zone_glow": ("zone_glow", 7, 0),
          "zone_bark": ("zone_plant", 3, 3), "zone_leaf": ("zone_plant", 4, 1), "zone_blossom": ("zone_plant", 5, 1), "zone_needle": ("zone_plant", 6, 3), "zone_solid": ("zone_herb", 7, 0),
          "zone_tuft_leaf": ("zone_plant", 4, 0), "zone_tuft_blossom": ("zone_plant", 5, 0), "zone_tuft_needle": ("zone_plant", 6, 2)}
ORDER = ["zone_craft", "zone_plant", "zone_herb", "zone_glow"]


def fold(d):
    q = Vector((d.x, d.z, -d.y))
    k = max(1e-9, abs(q.x) + abs(q.y) + abs(q.z))
    a, b = q.x / k, q.y / k
    if q.z < 0:
        a, b = (1 - abs(b)) * (1 if a >= 0 else -1), (1 - abs(a)) * (1 if b >= 0 else -1)
    return a * .5 + .5, 1 - (b * .5 + .5)


def build(name, parts):
    kinds = [k for k in ORDER if any(k in part for part in parts)]
    v, n, c, uv, extra, f, mat = [], [], [], [], [], [], []
    for part in parts:
        for kind, (pv, pn, pc, pu, pl, pf, _) in part.items():
            b = len(v)
            v += pv
            n += pn
            c += pc
            uv += pu
            extra += pl
            f += [tuple(i + b for i in q) for q in pf]
            mat += [kinds.index(kind)] * len(pf)
    me = bpy.data.meshes.new(name)
    me.from_pydata(v, [], f)
    for kind in kinds:
        me.materials.append(bpy.data.materials.get(kind) or bpy.data.materials.new(kind))
    me.polygons.foreach_set("material_index", mat)
    me.shade_smooth()
    at = [0] * len(me.loops)
    me.loops.foreach_get("vertex_index", at)
    me.uv_layers.new(name="ink").data.foreach_set("uv", [q for i in at for q in uv[i]])
    me.uv_layers.new(name="uni").data.foreach_set("uv", [q for i in at for q in extra[i]])
    col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
    col.foreach_set("color", [max(0.0, min(1.0, q)) for i in at for q in c[i]])
    me.color_attributes.active_color = me.color_attributes["Col"]
    me.normals_split_custom_set_from_vertices(n)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def ship(name, objects, out):
    for q in bpy.context.selected_objects:
        q.select_set(False)
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    os.makedirs(out, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT")


SECTION = [(-1, -.5), (-.5, -1), (.5, -1), (1, -.5), (1, .5), (.5, 1), (-.5, 1), (-1, .5)]


def bar(m, a, b, wide, tall, color, mat="zone_wood", up=UP, cuts=3, sag=0.0, seed=0, wobble=.0, ends=None, chamfer=None, grain=.6, bow=None, soft=.25, lite=False):
    r = random.Random(seed)
    a, b, up = Vector(a), Vector(b), Vector(up)
    d = (b - a).normalized()
    if abs(d.dot(up)) > .95:
        up = Vector((0, 1, 0))
    u = d.cross(up).normalized()
    w = u.cross(d)
    long = (b - a).length
    chamfer = min(wide, tall) * .28 if chamfer is None else chamfer
    x0, y0 = wide / 2, tall / 2
    shape = [(-x0, -y0 + chamfer), (-x0 + chamfer, -y0), (x0 - chamfer, -y0), (x0, -y0 + chamfer), (x0, y0 - chamfer), (x0 - chamfer, y0), (-x0 + chamfer, y0), (-x0, y0 - chamfer)]
    inset = chamfer * .8
    stops = [0.0] + [inset + (long - 2 * inset) * i / (cuts - 1) for i in range(cuts)] + [long]
    if lite:
        stops = [0.0, long]
    v, c, uv, f = [], [], [], []
    su, sv = r.random() * 3, r.random() * 3
    around = [0.0]
    for i in range(8):
        p, q = Vector(shape[i]), Vector(shape[(i + 1) % 8])
        around.append(around[-1] + (q - p).length)
    for j, s in enumerate(stops):
        tip = not lite and j in (0, len(stops) - 1)
        t = s / long
        k = 1 if not tip else 1 - chamfer / max(wide, tall) * 1.1
        dx, dy = (0, 0) if tip or not wobble else (r.uniform(-1, 1) * wobble, r.uniform(-1, 1) * wobble)
        for i in range(9):
            x, y = shape[i % 8]
            p = a + d * s + u * (x * k + dx) + w * (y * k + dy + (bow(t) if bow else 0) - sag * math.sin(math.pi * t))
            if ends and (j < 2 or j > len(stops) - 3):
                p = ends(p, j < 2, tip)
            v.append(p)
            shade = 1 - soft * (y < 0) - .10 * tip + .10 * (y > 0) * (i in (4, 7))
            c.append(tuple(color * shade))
            uv.append((s * grain + su, around[i] * grain + sv))
    for j in range(len(stops) - 1):
        f += [(j * 9 + 9 + i, j * 9 + 10 + i, j * 9 + i + 1, j * 9 + i) for i in range(8)]
    n = smooth(v, f)
    for j in range(len(stops)):
        n[j * 9] = n[j * 9 + 8] = n[j * 9] + n[j * 9 + 8]
    last = (len(stops) - 1) * 9
    f += [tuple(range(8)), tuple(reversed(range(last, last + 8)))]
    m.add(v, f, n, c, uv, mat)


def tube(m, path, sides, color, mat="zone_wood", grain=.6, cap=True, rough=.0, seed=0, turns=None, axis=None):
    v, f, uv, c = [], [], [], []
    far, r = 0.0, random.Random(seed)
    big = max(q for _, q, *_ in path)
    turns = turns or max(1, round(TAU * big * grain * 1.4))
    for j, (p, rad, *tint) in enumerate(path):
        p = Vector(p)
        a, b = Vector(path[max(0, j - 1)][0]), Vector(path[min(len(path) - 1, j + 1)][0])
        d = Vector(axis) if axis else (b - a).normalized()
        u = d.cross(Vector((.02, 1, .01)) if abs(d.y) < .9 else Vector((1, 0, 0))).normalized()
        w = d.cross(u)
        far += (p - Vector(path[j - 1][0])).length + abs(rad - path[j - 1][1]) * .7 if j else 0
        for i in range(sides + 1):
            t = TAU * i / sides
            k = rad * (1 + rough * math.sin(t * 3 + j * 1.9 + seed))
            v.append(p + (u * math.cos(t) + w * math.sin(t)) * k)
            uv.append((far * grain, i / sides * turns * .5))
            c.append(tuple(tint[0] if tint else color))
    n = sides + 1
    for j in range(len(path) - 1):
        f += [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for i in range(sides)]
    normal = smooth(v, f)
    for j in range(len(path)):
        normal[j * n] = normal[j * n + sides] = normal[j * n] + normal[j * n + sides]
    if cap:
        f += [tuple(reversed(range(sides))), tuple(range((len(path) - 1) * n, (len(path) - 1) * n + sides))]
    m.add(v, f, normal, c, uv, mat)


def leaf(m, root, way, side, long, wide, low, high, droop=.3, loose=0.0, mat="zone_herb", fold=.18):
    root, way, side = Vector(root), Vector(way).normalized(), Vector(side).normalized()
    up = side.cross(way).normalized()
    v, c = [], []
    rows = ((0, .10), (.30, .84), (.62, 1.0), (.86, .56), (1, 0))
    for t, k in rows:
        p = root + way * long * t - UP * droop * long * t * t
        tint = mix(low, high, t)
        if k == 0:
            v.append(p)
            c.append((*high, 1 - loose))
            continue
        for s in (-1, 0, 1):
            v.append(p + side * s * k * wide + up * abs(s) * fold * wide * k)
            c.append((*(tint * (.80 if s == 0 else 1.04)), 1 - loose * t))
    f = []
    for j in range(3):
        for s in (0, 1):
            f.append((j * 3 + s, j * 3 + s + 1, j * 3 + s + 4, j * 3 + s + 3))
    f += [(9, 10, 12), (10, 11, 12)]
    m.add(v, f, None, c, None, mat)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
