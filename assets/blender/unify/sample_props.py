import math
import os
import random

import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "build", "unify", "sample"))
TAU = math.tau


class Mesh:
    def __init__(self, name):
        self.name, self.v, self.f, self.n, self.c, self.uv, self.m, self.mats = name, [], [], [], [], [], [], []

    def add(self, v, f, n, c, uv, mat):
        b = len(self.v)
        self.v += [tuple(p) for p in v]
        self.f += [tuple(i + b for i in q) for q in f]
        self.n += [tuple(Vector(p).normalized()) for p in n]
        self.c += c
        self.uv += uv
        if mat not in self.mats:
            self.mats.append(mat)
        self.m += [self.mats.index(mat)] * len(f)

    def save(self):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.v, [], self.f)
        for mat in self.mats:
            me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        layer = me.uv_layers.new(name="UVMap").data
        for poly, m in zip(me.polygons, self.m):
            poly.material_index = m
            poly.use_smooth = True
            for i in poly.loop_indices:
                layer[i].uv = self.uv[me.loops[i].vertex_index]
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT").data
        for i, c in enumerate(self.c):
            col[i].color = c
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.normals_split_custom_set_from_vertices(self.n)
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        for q in bpy.context.selected_objects:
            q.select_set(False)
        o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, self.name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                                  export_vertex_color="ACTIVE", export_animations=False)
        me.calc_loop_triangles()
        print("SAMPLE", self.name, len(me.loop_triangles), flush=True)


def smooth(v, f):
    n = [Vector() for _ in v]
    for q in f:
        a, b, c = (Vector(v[q[k]]) for k in (0, 1, 2))
        k = (b - a).cross(c - a)
        for i in q:
            n[i] += k
    return n


def limb(mesh, path, sides, mat, shade=(.35, .75), roots=0, wind=1.0):
    v, f, uv, c = [], [], [], []
    far = 0.0
    for j, (p, r) in enumerate(path):
        p = Vector(p)
        a, b = Vector(path[max(0, j - 1)][0]), Vector(path[min(len(path) - 1, j + 1)][0])
        d = (b - a).normalized()
        u = d.cross(Vector((.2, 1, .1))).normalized()
        w = d.cross(u)
        far += (p - a).length if j else 0
        for i in range(sides + 1):
            t = TAU * i / sides
            grow = 1 + (.55 * max(0, math.cos(t * roots + .6)) ** 1.5 * max(0, 1 - j / 2.0) if roots else 0) + .06 * math.sin(t * 3 + j * 1.7)
            v.append(p + (u * math.cos(t) + w * math.sin(t)) * r * grow)
            uv.append((i / sides * max(1, round(r * 3)), far * .42))
            k = shade[0] + (shade[1] - shade[0]) * (.5 + .5 * math.sin(t * 2 + j))
            c.append((k, 0, 0, wind))
    n = sides + 1
    for j in range(len(path) - 1):
        for i in range(sides):
            f.append((j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i))
    normal = smooth(v, f)
    for j in range(len(path)):
        normal[j * n] = normal[j * n + sides] = normal[j * n] + normal[j * n + sides]
    mesh.add(v, f, normal, c, uv, mat)


def fold(d):
    q = Vector((d.x, d.z, -d.y))
    k = abs(q.x) + abs(q.y) + abs(q.z)
    a, b = q.x / k, q.y / k
    if q.z < 0:
        a, b = (1 - abs(b)) * (1 if a >= 0 else -1), (1 - abs(a)) * (1 if b >= 0 else -1)
    return a * .5 + .5, 1 - (b * .5 + .5)


def ball(rows, cols):
    v = [Vector((0, 0, -1))]
    for j in range(1, rows):
        a = math.pi * j / rows
        for i in range(cols):
            t = TAU * (i + .5 * (j % 2)) / cols
            v.append(Vector((math.sin(a) * math.cos(t), math.sin(a) * math.sin(t), -math.cos(a))))
    v.append(Vector((0, 0, 1)))
    f = [(0, 1 + (i + 1) % cols, 1 + i) for i in range(cols)]
    for j in range(rows - 2):
        for i in range(cols):
            a, b = 1 + j * cols + i, 1 + j * cols + (i + 1) % cols
            c, d = a + cols, b + cols
            if j % 2:
                f += [(a, b, c), (b, d, c)]
            else:
                f += [(a, b, d), (a, d, c)]
    k = 1 + (rows - 2) * cols
    f += [(k + i, k + (i + 1) % cols, len(v) - 1) for i in range(cols)]
    return v, f


def crown(mesh, lobes, seed, leaves):
    r = random.Random(seed)
    middle = sum((Vector(p) * q for p, q, *_ in lobes), Vector()) / sum(q for _, q, *_ in lobes)
    low, high = min(p[2] - q for p, q, *_ in lobes), max(p[2] + q for p, q, *_ in lobes)

    def buried(p, skip):
        return max((1 - (p - Vector(at)).length / size for k, (at, size, *_) in enumerate(lobes) if k != skip), default=-1)

    def tone(p, d, skip):
        k = .30 + .34 * (d.z * .5 + .5) + .30 * (p.z - low) / (high - low)
        near = max(0.0, 1 + min(0, buried(p, skip)) * 4)
        return max(0, min(1, k - .30 * near * max(0, .7 - d.z)))

    for k, (at, size, rows, cols) in enumerate(lobes):
        at = Vector(at)
        dirs, f = ball(rows, cols)
        v = []
        for d in dirs:
            bump = noise.noise(d * 2.1 + Vector((seed * 3.1, k * 5.7, 1.3)))
            puff = abs(noise.noise(d * 3.3 + Vector((k * 2.3, seed, 4.1))))
            v.append(at + Vector((d.x, d.y, d.z * (.86 if d.z > 0 else .66))) * size * (1 + .16 * bump + .16 * puff))
        n = [d * .7 + (p - middle).normalized() * .5 for d, p in zip(dirs, v)]
        keep = [q for q in f if min(buried(v[i], k) for i in q) < .10]
        used = sorted({i for q in keep for i in q})
        order = {i: j for j, i in enumerate(used)}
        mesh.add([v[i] for i in used], [tuple(order[i] for i in q) for q in keep], [n[i] for i in used],
                 [(tone(v[i], dirs[i], k), 0, 0, .55) for i in used], [fold(dirs[i]) for i in used], "zone_leaf")
    total = sum(q * q for _, q, *_ in lobes)
    for k, (at, size, *_) in enumerate(lobes):
        at = Vector(at)
        for _ in range(round(leaves * size * size / total)):
            for _ in range(20):
                d = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(-.05, .8))).normalized()
                p = at + Vector((d.x, d.y, d.z * (.86 if d.z > 0 else .66))) * size * 1.03
                if buried(p, k) < 0 and d.z > -.75:
                    break
            down = (Vector((0, 0, -1)) + Vector((r.uniform(-.7, .7), r.uniform(-.7, .7), 0)))
            down = (down - d * down.dot(d))
            down = (down.normalized() * .86 + d * .5).normalized()
            side = d.cross(down).normalized()
            s = size * r.uniform(.24, .34) if size < 2 else size * r.uniform(.17, .24)
            tip = [(-.92, .10), (-.84, .52), (-.48, .66), (-.05, .92), (.42, .68), (.86, .50), (.92, .08)]
            v = [p - d * .05 * size - down * s * .35] + [p + side * x * s + down * y * s * .8 + d * .03 for x, y in tip]
            f = [(0, i, i + 1) for i in range(1, 7)]
            base = tone(p, d, k)
            c = [(base - .05, 0, 0, .5)] + [(min(1, base + (.12 if i in (1, 3, 5) else .04)), 0, 0, .35) for i in range(7)]
            n = [d * .7 + (p - middle).normalized() * .5] * 8
            mesh.add(v, f, n, c, [fold(d)] * 8, "zone_tuft")


def tree(name, seed, turn=1.0):
    m = Mesh(name)
    limb(m, [((0, 0, -.35), .86), ((.04, 0, .15), .64), ((.30, .02, .95), .46), ((.12, .05, 1.9), .39), ((-.20, 0, 2.9), .37), ((-.08, 0, 4.0), .29), ((.15, 0, 5.3), .17)], 10, "zone_bark", roots=5)
    limb(m, [((-.14, 0, 2.55), .27), ((-.8, .1, 3.45), .20), ((-1.7, .2, 4.5), .11), ((-2.3, .3, 5.3), .07)], 6, "zone_bark", (.25, .6))
    limb(m, [((-.1, 0, 2.3), .27), ((.75, -.2, 3.0), .20), ((1.6, -.35, 3.75), .11), ((2.4, -.4, 4.5), .07)], 6, "zone_bark", (.25, .6))
    limb(m, [((-.05, .05, 3.4), .14), ((.1, .9, 4.4), .10), ((-.2, 1.7, 5.3), .06)], 5, "zone_bark", (.25, .5))
    crown(m, [((.1, .1, 7.0), 2.45, 9, 15), ((-2.65, .2, 5.75), 1.62, 7, 11), ((2.75, -.35, 5.15), 1.50, 7, 11), ((.75, -1.95, 5.75), 1.45, 7, 10), ((-.5, 2.1, 5.9), 1.6, 6, 10), ((-1.45, -1.45, 6.4), 1.35, 6, 9), ((2.0, .9, 6.45), 1.4, 6, 9)], seed, 80)
    m.save()


def blade(m, r, at, lean, tall, wide, tone, steps=3):
    a = r.random() * TAU
    out = Vector((math.cos(a), math.sin(a), 0))
    side = Vector((-out.y, out.x, 0))
    v, c, n = [], [], []
    for j in range(steps + 1):
        t = j / steps
        p = Vector(at) + out * lean * t * t + Vector((0, 0, tall * (t - .34 * t * t)))
        k = wide * (1 - t ** 1.6) * (.75 + .5 * math.sin(math.pi * min(1, t * 1.3)))
        tint = (max(0, min(1, tone + .62 * t)), 0, 0, 1 - .8 * t * t)
        for s in ((-1, 1) if j < steps else (0,)):
            v.append(p + side * s * k)
            c.append(tint)
            n.append(Vector((0, 0, 1)) + out * .5 + side * s * .3)
    f = []
    for j in range(steps - 1):
        f += [(j * 2, j * 2 + 1, j * 2 + 3, j * 2 + 2)]
    f.append(((steps - 1) * 2, (steps - 1) * 2 + 1, steps * 2))
    m.add(v, f, n, c, [(0, 0)] * len(v), "zone_blade")


def flower(m, r, at, tall, kind, size=.052):
    lean = Vector((r.uniform(-.06, .06), r.uniform(-.06, .06), 0))
    top = Vector(at) + lean + Vector((0, 0, tall))
    side = Vector((.006, 0, 0))
    m.add([Vector(at) - side, Vector(at) + side, top], [(0, 1, 2)], [Vector((0, 0, 1))] * 3, [(.2, 0, 0, 1), (.2, 0, 0, 1), (.5, 0, 0, .3)], [(0, 0)] * 3, "zone_blade")
    face = (Vector((r.uniform(-.6, .6), r.uniform(-.6, .6), 1))).normalized()
    u = face.orthogonal().normalized()
    w = face.cross(u)
    spin = r.random() * TAU
    for i in range(5):
        a = spin + TAU * i / 5
        d, e = u * math.cos(a) + w * math.sin(a), u * -math.sin(a) + w * math.cos(a)
        v = [top, top + (d * .55 + e * .40) * size + face * .008, top + d * size + face * .014, top + (d * .55 - e * .40) * size + face * .008]
        m.add(v, [(0, 1, 2, 3)], [face] * 4, [(.35, kind, 0, .3), (.8, kind, 0, .3), (1, kind, 0, .3), (.8, kind, 0, .3)], [(0, 0)] * 4, "zone_petal")
    v = [top + face * .022] + [top + (u * math.cos(TAU * i / 4) + w * math.sin(TAU * i / 4)) * size * .26 + face * .01 for i in range(4)]
    m.add(v, [(0, 1 + i, 1 + (i + 1) % 4) for i in range(4)], [face] * 5, [(.6, .8, 0, .3)] * 5, [(0, 0)] * 5, "zone_petal")


def grass(name, seed, blades, flowers, spread=.17):
    r = random.Random(seed)
    m = Mesh(name)
    for _ in range(blades):
        a, d = r.random() * TAU, spread * math.sqrt(r.random())
        blade(m, r, (math.cos(a) * d, math.sin(a) * d, -.02), r.uniform(.12, .36), r.uniform(.18, .46), r.uniform(.010, .016), r.uniform(.05, .3))
    for k in range(flowers):
        a = r.random() * TAU
        flower(m, r, (math.cos(a) * spread * .7, math.sin(a) * spread * .7, 0), r.uniform(.28, .42), (0, 0, .4)[k % 3])
    m.save()


def plank(m, points, z0, z1, axis, tone, shift, wobble=0.0, edge=.018):
    k = len(points)
    v, f, uv, c = [], [], [], []
    mid = sum((Vector((p[0], p[1], 0)) for p in points), Vector()) / k
    rings = [(z0, edge), (z0 + edge, 0), (z1 - edge, 0), (z1, edge)]
    for z, inset in rings:
        for x, y in points:
            p = Vector((x, y, 0))
            p = p + (mid - p).normalized() * inset
            v.append((p.x, p.y, z))
            uv.append(((p.x if axis == 0 else p.y) * .55 + shift, (p.y if axis == 0 else p.x) * .55 + z * .55 + shift * 1.7))
            c.append((tone - (.22 if z < z1 - .001 else 0) + (.10 if inset and z == z1 else 0), 0, 0, 1))
    for j in range(3):
        f += [(j * k + i, j * k + (i + 1) % k, (j + 1) * k + (i + 1) % k, (j + 1) * k + i) for i in range(k)]
    f += [tuple(reversed(range(k))), tuple(range(3 * k, 4 * k))]
    m.add(v, f, smooth(v, f), c, uv, "zone_wood")


def beam(m, a, b, w0, w1, tone, shift, up=(0, 0, 1)):
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = d.cross(Vector(up) if abs(d.dot(Vector(up))) < .95 else Vector((0, 1, 0))).normalized()
    w = u.cross(d)
    v, uv, c, f = [], [], [], []
    far = (b - a).length
    shape = [(-1, -.55), (-.55, -1), (.55, -1), (1, -.55), (1, .55), (.55, 1), (-.55, 1), (-1, .55)]
    for t, s in ((0, .80), (.05, 1), (.95, 1), (1, .80)):
        p, size = a + (b - a) * t, (w0 + (w1 - w0) * t) * s / 2
        for i, (x, y) in enumerate(shape):
            v.append(p + u * x * size + w * y * size)
            uv.append((far * t * .6 + shift, i / 8 * .5 + shift))
            c.append((tone + .12 * (y > 0) - .10 * (t < .1), 0, 0, 1))
    for j in range(3):
        f += [(j * 8 + 8 + i, j * 8 + 8 + (i + 1) % 8, j * 8 + (i + 1) % 8, j * 8 + i) for i in range(8)]
    f += [tuple(range(8)), tuple(reversed(range(24, 32)))]
    m.add(v, f, smooth(v, f), c, uv, "zone_wood")


def table():
    r = random.Random(4)
    m = Mesh("table")
    cuts = [-.52, -.27, -.02, .25, .52]
    for k, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
        gap = .004
        y0, y1 = max(y0 + gap, -.499), min(y1 - gap, .499)
        side = lambda y: math.sqrt(max(0, .25 - y * y))
        steps = [y0 + (y1 - y0) * i / 4 for i in range(5)]
        right = [(side(y) + r.uniform(-.013, .010), y) for y in steps]
        left = [(-side(y) + r.uniform(-.010, .013), y) for y in reversed(steps)]
        rise = r.uniform(-.004, .004)
        plank(m, right + left, .640 + rise, .700 + rise, 0, .62 + (.10, -.06, .06, -.02)[k], k * .37)
    beam(m, (-.36, -.13, .615), (.36, -.13, .615), .055, .055, .35, .2)
    beam(m, (-.36, .13, .615), (.36, .13, .615), .055, .055, .35, .5)
    for k, (x, y) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        beam(m, (x * .345, y * .285, 0), (x * .245, y * .195, .635), .060, .078, .52, k * .31)
    beam(m, (.315, .258, .20), (-.315, -.258, .20), .040, .040, .42, .1)
    beam(m, (-.315, .258, .212), (.315, -.258, .212), .040, .040, .42, .7)
    m.save()


bpy.ops.wm.read_factory_settings(use_empty=True)
os.makedirs(OUT, exist_ok=True)
tree("tree", 5)
grass("grass_a", 1, 28, 0, .24)
grass("grass_b", 2, 30, 3, .26)
grass("grass_c", 3, 16, 1, .16)
table()
