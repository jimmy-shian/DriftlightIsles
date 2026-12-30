import math
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

TAU = math.tau
UP = Vector((0, 0, 1))


def lin(h):
    h = h.lstrip("#")
    return Vector([(lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4)(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)])


def mix(a, b, t):
    return a + (b - a) * max(0.0, min(1.0, t))


def around(a, tilt=0.0):
    return Vector((math.cos(a) * math.cos(tilt), math.sin(a) * math.cos(tilt), math.sin(tilt)))


def frame(n):
    n = n.normalized()
    s = n.cross(UP if abs(n.z) < .95 else Vector((1, 0, 0))).normalized()
    return s, n.cross(s).normalized(), n


class Plant:
    def __init__(self, name, sway=.3, stiff=0.0):
        self.name, self.sway, self.stiff = name, sway, stiff
        self.v, self.f, self.c, self.g, self.puffs = [], [], [], [], []

    def add(self, v, f, c, glow=0.0):
        b = len(self.v)
        self.v += [Vector(p) for p in v]
        self.f += [tuple(i + b for i in q) for q in f]
        self.c += list(c) if isinstance(c, list) else [c] * len(v)
        self.g += list(glow) if isinstance(glow, list) else [glow] * len(v)

    def blade(self, path, width, low, high, fold=0.0, edge=None, blunt=.0):
        n = len(path)
        v, c, f, rows = [], [], [], []
        for j, p in enumerate(path):
            t = j / (n - 1)
            d = (path[min(j + 1, n - 1)] - path[max(j - 1, 0)]).normalized()
            s = d.cross(UP)
            s = s.normalized() if s.length > .05 else Vector((1, 0, 0))
            w = width(t) if callable(width) else width * (1 - t) ** .7 * (.55 + .9 * min(1, t * 3)) if t < 1 else 0
            tint = mix(low, high, t)
            if t == 1 and blunt:
                rows.append([len(v), len(v) + 1])
                v += [p - s * blunt, p + s * blunt]
                c += [edge if edge is not None else tint] * 2
                continue
            if t == 1:
                rows.append([len(v)])
                v.append(p)
                c.append(edge if edge is not None else tint)
                continue
            row = [len(v)]
            v.append(p - s * w)
            c.append(mix(tint, edge, .75) if edge is not None else tint)
            if fold:
                row.append(len(v))
                v.append(p - s.cross(d) * w * fold)
                c.append(tint * .94)
            row.append(len(v))
            v.append(p + s * w)
            c.append(mix(tint, edge, .75) if edge is not None else tint)
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            if len(a) == 3 and len(b) == 2:
                f += [(a[0], a[1], b[0]), (a[1], b[1], b[0]), (a[1], a[2], b[1])]
            elif len(b) == 1:
                f += [(a[i], a[i + 1], b[0]) for i in range(len(a) - 1)]
            else:
                f += [(a[i], a[i + 1], b[i + 1], b[i]) for i in range(len(a) - 1)]
        self.add(v, f, c)

    def tube(self, path, radius, low, high, n=4, cap=False, glow=0.0):
        v, c, f = [], [], []
        m = len(path)
        for j, p in enumerate(path):
            t = j / (m - 1)
            r = radius(t) if callable(radius) else radius
            s, u, _ = frame(path[min(j + 1, m - 1)] - path[max(j - 1, 0)])
            for i in range(n):
                a = TAU * i / n
                v.append(p + (s * math.cos(a) + u * math.sin(a)) * r)
                c.append(mix(low, high, t))
        for j in range(m - 1):
            f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
        if cap:
            f.append(tuple(range((m - 1) * n, m * n)))
        self.add(v, f, c, glow)

    def lathe(self, at, rows, n, axis=UP, wave=0.0):
        s, u, w = frame(axis)
        v, c, f, g = [], [], [], []
        for r, z, tint, glow in rows:
            for i in range(n):
                a = TAU * i / n
                k = r * (1 + wave * math.sin(a * 3 + z * 9))
                v.append(at + (s * math.cos(a) + u * math.sin(a)) * k + w * z)
                c.append(tint)
                g.append(glow)
        for j in range(len(rows) - 1):
            f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
        f.append(tuple(range((len(rows) - 1) * n, len(rows) * n)))
        self.add(v, f, c, g)

    def bloom(self, at, face, size, petal, heart, count=5, turn=0.0, cup=.18, rich=True, glow=(0.0, 0.0), back=None):
        s, u, n = frame(face)
        pale = petal * .84
        for k in range(count):
            a = turn + TAU * k / count
            d = s * math.cos(a) + u * math.sin(a)
            q = n.cross(d)
            half = size * math.sin(math.pi / count) * .82

            def put(r, w, lift):
                return at + d * size * r + q * half * w + n * size * lift

            if rich:
                v = [put(.10, 0, .02), put(.52, -.86, cup * .5), put(.80, -.80, cup * .85), put(.97, -.36, cup), put(.97, .36, cup), put(.80, .80, cup * .85), put(.52, .86, cup * .5), put(.55, 0, cup * .5 - .06)]
                f = [(i, (i + 1) % 7, 7) for i in range(7)]
                c = [mix(petal, heart, .3)] + [petal] * 6 + [pale]
                g = [glow[1] * .6] + [glow[0]] * 7
            else:
                v = [put(.08, 0, 0), put(.62, -.92, cup * .8), put(.97, -.42, cup), put(.97, .42, cup), put(.62, .92, cup * .8)]
                f = [(0, 1, 2), (0, 2, 3), (0, 3, 4)]
                c = [mix(petal, heart, .35)] + [petal] * 4
                g = [glow[0]] * 5
            self.add(v, f, c, g)
        r = size * (.25 if rich else .27)
        ring = 6 if rich else 5
        v = [at + (s * math.cos(TAU * i / ring) + u * math.sin(TAU * i / ring)) * r + n * size * .03 for i in range(ring)] + [at + n * r * .85]
        self.add(v, [(i, (i + 1) % ring, ring) for i in range(ring)], [heart * .9] * ring + [heart], glow[1])
        if back is not None:
            v = [at - n * size * .13] + [at + (s * math.cos(turn + TAU * (i + .5) / count) + u * math.sin(turn + TAU * (i + .5) / count)) * size * .3 for i in range(count)]
            self.add(v, [(0, 1 + (i + 1) % count, 1 + i) for i in range(count)], back)

    def cloud(self, at, size, low, high, level=2, seed=0, flat=.55):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1)
        r = random.Random(seed)
        lumps = [around(r.random() * TAU, r.uniform(-.2, 1.2)) for _ in range(9)]
        v, c = [], []
        for p in bm.verts:
            d = p.co.normalized()
            k = .80 + .27 * max(max(0, d.dot(q) - .62) / .38 for q in lumps) ** .8
            z = d.z * k
            v.append(at + Vector((d.x * k * size[0], d.y * k * size[1], (z if z > 0 else z * flat) * size[2])))
            c.append(mix(low, high, .5 + .62 * z))
        bm.verts.index_update()
        f = [tuple(q.index for q in p.verts) for p in bm.faces]
        bm.free()
        self.add(v, f, c)

    def puff(self, start, at, axis, hold):
        self.puffs.append((start, len(self.v), at, axis.normalized(), hold))

    def soften(self, me):
        normals = [Vector(q.vector) for q in me.vertex_normals]
        for a, b, at, axis, hold in self.puffs:
            for i in range(a, b):
                d = self.v[i] - at
                d -= axis * d.dot(axis) * hold
                normals[i] = d.normalized().lerp(normals[i], .15).normalized()
        me.normals_split_custom_set_from_vertices(normals)

    def tris(self):
        return sum(len(q) - 2 for q in self.f)

    def ship(self, out):
        import os
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(p) for p in self.v], [], self.f)
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
        uv = me.uv_layers.new(name="glow").data
        for lp in me.loops:
            i = lp.vertex_index
            loose = max(0.0, min(.95, (max(0.0, self.v[i].z - self.stiff)) * self.sway))
            col[lp.index].color = (*[max(0.0, min(1.0, q)) for q in self.c[i]], 1 - loose)
            uv[lp.index].uv = (self.g[i], 0)
        me.color_attributes.active_color = me.color_attributes["Col"]
        me.shade_smooth()
        if self.puffs:
            self.soften(me)
        me.materials.append(bpy.data.materials.get("zone_flora") or bpy.data.materials.new("zone_flora"))
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        for q in bpy.context.selected_objects:
            q.select_set(False)
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, self.name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT")
        bpy.data.objects.remove(o)
        return self.tris(), max(p.z for p in self.v), max(math.hypot(p.x, p.y) for p in self.v)


STEM, LEAF, LEAF_LOW, LEAF_TIP = lin("#8DB860"), lin("#86B45C"), lin("#5C8A4C"), lin("#B2CE74")
CREAM, GOLD = lin("#FFFAEC"), lin("#F4C85E")


def arc(root, a, reach, rise, droop, n=4):
    d = around(a)
    return [root + d * reach * t + UP * (rise * math.sin(min(1, t * 1.05) * math.pi * .5) - droop * t ** 3) for t in (i / (n - 1) for i in range(n))]


def bent(root, tip, belly, n=4):
    mid = root.lerp(tip, .5) + belly
    return [root * (1 - t) ** 2 + mid * 2 * t * (1 - t) + tip * t * t for t in (i / (n - 1) for i in range(n))]


def starbloom():
    p = Plant("starbloom", .55, .06)
    r = random.Random(3)
    for a, out, z, size, face in ((1.9, .06, .80, .185, -1.2), (3.6, .27, .58, .155, -2.2), (5.9, .27, .50, .15, -.5)):
        root = around(a) * .035
        tip = around(a) * out + UP * z
        look = around(face, .5)
        path = bent(root, tip - look * size * .13, around(a) * -.03 + UP * .05, 4)
        p.tube(path, lambda t: .02 - .006 * t, LEAF_LOW, STEM, 4)
        p.bloom(tip, look, size, CREAM, GOLD, 5, r.random(), .16, True, (.55, 1.0), STEM * .9)
    for i in range(6):
        a = TAU * i / 6 + r.uniform(-.25, .25)
        long = r.uniform(.27, .36)
        path = arc(around(a) * .03, a, long, r.uniform(.20, .30), r.uniform(.06, .14), 5)
        p.blade(path, lambda t: .062 * math.sin(math.pi * min(1, t * .86 + .1)) + .006, LEAF_LOW, LEAF_TIP, .35, None, .012)
    return p


def meadow():
    p = Plant("meadow", .7, .04)
    r = random.Random(8)
    tones = [CREAM, lin("#CFC6EC"), lin("#F8DE8E"), CREAM, lin("#CFC6EC"), CREAM, lin("#F8DE8E"), lin("#CFC6EC")]
    for i, tone in enumerate(tones):
        a = TAU * i / 8 * 1.38 + r.uniform(-.3, .3)
        out = .07 + .30 * ((i * .37) % 1)
        tip = around(a) * out + UP * r.uniform(.34, .60)
        look = (around(a + r.uniform(-.8, .8), .62)).normalized()
        path = bent(around(a) * out * .3, tip - look * .01, UP * .05, 3)
        p.blade([*path[:2], path[2]], .011, LEAF_LOW, STEM)
        p.bloom(tip, look, r.uniform(.082, .105), tone, GOLD if tone is not tones[2] else lin("#E9A84A"), 5, r.random() * 2, .14, False)
    for i in range(10):
        a = TAU * i / 10 + r.uniform(-.2, .2)
        path = arc(around(a) * r.uniform(.02, .14), a, r.uniform(.14, .30), r.uniform(.26, .42), r.uniform(.03, .15), 3)
        p.blade(path, .034, LEAF_LOW, LEAF_TIP)
    return p


def fern():
    p = Plant("fern", .42, .05)
    r = random.Random(5)
    low, high, tip = lin("#5F9155"), lin("#93BE6C"), lin("#BBD58A")
    rows = [(.2, .30, .92), (1.35, .50, .70), (2.5, .46, .74), (3.7, .60, .50), (4.75, .52, .66), (5.65, .60, .46), (.75, .62, .28)]
    for k, (a, reach, rise) in enumerate(rows):
        path = arc(around(a) * .03, a, reach, rise, .18 + .12 * (rise < .6), 8)
        p.blade([path[0], path[3], path[7]], .013, low, high)
        for j in range(2, 8):
            t = j / 7
            d = (path[min(j + 1, 7)] - path[j - 1]).normalized()
            s = d.cross(UP).normalized()
            long = .185 * math.sin(math.pi * (1 - t) ** .75 * .86 + .22) + .012
            tint = mix(mix(low, high, t * 1.3), tip, max(0, t - .5) * 1.3)
            for w in (-1, 1):
                q = path[j] + (s * w + d * .42).normalized() * long - UP * long * .24
                m = path[j].lerp(q, .62)
                p.add([path[j] - d * .012, m - d * .050 * (1.15 - .5 * t), q, m + d * .050 * (1.15 - .5 * t)], [(0, 1, 2), (0, 2, 3)], [tint * .9, tint, mix(tint, tip, .5), tint])
        p.add([path[7], path[7] - d * .05 + s * .045, path[7] + d * .05, path[7] - d * .05 - s * .045], [(0, 1, 2), (0, 2, 3)], tip)
    for a, h, size in ((.9, .46, .062),):
        out = around(a)
        path = [out * .05, out * .09 + UP * h * .6, out * .10 + UP * h]
        path += [out * .10 + UP * h + out * (size - math.cos(q) * size * k) + UP * math.sin(q) * size * k for q, k in ((1.2, 1.0), (2.4, .95), (3.7, .8), (5.0, .55), (6.4, .3))]
        p.tube(path, lambda t: .019 - .008 * t, high, tip, 3, True)
    return p


def reed():
    p = Plant("reed", .22, .08)
    r = random.Random(12)
    husk, dark = lin("#DDB98F"), lin("#C49C74")
    for a, out, h in ((.5, .10, 1.72), (2.4, .34, 1.42), (4.1, .30, 1.26), (5.6, .40, 1.02)):
        tip = around(a) * out + UP * h
        path = bent(around(a) * .06, tip, UP * .1, 3)
        p.tube(path, .014, LEAF_LOW, STEM, 3)
        ax = (path[-1] - path[-2]).normalized()
        k = .8 + .25 * h / 1.7
        p.lathe(tip - ax * .02, [(.024, -.01, dark, 0), (.060 * k, .035, dark, 0), (.064 * k, .16 * k, husk, 0), (.056 * k, .29 * k, husk * 1.05, 0), (.012, .335 * k, dark, 0), (.005, .43 * k, dark, 0)], 5, ax)
    for i in range(10):
        a = TAU * i / 10 + r.uniform(-.25, .25)
        tall = i % 2
        path = arc(around(a) * .05, a, r.uniform(.2, .34) if tall else r.uniform(.42, .56), r.uniform(.95, 1.2) if tall else r.uniform(.6, .8), .04 if tall else r.uniform(.28, .4), 4)
        p.blade(path, .036, lin("#6C9962"), lin("#B7CF86"), 0, None, .012)
    return p


def lily():
    p = Plant("lily", 0)
    green, rim = lin("#7FA862"), lin("#A8C47A")
    for x, y, rad, turn in ((0, 0, .46, .4), (.66, .30, .30, 2.6)):
        n = 13
        v = [Vector((x, y, .02))]
        c = [green * .88]
        for i in range(n):
            a = turn + .22 + (TAU - .44) * i / (n - 1)
            v += [Vector((x + math.cos(a) * rad * .8, y + math.sin(a) * rad * .8, .022)), Vector((x + math.cos(a) * rad, y + math.sin(a) * rad, .045))]
            c += [mix(green, rim, .35), rim]
        f = [(0, 1 + 2 * i, 3 + 2 * i) for i in range(n - 1)] + [(1 + 2 * i, 2 + 2 * i, 4 + 2 * i, 3 + 2 * i) for i in range(n - 1)]
        p.add(v, f, c)
    blush, pale = lin("#F2B9C2"), lin("#FFF0EA")
    at = Vector((.05, .02, .05))
    for count, size, lift, tall, turn in ((8, .27, .22, .06, 0), (7, .22, .75, .13, .4), (5, .14, 1.15, .15, .2)):
        for k in range(count):
            d = around(turn + TAU * k / count)
            s = Vector((-d.y, d.x, 0))
            tip = at + d * size * math.cos(lift) + UP * (size * math.sin(lift) + .03)
            mid = at + d * size * .55 * math.cos(lift * .7) + UP * (size * .42 * math.sin(lift) + .012)
            w = size * .30
            p.add([at, mid - s * w, tip, mid + s * w, mid - UP * .02 + d * .01], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], [blush * .95, pale, mix(pale, blush, .55), pale, mix(pale, blush, .3)])
    p.lathe(at + UP * .03, [(.05, 0, GOLD * .9, 0), (.055, .05, GOLD, 0), (.02, .075, GOLD, 0)], 6)
    return p


def plume():
    p = Plant("plume", .42, .08)
    r = random.Random(21)
    pearl, gold, mauve = lin("#FFF7E2"), lin("#F9E2A8"), lin("#F2E8DA")
    for a, out, h, size in ((1.0, .06, .78, 1.0), (2.8, .24, .62, .88), (4.9, .25, .52, .8)):
        tip = around(a) * out + UP * h
        path = bent(around(a) * .04, tip, UP * .08, 3)
        p.blade(path, .014, LEAF_LOW, STEM)
        ax = (tip - path[-2]).normalized()
        long = .60 * size
        s, u, _ = frame(ax)
        b = len(p.v)
        p.lathe(tip, [(.012, -.03, mauve, .1), (.056 * size, long * .16, mauve, .2), (.070 * size, long * .42, pearl, .4), (.050 * size, long * .76, gold, .8), (.020 * size, long * .95, gold, 1)], 5, ax)
        for j, (z, tone) in enumerate(((.04, mauve), (.29, pearl), (.52, mix(pearl, gold, .4)))):
            count = 4
            for k in range(count):
                q = TAU * (k + .5 * (j % 2)) / count + a
                d = s * math.cos(q) + u * math.sin(q)
                e = ax.cross(d)
                root = tip + ax * long * z + d * .035 * size
                end = root + d * .062 * size + ax * long * .24
                m = root.lerp(end, .55) + d * .012 * size
                p.add([root - e * .030 * size, root + e * .030 * size, m + e * .042 * size, end + e * .014 * size, end - e * .014 * size, m - e * .042 * size], [(0, 1, 2, 5), (5, 2, 3, 4)], [tone, tone, mix(tone, pearl, .5), mix(tone, gold, .5), mix(tone, gold, .5), mix(tone, pearl, .5)], .3 + .2 * j)
        p.puff(b, tip + ax * long * .3, ax, .75)
    for i in range(7):
        a = TAU * i / 7 + r.uniform(-.25, .25)
        path = arc(around(a) * .03, a, r.uniform(.26, .42), r.uniform(.34, .52), r.uniform(.10, .22), 3)
        p.blade(path, .032, lin("#7BA36A"), lin("#C0D08E"), 0, None, .010)
    return p


def shroom():
    p = Plant("shroom", .12, .1)
    r = random.Random(4)
    ivory, shade, amber, honey, light = lin("#F6E9CC"), lin("#D8C3A0"), lin("#E8A348"), lin("#F6C468"), lin("#FFE09A")
    for a, out, h, size in ((0, 0, .50, .20), (2.4, .20, .29, .125), (5.2, .19, .25, .105)):
        root = around(a) * out * .75
        top = around(a) * out + UP * h
        ax = (top - root).normalized()
        long = (top - root).length
        n = 9 if size > .15 else 7
        p.lathe(root - UP * .02, [(size * .30, 0, shade, 0), (size * .19, long * .6, ivory, .08), (size * .30, long * .74, ivory, .12), (size * .16, long * 1.02, ivory, .3)], 5, ax)
        p.lathe(top, [(size * .20, .0, light, 1), (size * .96, -size * .10, light, .8), (size * .96, size * .20, amber, .5), (size * .62, size * .52, honey, .7), (size * .22, size * .65, light, .85)], n, ax)
    for i in range(5):
        a = TAU * i / 5 + r.uniform(-.3, .3)
        p.blade(arc(around(a) * .12, a, .10, r.uniform(.10, .17), .02, 3), .017, lin("#6F955C"), LEAF_TIP)
    return p


def crystal():
    p = Plant("crystal", 0)
    deep, teal, gold = lin("#A9B9DC"), lin("#A8DCDF"), lin("#FBEDC4")
    for a, out, h, size, lean in ((.6, .10, 1.36, .20, .10), (2.9, .20, 1.0, .175, .20), (4.4, .40, .55, .115, .62), (5.6, .38, .62, .12, .55), (1.7, .40, .42, .09, .6)):
        ax = (UP + around(a) * lean).normalized()
        root = around(a) * out * .9 + UP * .08
        rows = [(size * .90, 0, deep, .1), (size, h * .34, mix(deep, teal, .85), .25), (size * 1.02, h * .62, mix(teal, gold, .5), .45), (size * .99, h - size * 1.12, gold, .6), (size * .84, h - size * .84, gold * 1.05, .7), (size * .40, h - size * .24, gold, .9), (size * .11, h, gold, .95)]
        b = len(p.v)
        p.lathe(root, rows, 6, ax)
        for q in range(b, len(p.v)):
            p.c[q] = p.c[q] * (1.05 if (q - b) % 2 else .93)
    grey, warm = lin("#A79E94"), lin("#C4BBAE")
    for k, (a, out, size) in enumerate(((.3, .36, .32), (2.4, .35, .32), (4.4, .37, .33))):
        p.cloud(around(a) * out + UP * .03, (size, size * .85, size * .62), grey, warm, 2, 30 + k, .8)
    moss, fresh = lin("#6F955C"), lin("#A3C26C")
    for k, (a, out, size) in enumerate(((1.3, .30, .21), (3.4, .32, .22), (5.4, .31, .21))):
        p.cloud(around(a) * out * 1.05 + UP * .20, (size * 1.15, size, size * .5), moss, fresh, 2, 50 + k, .6)
    return p


def frost():
    p = Plant("frost", .25, .1)
    r = random.Random(9)
    deep, teal, rime = lin("#6FA096"), lin("#A9D0C6"), lin("#EDF7F6")
    for ring, (count, reach, rise, droop, wide) in enumerate(((5, .42, .24, .12, .125), (5, .27, .48, .04, .12), (3, .13, .30, 0, .085))):
        for k in range(count):
            a = TAU * (k + ring * .5) / count + r.uniform(-.14, .14)
            path = arc(around(a) * .03, a, reach * r.uniform(.9, 1.08), rise * r.uniform(.85, 1.12), droop, 6)
            p.blade(path, lambda t: wide * (.24, .56, .90, 1.0, .74, 0)[int(t * 5 + .5)], deep, teal, .20, rime, wide * .22)
    p.lathe(UP * .13, [(.035, 0, lin("#E9A94C"), .5), (.066, .08, lin("#EFB65C"), .75), (.062, .15, lin("#F5CB7C"), .85), (.036, .225, lin("#FBE0A4"), 1), (.009, .275, lin("#FFF3D2"), 1)], 6)
    return p


def bamboo():
    p = Plant("bamboo", .11, .9)
    r = random.Random(17)
    jade, light, joint = lin("#6E9E50"), lin("#A6C96C"), lin("#D5D89A")
    low, high = lin("#7FA45C"), lin("#BBD07C")
    stalks = ((.3, .34, 5.2, .10, 1.10), (1.7, .55, 4.4, .16, .92), (3.0, .62, 3.9, .20, .84), (4.2, .45, 4.7, .13, .90), (5.4, .60, 3.5, .22, .74))
    for i, (a, out, h, lean, size) in enumerate(stalks):
        root = around(a) * out - UP * .1
        top = root + around(a) * lean * h + UP * h
        n = 4
        path, radii, tint = [], [], []
        for j in range(n + 1):
            q = j / n
            w = .098 * size * (1 - .32 * q)
            at = bent(root, top, around(a) * -.34, 21)[int(q * 20)]
            for off, k, c in ((-.03, 1.14, joint), (.035, 1.0, jade)):
                if j == 0 and off < 0 or j == n and off > 0:
                    continue
                path.append(at + UP * off)
                radii.append(w * k)
                tint.append(c)
        b = len(p.v)
        p.tube(path, .1, jade, light, 5)
        for j in range(len(path)):
            for k in range(5):
                q = p.v[b + j * 5 + k]
                p.v[b + j * 5 + k] = path[j] + (q - path[j]) * (radii[j] / .1)
                p.c[b + j * 5 + k] = tint[j]
        b = len(p.v)
        for k, (q, d, z, w) in enumerate(((0, 0, .16, .78), (a + .7, .54, -.04, .62), (a + 3.7, .52, -.02, .60))):
            p.cloud(top + around(q) * d * size + UP * z * size, (w * size, w * size, w * .95 * size), low, high, 2, 70 + i * 5 + k, .8)
        p.puff(b, top - UP * .25 * size, UP, 0)
        side = a + (1.9 if i % 2 else -1.7)
        knee = path[len(path) * 3 // 5]
        hand = knee + around(side) * .62 + UP * .42
        if i in (0, 2, 3):
            p.tube([knee, hand], .022, jade, light, 3)
            for k, (d, w) in enumerate(((-.14, .34), (.20, .28))):
                p.cloud(hand + around(side + 1.2) * d + UP * .08, (w, w, w * .9), low, high, 2, 90 + i * 3 + k, .8)
        knee = path[len(path) * 2 // 5]
        for k in range(3):
            q = side + 2.4 + (k - 1) * .7
            p.blade(arc(knee, q, .46, .16, .10, 4), lambda t: .062 * math.sin(math.pi * min(1, .08 + t * .84)), jade, high, .2)
    for i in range(10):
        a = TAU * i / 10
        p.blade(arc(around(a) * r.uniform(.4, .8), a, .2, r.uniform(.24, .4), .05, 3), .035, LEAF_LOW, LEAF_TIP)
    return p


BUILD = {q.__name__: q for q in (starbloom, meadow, fern, bamboo, reed, lily, plume, shroom, crystal, frost)}
