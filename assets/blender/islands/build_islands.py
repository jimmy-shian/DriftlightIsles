import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "arch_zone_v01"))
sys.path.insert(0, os.path.join(HERE, "..", "world_m1"))
if "--" not in sys.argv:
    sys.argv += ["--", "D"]
from build_zone import ROOT, rock_mesh
from kit import PALETTES, linear, ico, trs
import home_v2
import bmesh
import bpy
from mathutils import Matrix, Vector, noise

OUT = os.path.join(ROOT, "game", "assets", "models", "islands")
TAU = 2 * math.pi


def col(h):
    return Vector(linear(h)[:3])


PAL = {k: col(v) for k, v in PALETTES["D"].items()}
GRASS = col("#93B466")
GRASS_DARK = col("#7C9E58")
GRASS_PALE = col("#B5C77E")
SAND = col("#DECBA2")
MUD = col("#9C8C6E")
DEEP = col("#6F8F86")
SNOW = col("#F1F4F3")
SNOW_SHADE = col("#D5E0E6")
ICE = col("#BFDDE4")
ROCK = col("#C4A584")
ROCK_DARK = col("#9C826A")
GREY = col("#A49C96")
GREY_DARK = col("#857D79")


def mix(a, b, t):
    return a.lerp(b, max(0.0, min(1.0, t)))


def sstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def nz(x, y, f, k=0.0):
    return noise.noise(Vector((x * f, y * f, k)))


class Soup:
    def __init__(self):
        self.v, self.f, self.c, self.u = [], [], [], []

    def add(self, v, f, c, u=None, m=None):
        b = len(self.v)
        self.v += [tuple(m @ Vector(p)) if m else tuple(p) for p in v]
        self.f += [tuple(i + b for i in q) for q in f]
        self.c += list(c) if isinstance(c, list) else [c] * len(v)
        if u is None:
            u = (0.5, 0.5)
        self.u += list(u) if isinstance(u, list) else [u] * len(v)
        return self

    def merge(self, other, m=None):
        return self.add(other.v, other.f, list(other.c), list(other.u), m)

    def tris(self):
        return sum(len(q) - 2 for q in self.f)

    def ship(self, name, kind):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        data = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
        uv = me.uv_layers.new(name="flow" if kind in ("zone_water", "zone_fall") else "bias").data
        for lp in me.loops:
            c = self.c[lp.vertex_index]
            data[lp.index].color = (c[0], c[1], c[2], 1)
            uv[lp.index].uv = self.u[lp.vertex_index]
        me.shade_smooth()
        o = bpy.data.objects.new(name, me)
        rock_mesh.ship(name, [o], kind, OUT)
        bpy.data.objects.remove(o)
        return self.tris()


def outward(v, f):
    bm = bmesh.new()
    verts = [bm.verts.new(p) for p in v]
    for q in f:
        bm.faces.new([verts[i] for i in q])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    out = [tuple(x.index for x in face.verts) for face in bm.faces]
    bm.free()
    return out


def blob(seed, color, rx, ry, rz, lump=0.16, level=3, top=None):
    s = ico(level, "leaf", lump, seed, (rx, ry, rz), 1.7)
    colors = []
    for p in s.v:
        t = max(0.0, min(1.0, p[2] / max(rz, 1e-3) * 0.5 + 0.5))
        c = color * (0.84 + 0.26 * t)
        if top is not None:
            c = mix(c, top, sstep(0.55, 0.8, t))
        colors.append(c)
    return Soup().add(s.v, s.f, colors)


def lathe(rows, sides, wave=0.0, phase=0.0, seed=0):
    r = random.Random(seed)
    v, f, c = [], [], []
    for rad, z, tint in rows:
        for i in range(sides):
            a = phase + TAU * i / sides
            k = 1 + wave * math.sin(a * 4 + phase * 3) + wave * r.uniform(-0.6, 0.6)
            v.append((math.cos(a) * rad * k, math.sin(a) * rad * k, z))
            c.append(tint)
    for j in range(len(rows) - 1):
        for i in range(sides):
            n = (i + 1) % sides
            f.append((j * sides + i, j * sides + n, (j + 1) * sides + n, (j + 1) * sides + i))
    f.append(tuple(reversed(range(sides))))
    f.append(tuple(range((len(rows) - 1) * sides, len(rows) * sides)))
    return Soup().add(v, f, c)


def fir(seed, low, mid, high, sides=11):
    bark = col("#7A5A45")
    s = lathe([(0.3, -0.3, bark), (0.2, 1.3, bark)], 3 if sides < 8 else 8)
    for v, f, shades in home_v2.needle_layers(seed, sides, sides < 8):
        s.add(v, f, [(low, mid, high)[i] for i in shades])
    return s


def tree(seed, shades, spread=1.6):
    pal = {"leaf": shades[0], "leaf_dark": shades[1], "leaf_light": shades[2], "trunk": col("#8A5F43")}
    r = random.Random(seed)
    bark = pal["trunk"]
    s = lathe([(0.48, -0.3, bark), (0.36, 0.4, bark), (0.26, 1.7, bark), (0.18, 3.0, bark)], 9)
    s.v = [(x + .20 * math.sin(z * 2), y + .07 * math.sin(z), z) for x, y, z in s.v]
    crowns = [(0, 0, 4.0, 1.6)]
    for k in range(5):
        a = TAU * k / 5 + r.uniform(-0.3, 0.3)
        d = spread * r.uniform(0.8, 1.05)
        crowns.append((math.cos(a) * d, math.sin(a) * d, r.uniform(2.9, 3.7), r.uniform(0.95, 1.3)))
    for k, (x, y, z, rad) in enumerate(crowns):
        if k:
            branch = lathe([(.16, 1.72, bark), (.12, 2.52, bark), (.07, z, bark)], 4)
            bends = (0, .55, .93)
            branch.v = [(u + x * bends[i // 4], v + y * bends[i // 4], h) for i, (u, v, h) in enumerate(branch.v)]
            s.merge(branch)
        tuft = blob(seed * 7 + k, shades[k % 3], rad, rad, rad * .82, .14, 2)
        tuft.v = home_v2.leaf_cloud(tuft.v, seed + k)
        s.merge(tuft, Matrix.Translation((x, y, z)))
    return s


def distant_tree(color, radius, height):
    s = lathe([(.31, -.3, ROCK_DARK), (.17, height, ROCK_DARK)], 5)
    for k in range(4):
        a = k * TAU / 3
        d = radius * .53 if k else 0
        r = radius * (.62 if k else .74)
        tuft = blob(2 + k, color, r, r, r * .72, .12, 1)
        s.merge(tuft, Matrix.Translation((d * math.cos(a), d * math.sin(a), height + (.72 if not k else .1 * k))))
    return s


def willow(seed):
    r = random.Random(seed)
    leaf = col("#A9C47C")
    s = tree(seed, [leaf, col("#93B06A"), col("#BFD08E")], 1.8)
    for i in range(16):
        a = TAU * i / 16 + r.uniform(-0.15, 0.15)
        d = r.uniform(2.1, 2.8)
        long = r.uniform(1.0, 2.0)
        rows = [(0.06, 3.5 - long, leaf * 0.92), (0.24, 3.6 - long * 0.7, leaf), (0.32, 3.3, leaf * 1.04), (0.14, 3.75, leaf * 1.06)]
        strand = lathe(rows, 7)
        strand.v = [(x + math.cos(a) * (d - .56 * (z - 2.8)), y + math.sin(a) * (d - .56 * (z - 2.8)), z)
                    for x, y, z in strand.v]
        s.merge(strand)
    return s


def shrub(seed, color, top=None):
    s = Soup()
    for k, (x, y, rad) in enumerate(((0, 0, 0.72), (0.62, 0.16, 0.5), (-0.52, 0.28, 0.48), (0.08, -0.52, 0.44))):
        tuft = blob(seed * 5 + k, color, rad, rad, rad * .82, .14, 2, top)
        tuft.v = home_v2.leaf_cloud(tuft.v, seed + k)
        s.merge(tuft, Matrix.Translation((x, y, rad * .55)))
    return s


def boulder(seed, color, top=None):
    return blob(seed, color, 1.0, 0.86, 0.7, 0.22, 2, top)


def reeds(seed):
    r = random.Random(seed)
    s = Soup()
    for i in range(11):
        x, y = r.gauss(0, 0.35), r.gauss(0, 0.35)
        h = r.uniform(0.9, 1.8)
        c = mix(col("#8FAE6C"), col("#BCC987"), r.random())
        lean = r.uniform(-0.18, 0.18)
        v = [(x - 0.05, y, 0), (x + 0.05, y, 0), (x + 0.045 + lean * 0.4, y, h * 0.6), (x - 0.045 + lean * 0.4, y, h * 0.6), (x + 0.025 + lean, y, h), (x - 0.025 + lean, y, h)]
        s.add(v, [(0, 1, 2, 3), (3, 2, 4, 5)], c)
        if i % 4 == 0:
            s.merge(blob(i, col("#B08A66"), 0.09, 0.09, 0.26, 0.05, 2), Matrix.Translation((x + lean, y, h)))
    return s


def tuft(seed, color, tip):
    r = random.Random(seed)
    s = Soup()
    for i in range(7):
        a = TAU * i / 7 + r.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        side = Vector((-d.y, d.x, 0)) * 0.07
        root = d * 0.08
        mid = d * r.uniform(0.18, 0.26) + Vector((0, 0, r.uniform(0.2, 0.3)))
        end = d * r.uniform(0.34, 0.46) + Vector((0, 0, r.uniform(0.28, 0.4)))
        v = [tuple(root - side), tuple(root + side), tuple(mid + side * 0.8), tuple(mid - side * 0.8), tuple(end + side * 0.35), tuple(end - side * 0.35)]
        s.add(v, [(0, 1, 2, 3), (3, 2, 4, 5)], [color, color, mix(color, tip, 0.5), mix(color, tip, 0.5), tip, tip])
    return s


def pad(seed):
    r = random.Random(seed)
    c = mix(col("#7FA862"), col("#A2BE72"), r.random())
    rad = r.uniform(0.45, 0.85)
    return lathe([(rad * 0.7, 0.0, c * 0.9), (rad, 0.035, c), (rad * 0.82, 0.075, c * 1.06), (rad * 0.2, 0.06, c)], 16)


class Isle:
    def __init__(self, key, center, radius, seed, height, paint, depth=40.0, cool=False):
        self.key, self.center, self.radius, self.seed = key, center, radius, seed
        self.height, self.paint, self.depth, self.cool = height, paint, depth, cool
        self.rocks, self.green, self.solid, self.far_land, self.far_green = Soup(), Soup(), Soup(), Soup(), Soup()
        self.turf, self.water, self.fall, self.glow = {}, Soup(), Soup(), Soup()
        self.taken = []
        self.rnd = random.Random(seed * 31)

    def rim(self, a):
        d = Vector((math.cos(a), math.sin(a), self.seed * 0.37))
        return self.radius * (1 + 0.14 * noise.noise(d * 1.5) + 0.06 * noise.noise(d * 4.1))

    def land(self, rings, seg):
        v, f, c, u = [(0, 0, self.height(0, 0))], [], [self.paint(0, 0, self.height(0, 0))], [(0.5, 0.5)]
        rim = [self.rim(TAU * i / seg) for i in range(seg)]
        for j in range(1, rings + 1):
            for i in range(seg):
                a = TAU * i / seg
                r = rim[i] * j / rings
                x, y = math.cos(a) * r, math.sin(a) * r
                z = self.height(x, y)
                v.append((x, y, z))
                c.append(self.paint(x, y, z))
                u.append((0.5, 0.5))
        deep = self.depth
        under = [(1.022, -0.25), (1.03, -0.9), (1.0, -1.7), (0.975, -4.0), (0.93, -7.0), (0.9, -9.5), (0.8, -deep * 0.34), (0.68, -deep * 0.5), (0.52, -deep * 0.66), (0.34, -deep * 0.81), (0.18, -deep * 0.93), (0.05, -deep)]
        for k, z in under:
            for i in range(seg):
                a = TAU * i / seg
                d = Vector((math.cos(a), math.sin(a), self.seed * 0.7))
                deeper = min(1.0, max(0.0, -z - 2) / 12)
                lobe = 1 + deeper * (0.16 * noise.noise(d * 2.4 + Vector((0, 0, z * 0.03))) + 0.06 * noise.noise(d * 5.2 + Vector((0, 0, z * 0.07))))
                x, y = math.cos(a) * rim[i] * k * lobe, math.sin(a) * rim[i] * k * lobe
                lip = self.height(math.cos(a) * rim[i], math.sin(a) * rim[i])
                wobble = 1 + 0.18 * deeper * noise.noise(d * 2.1 + Vector((9, 9, 0)))
                v.append((x, y, lip * max(0.0, 1 + z / 12) + z * wobble))
                if z > -1.0:
                    c.append(self.paint(math.cos(a) * rim[i], math.sin(a) * rim[i], lip) * 0.94)
                    u.append((0.7, 0.5))
                else:
                    c.append(GREY if self.cool else ROCK)
                    u.append((0.18, 0.5))
        f += [(0, 1 + i, 1 + (i + 1) % seg) for i in range(seg)]
        total = rings + len(under)
        for j in range(total - 1):
            for i in range(seg):
                n = (i + 1) % seg
                f.append((1 + j * seg + i, 1 + (j + 1) * seg + i, 1 + (j + 1) * seg + n, 1 + j * seg + n))
        f.append(tuple(1 + (total - 1) * seg + i for i in reversed(range(seg))))
        return Soup().add(v, f, c, u)

    def free(self, x, y, gap, margin=3.0):
        a = math.atan2(y, x)
        if math.hypot(x, y) > self.rim(a) - margin:
            return False
        return all(math.hypot(x - p, y - q) > gap + g for p, q, g in self.taken)

    def keep(self, x, y, g):
        self.taken.append((x, y, g))

    def scatter(self, count, gap, make, place, where=None, margin=3.0):
        got = tries = 0
        while got < count and tries < count * 60:
            tries += 1
            a, d = self.rnd.random() * TAU, math.sqrt(self.rnd.random())
            x, y = math.cos(a) * d * self.radius * 1.15, math.sin(a) * d * self.radius * 1.15
            if not self.free(x, y, gap, margin) or where and not where(x, y):
                continue
            self.keep(x, y, gap * 0.5)
            place(make[got % len(make)], x, y)
            got += 1

    def plant(self, count, gap, models, lo, hi, trunk=0.0, far=None, where=None, sink=0.12):
        def place(model, x, y):
            s = self.rnd.uniform(lo, hi)
            m = trs(x, y, self.height(x, y) - sink, self.rnd.random() * TAU, s)
            self.green.merge(model, m)
            if trunk:
                post = lathe([(trunk, -0.3, ROCK), (trunk * 0.8, 3.0, ROCK)], 8)
                self.solid.merge(post, m)
            if far is not None:
                self.far_green.merge(far, m)

        self.scatter(count, gap, models, place, where)

    def stones(self, count, gap, models, lo, hi, solid_from=0.9, where=None, into=None, margin=2.0):
        def place(model, x, y):
            s = self.rnd.uniform(lo, hi)
            m = trs(x, y, self.height(x, y) + s * 0.22, self.rnd.random() * TAU, s, self.rnd.uniform(-0.15, 0.15), self.rnd.uniform(-0.15, 0.15))
            (self.rocks if into is None else into).merge(model, m)
            if s >= solid_from:
                self.solid.merge(model, m)
                self.far_green.merge(boulder(1, GREY if self.cool else ROCK), m)

        self.scatter(count, gap, models, place, where, margin)

    def grass(self, count, models, lo, hi, where):
        for _ in range(count):
            a, d = self.rnd.random() * TAU, math.sqrt(self.rnd.random())
            x, y = math.cos(a) * d * self.radius * 1.15, math.sin(a) * d * self.radius * 1.15
            if math.hypot(x, y) > self.rim(math.atan2(y, x)) - 1.0 or not where(x, y):
                continue
            cell = self.turf.setdefault((math.floor(x / 24), math.floor(y / 24)), Soup())
            cell.merge(self.rnd.choice(models), trs(x, y, self.height(x, y) - 0.02, self.rnd.random() * TAU, self.rnd.uniform(lo, hi)))

    def pillar(self, seed, x, y, z, w, h, tint, solid=True, root=False):
        v, f, bias = rock_mesh.pillar(seed, root)
        rings = home_v2.pillar_rings(v, 20, seed)
        v = rings.reshape(-1, 3).tolist()
        m = trs(x, y, z, seed * 1.3, (w, w * 0.9, h))
        self.rocks.add(v, f, tint, [(b, 0.5) for b in bias], m)
        rough = rock_mesh.pillar(seed, root, 10)
        if solid:
            self.solid.add(rough[0], rough[1], tint, None, m)
        self.far_land.add(home_v2.pillar_rings(rough[0], 10, seed).reshape(-1, 3), rough[1], tint, [(b, 0.5) for b in rough[2]], m)

    def finish(self, extra):
        ground = self.land(46, 168)
        report = {"ground": ground.ship(self.key + "_ground", "zone_rock_cool" if self.cool else "zone_rock")}
        solid = Soup().merge(self.land(30, 96)).merge(self.solid)
        report["solid"] = solid.ship(self.key + "_solid", "zone_plain")
        far = Soup().merge(self.land(9, 44)).merge(self.far_land)
        report["far_land"] = far.ship(self.key + "_far_land", "zone_rock_cool" if self.cool else "zone_rock")
        parts = [("rocks", self.rocks, "zone_rock_cool" if self.cool else "zone_rock"), ("green", self.green, "zone_plain"), ("far_green", self.far_green, "zone_plain"),
                 ("water", self.water, "zone_water"), ("fall", self.fall, "zone_fall"), ("glow", self.glow, "zone_glow")]
        for name, soup, kind in parts:
            if soup.f:
                report[name] = soup.ship(f"{self.key}_{name}", kind)
        for i, key in enumerate(sorted(self.turf)):
            report["turf"] = report.get("turf", 0) + self.turf[key].ship(f"{self.key}_turf_{i}", "zone_foliage")
        x, y = extra.pop("landing_at")
        row = {"id": self.key, "center": list(self.center), "radius": self.radius, "turf": len(self.turf), "parts": sorted(k for k in report if k not in ("turf", "solid")),
               "landing": [round(x, 3), round(self.height(x, y), 3), round(-y, 3)]}
        row.update(extra)
        print("ISLE", self.key, report)
        return row


def falls_sheet(soup, start, out, width, drop, throw, seed, lead=1.5):
    o = Vector((out[0], out[1], 0)).normalized()
    side = Vector((-o.y, o.x, 0))
    rows, cols = 14, 10
    v, c, u = [], [], []
    for j in range(rows + 1):
        t = j / rows
        for i in range(cols + 1):
            q = i / cols
            z = start[2] - drop * max(0.0, (t - 0.12) / 0.88) ** 1.35
            wide = width
            if lead > 1.5:
                z -= 0.4 * max(0.0, 1.0 - t * rows)
                wide = width * min(1.0, 0.7 + 0.08 * t * rows + 0.14 * max(0.0, t * rows - 1.0))
            k = -lead + lead * min(1.0, t / 0.12) + throw * max(0.0, t - 0.1) ** 0.6
            p = Vector((start[0], start[1], z)) + o * (k + 0.2 * noise.noise(Vector((i * 0.7, j * 0.3, seed)))) + side * (q - 0.5) * wide * (1 + 0.3 * t)
            v.append(tuple(p))
            n = noise.noise(Vector((i * 0.45, j * 0.35, seed)))
            c.append(PAL["foam"] if j > rows - 3 or n > 0.12 else PAL["water"] if n > -0.1 else PAL["water_mid"])
            u.append((q, 1 - t))
    w = cols + 1
    f = [(j * w + i, (j + 1) * w + i, (j + 1) * w + i + 1, j * w + i + 1) for j in range(rows) for i in range(cols)]
    soup.add(v, f, c, u)


LAKE, DEPTH = 17.0, 4.5


def shore_shift(a):
    return 0.022 * (1.0 + 0.62 * math.sin(3 * a + 0.7) + 0.38 * math.sin(7 * a + 1.9))


def wetland():
    end = Vector((0.82, -0.57))
    path = [Vector((end.x * d - end.y * w, end.y * d + end.x * w)) for d, w in ((LAKE - 3, 0), (LAKE + 6, 2.5), (LAKE + 14, -2.0), (LAKE + 24, 1.5), (LAKE + 32, -1.0), (LAKE + 52, 0))]

    knots = [path[0]] + path + [path[-1]]
    smooth = [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(knots, knots[1:], knots[2:], knots[3:]) for t in (k / 8 for k in range(8))] + [path[-1]]

    def creek(x, y):
        p = Vector((x, y))
        best = 99.0
        for a, b in zip(smooth, smooth[1:]):
            e = b - a
            t = max(0.0, min(1.0, (p - a).dot(e) / e.length_squared))
            best = min(best, (p - a - e * t).length)
        return best

    def height(x, y):
        d = math.hypot(x, y)
        d *= 1.0 + shore_shift(math.atan2(y, x)) * sstep(11.0, 16.0, d) * (1.0 - sstep(LAKE + 3.0, LAKE + 6.0, d))
        mouth = 1.0 - sstep(LAKE, LAKE + 4.0, d)
        ahead = x * end.x + y * end.y > LAKE - 4
        if d < LAKE:
            b = -DEPTH * max(0.0, 1 - (d / LAKE) ** 2.5)
            w = creek(x, y)
            return min(b, -0.75 + (b + 0.75) * sstep(2.6, 4.6, w)) if ahead and w < 4.6 else b
        h = 0.55 * sstep(LAKE, LAKE + 2.2, d) + (1.4 * nz(x, y, 0.05, 3) + 1.0 + 3.6 * sstep(8, 26, -x * 0.5 + y * 0.87)) * sstep(LAKE + 1.5, LAKE + 14, d)
        w = creek(x, y)
        if w < 4.0 + 0.6 * mouth and ahead:
            bed = -0.75 + (h + 0.75) * sstep(1.6 + mouth, 4.0 + 0.6 * mouth, w)
            h = min(h, bed)
        return h

    def paint(x, y, z):
        d = math.hypot(x, y)
        if z < -1.2:
            return mix(SAND, DEEP, (-z - 1.2) / 2.6)
        if z < 0.3:
            return mix(MUD, SAND, sstep(-1.2, 0.2, z))
        n = nz(x, y, 0.09, 1) + 0.4 * nz(x, y, 0.31, 2)
        g = mix(GRASS, GRASS_PALE if n > 0 else GRASS_DARK, abs(n) * 1.6)
        return mix(SAND, g, sstep(LAKE + 1.0, LAKE + 3.4, d + nz(x, y, 0.3, 5)))

    s = Isle("wetland", (290.0, -8.0, -250.0), 54.0, 3, height, paint)
    s.keep(0, 0, LAKE + 1.5)
    for p in path[1:5]:
        s.keep(p.x, p.y, 2.6)
    landing = Vector((-end.x, -end.y)) * (LAKE + 9)
    s.keep(landing.x, landing.y, 5.5)
    edge = next(t / 100 for t in range(1700, 7000) if (end * (t / 100)).length > s.rim(math.atan2(end.y, end.x)) - 0.4)
    reach = [p for p in path if p.length < edge - 1] + [end * edge]
    knots = [reach[0]] + reach + [reach[-1]]
    line = []
    for a, b, c, d in zip(knots, knots[1:], knots[2:], knots[3:]):
        for k in range(10):
            t = k / 10
            line.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    line.append(reach[-1])
    line = [p for p in line if p.length > LAKE - 3.3]
    v, c, f, uv = [], [], [], []
    for i, p in enumerate(line):
        d = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        for k in range(7):
            q = p + Vector((-d.y, d.x)) * (k / 6 - 0.5) * (5.0 + 2.4 * (1.0 - sstep(LAKE - 1.0, LAKE + 3.5, p.length)))
            join = sstep(LAKE - 3.2, LAKE + 0.2, p.length)
            uv.append((k / 6, 1.0 - join - sstep(edge - 2.6, edge - 0.2, p.length)))
            v.append((q.x, q.y, 0.03 - 0.07 * join))
            c.append(PAL["water"] if k in (0, 1, 5, 6) else PAL["water_mid"])
    f = [(j * 7 + i, j * 7 + i + 1, (j + 1) * 7 + i + 1, (j + 1) * 7 + i) for j in range(len(line) - 1) for i in range(6)]
    if (Vector(v[f[0][1]]) - Vector(v[f[0][0]])).cross(Vector(v[f[0][2]]) - Vector(v[f[0][0]])).z < 0:
        f = [tuple(reversed(q)) for q in f]
    s.water.add(v, f, c, uv)
    falls_sheet(s.fall, (end.x * (edge + 2.6), end.y * (edge + 2.6), -0.09), end, 5.2, 46.0, 4.0, 2, 9.0)
    for i in range(46):
        a = s.rnd.random() * TAU
        d = LAKE + s.rnd.uniform(-1.4, 1.2)
        x, y = math.cos(a) * d, math.sin(a) * d
        if creek(x, y) < 3.5 and x * end.x + y * end.y > 0 or math.hypot(x - landing.x, y - landing.y) < 10:
            continue
        s.green.merge(reeds(i), trs(x, y, height(x, y) - 0.05, s.rnd.random() * TAU, s.rnd.uniform(0.8, 1.15)))
    for i in range(34):
        a = s.rnd.uniform(0.6, 3.6)
        d = s.rnd.uniform(LAKE * 0.45, LAKE * 0.86)
        x, y = math.cos(a) * d, math.sin(a) * d
        s.green.merge(pad(i), trs(x, y, 0.02, s.rnd.random() * TAU))
        if i % 6 == 0:
            s.green.merge(blob(i, col("#F0C6D2"), 0.2, 0.2, 0.16, 0.1, 2), trs(x + 0.2, y, 0.2))
    far = distant_tree(col("#97B46C"), 2.4, 3.2)
    s.plant(16, 4.6, [willow(k) for k in (4, 9, 13)], 1.0, 1.55, 0.36, far)
    s.plant(34, 1.6, [shrub(k, c) for k, c in enumerate((GRASS_DARK, GRASS, col("#A9C47C")))], 0.7, 1.4)
    s.stones(22, 2.0, [boulder(k, ROCK) for k in range(4)], 0.5, 1.5)
    s.grass(2400, [tuft(k, GRASS_DARK, GRASS_PALE) for k in range(5)], 0.7, 1.25, lambda x, y: height(x, y) > 0.45 and math.hypot(x, y) > LAKE + 2.4)
    return s.finish({"landing_at": (landing.x, landing.y), "lake": {"radius": LAKE, "depth": DEPTH}, "fall_dir": [end.x, 0, -end.y]})


def windland():
    tiers = [((-4.0, 6.0), 24.0, 5.0), ((-9.0, 11.0), 12.5, 11.0)]

    def height(x, y):
        h = 0.9 * nz(x, y, 0.05, 6) + 0.3 * nz(x, y, 0.14, 7) + 1.0
        for (cx, cy), r, top in tiers:
            a = math.atan2(y - cy, x - cx)
            d = math.hypot(x - cx, y - cy) * (1 + 0.08 * math.sin(3 * a + cx))
            half = 1.6 + 7.0 * sstep(0.7, 0.96, math.cos(a + math.pi / 2))
            h += (5.0 if top == 5.0 else 6.0) * (1 - sstep(r - half, r + half, d))
        return h

    def paint(x, y, z):
        n = nz(x, y, 0.1, 4) + 0.4 * nz(x, y, 0.33, 2)
        return mix(col("#A9BC7C"), col("#C6C98C") if n > 0 else col("#8FA870"), abs(n) * 1.8)

    s = Isle("windland", (30.0, 62.0, -420.0), 44.0, 8, height, paint, 48.0)
    s.keep(8, -27, 7.0)
    for k, (a, d, w, h) in enumerate(((50, 36, 4.0, 19), (78, 33, 5.2, 27), (108, 35, 3.6, 17), (150, 36, 4.6, 23), (196, 34, 3.2, 14), (228, 33, 4.2, 20), (335, 34, 3.4, 15), (12, 35, 4.4, 24))):
        q = math.radians(a)
        x, y = math.cos(q) * d, math.sin(q) * d
        s.pillar(11 + k, x, y, height(x, y) - 2.0, w, h, mix(ROCK, GREY, 0.3))
        s.keep(x, y, w + 0.5)
    for cx, cy, turn, span in ((19.0, -4.0, 1.9, 6.5), (-24.0, -12.0, 0.5, 5.0)):
        steps, around = 22, 12
        v, f = [], []
        for j in range(steps + 1):
            t = math.pi * j / steps
            mid = Vector((math.cos(t) * span, 0, math.sin(t) * span * 1.15 - 0.8))
            out = Vector((math.cos(t), 0, math.sin(t)))
            thick = 1.25 + 1.1 * abs(math.cos(t)) ** 3 + 0.3 * noise.noise(Vector((j * 0.45, cx, 0)))
            for i in range(around):
                q = TAU * i / around
                v.append(tuple(mid + out * math.cos(q) * thick + Vector((0, math.sin(q) * thick * 1.15, 0))))
        for j in range(steps):
            for i in range(around):
                n = (i + 1) % around
                f.append((j * around + i, (j + 1) * around + i, (j + 1) * around + n, j * around + n))
        f.append(tuple(range(around)))
        f.append(tuple(range(steps * around, (steps + 1) * around)))
        f = outward(v, f)
        m = trs(cx, cy, height(cx, cy), turn)
        tint = mix(ROCK, GREY, 0.3)
        for soup in (s.rocks, s.solid, s.far_land):
            soup.add(v, f, tint, (0.45, 0.5), m)
        for side in (-1, 1):
            p = m @ Vector((side * span, 0, 0))
            s.keep(p.x, p.y, 3.0)
    for i in range(18):
        a = TAU * i / 18 + s.rnd.uniform(-0.12, 0.12)
        d = s.rnd.uniform(56, 72)
        z = s.rnd.uniform(-9, 24)
        w = s.rnd.uniform(1.6, 4.2)
        x, y = math.cos(a) * d, math.sin(a) * d
        stone = blob(i, mix(ROCK, GREY, 0.3), 1.0, 0.9, 0.75, 0.24, 3, col("#A9BC7C"))
        m = trs(x, y, z, a, w)
        s.rocks.merge(stone, m)
        s.solid.merge(stone, m)
        s.far_green.merge(blob(i, mix(ROCK, GREY, 0.3), 1.0, 0.9, 0.75, 0.2, 1), m)
    leaf = [col("#A6BF78"), col("#8EAA68"), col("#BBCB88")]
    far = distant_tree(leaf[0], 2.2, 2.8)
    s.plant(9, 4.0, [tree(k, leaf, 1.9) for k in (41, 43)], 0.7, 1.05, 0.34, far)
    s.plant(26, 1.6, [shrub(k, c) for k, c in enumerate(leaf)], 0.5, 1.1)
    s.stones(24, 2.2, [boulder(k, mix(ROCK, GREY, 0.3)) for k in range(4)], 0.5, 1.7)
    s.grass(1700, [tuft(k, col("#98AE6E"), col("#D2D29A")) for k in range(5)], 0.8, 1.35, lambda x, y: nz(x, y, 0.12, 9) > -0.15)
    return s.finish({"landing_at": (8.0, -27.0)})


def cavern(soup_rock, soup_solid, far, base, seed, sink):
    length, steps = 30.0, 30
    inner_n = 18
    loops = []
    for j in range(steps + 1):
        t = j / steps
        y = -length / 2 + length * t
        end = min(t, 1 - t) * length
        flare = 1 - sstep(0.0, 5.0, end)
        wi = 5.4 + 1.9 * flare + 0.6 * nz(y, 0, 0.17, seed)
        hi = 6.6 + 1.4 * flare + 0.6 * nz(y, 3, 0.2, seed)
        shrink = 0.72 + 0.28 * sstep(0.0, 4.5, end)
        wo = 16.0 * shrink + 2.0 * nz(y, 7, 0.12, seed)
        ho = 15.0 * shrink + 2.0 * nz(y, 9, 0.12, seed)
        ring = []
        for i in range(inner_n + 1):
            a = math.pi * i / inner_n
            k = 1 + 0.07 * noise.noise(Vector((i * 0.5, y * 0.2, seed)))
            ring.append(Vector((math.cos(a) * wi * k, y, math.sin(a) * hi * k - sink * (i in (0, inner_n)))))
        for i in range(inner_n, -1, -1):
            a = math.pi * i / inner_n
            k = 1 + 0.17 * noise.noise(Vector((i * 0.31, y * 0.11, seed + 4))) + 0.06 * noise.noise(Vector((i * 0.9, y * 0.37, seed)))
            ring.append(Vector((math.cos(a) * wo * k, y, math.sin(a) * ho * k - sink * (i in (0, inner_n)))))
        loops.append(ring)
    first, last = loops[0], loops[-1]
    lip = lambda ring, dy: [Vector((p.x, p.y + dy, p.z)) for p in ring]
    half = inner_n + 1

    def closed(ring, amount, dy):
        out = []
        for i, p in enumerate(ring):
            q = ring[2 * half - 1 - i]
            out.append(Vector((p.x, p.y + dy, p.z)).lerp(Vector((q.x, q.y + dy, q.z)), amount))
        return out

    loops = [closed(first, 0.3, -0.7), closed(first, 0.1, -0.45)] + loops + [closed(last, 0.1, 0.45), closed(last, 0.3, 0.7)]
    n = 2 * half
    v = [tuple(p) for ring in loops for p in ring]
    f = [(j * n + i, (j + 1) * n + i, (j + 1) * n + (i + 1) % n, j * n + (i + 1) % n) for j in range(len(loops) - 1) for i in range(n)]
    for j, flip in ((0, False), (len(loops) - 1, True)):
        for i in range(inner_n):
            q = (j * n + i, j * n + i + 1, j * n + n - 2 - i, j * n + n - 1 - i)
            f.append(q if not flip else tuple(reversed(q)))
    f = outward(v, f)
    colors, uv = [], []
    for ring in loops:
        for i, p in enumerate(ring):
            inside = i < half
            colors.append(mix(GREY, col("#B9A993"), 0.35) * (0.82 if inside else 1.0) if inside else mix(GRASS, GRASS_DARK, abs(nz(p.x, p.y, 0.15, 3)) * 1.8))
            uv.append((0.1, 0.5) if inside else (0.56, 0.5))
    m = Matrix.Translation(base)
    soup_rock.add(v, f, colors, uv, m)
    soup_solid.add(v, f, colors, uv, m)
    far.add(v, f, colors, uv, m)


def caveland():
    def height(x, y):
        flat = sstep(7.0, 15.0, abs(x)) * 1.0 + sstep(17.0, 26.0, abs(y))
        h = 1.2 * nz(x, y, 0.05, 2) + 0.4 * nz(x, y, 0.15, 5)
        ridge = 5.0 * sstep(18, 34, abs(x)) * (1 - sstep(12, 30, abs(y)))
        return 1.0 + h * min(1.0, flat) + ridge

    def paint(x, y, z):
        n = nz(x, y, 0.1, 8) + 0.4 * nz(x, y, 0.3, 2)
        g = mix(col("#8DA972"), col("#A9BC84") if n > 0 else col("#748F62"), abs(n) * 1.7)
        walk = 1 - sstep(2.0, 4.0, abs(x + 1.2 * nz(0, y, 0.09, 3)))
        return mix(g, col("#C3B59A"), walk * (1 - sstep(30, 40, abs(y))))

    s = Isle("caveland", (-170.0, -16.0, 360.0), 48.0, 5, height, paint, 42.0, True)
    cavern(s.rocks, s.solid, s.far_land, Vector((0, 0, 0.9)), 6, 3.0)
    for y in range(-30, 31, 5):
        s.keep(0, y, 6.0)
    for x in (-12, 12):
        for y in range(-15, 16, 6):
            s.keep(x, y, 7.0)
    for k, (x, y, w, h) in enumerate(((-26, 6, 6.0, 16), (-28, -9, 4.0, 10), (27, 10, 5.0, 14), (25, -6, 3.4, 9), (31, 1, 4.2, 18), (-19, 25, 3.4, 8), (21, -26, 3.0, 7))):
        s.pillar(31 + k, x, y, height(x, y) - 1.6, w, h, GREY)
        s.keep(x, y, w + 0.5)
    stem = col("#E9E2CF")
    for i in range(46):
        side = -1 if i % 2 else 1
        x, y = side * s.rnd.uniform(3.6, 4.7), s.rnd.uniform(-13, 13)
        size = s.rnd.uniform(0.35, 0.9)
        m = trs(x, y, height(x, y) - 0.05, 0, size)
        s.green.merge(lathe([(0.14, 0.0, stem), (0.09, 0.55, stem)], 8), m)
        s.glow.merge(lathe([(0.1, 0.5, col("#9FE3D2")), (0.36, 0.55, col("#B7EBDD")), (0.3, 0.72, col("#C9F1E5")), (0.1, 0.82, col("#D8F5EC"))], 12), m)
    leaf = [col("#93AE74"), col("#78935F"), col("#A9BF86")]
    far = distant_tree(leaf[0], 2.2, 3.0)
    s.plant(20, 3.8, [tree(k, leaf) for k in (51, 53, 57)], 0.75, 1.25, 0.34, far)
    s.plant(30, 1.5, [shrub(k, c) for k, c in enumerate(leaf)], 0.6, 1.3)
    s.stones(30, 2.0, [boulder(k, GREY, col("#8DA972")) for k in range(4)], 0.5, 1.9)
    s.grass(1800, [tuft(k, col("#7F9A66"), col("#B4C48C")) for k in range(5)], 0.7, 1.2, lambda x, y: abs(x) > 4.5 and (abs(x) > 17 or abs(y) > 17))
    return s.finish({"landing_at": (0.0, -30.0), "tunnel": [[0.0, 2.0, 21.0], [0.0, 2.0, -21.0]]})


POND_AT, POND_R = (8.0, 4.0), 12.0


def coldland():
    def pond_d(x, y):
        return math.hypot(x - POND_AT[0], (y - POND_AT[1]) * 1.2) * (1 + 0.08 * math.sin(3 * math.atan2(y - POND_AT[1], x - POND_AT[0])))

    def height(x, y):
        h = 2.0 + 1.3 * nz(x, y, 0.045, 12) + 0.35 * nz(x, y, 0.13, 13)
        h += 7.0 * math.exp(-((x + 20) ** 2 + (y - 14) ** 2) / 190) + 4.0 * math.exp(-((x + 6) ** 2 + (y - 27) ** 2) / 120)
        k = 1 - sstep(POND_R - 1.0, POND_R + 4.0, pond_d(x, y))
        return h * (1 - k) + 1.1 * k

    def paint(x, y, z):
        d = pond_d(x, y)
        n = nz(x, y, 0.11, 14) + 0.3 * nz(x, y, 0.35, 15)
        snow = mix(SNOW, SNOW_SHADE, max(0.0, n) * 1.6)
        return mix(mix(ICE, SNOW, max(0.0, nz(x, y, 0.22, 16)) * 1.4), snow, sstep(POND_R - 1.6, POND_R + 0.4, d))

    s = Isle("coldland", (330.0, 40.0, 240.0), 46.0, 12, height, paint, 46.0, True)
    s.keep(POND_AT[0], POND_AT[1], POND_R + 1.0)
    s.keep(-8, -22, 6.0)
    for k, (x, y, w, h) in enumerate(((-30, 8, 5.0, 17), (-27, 20, 6.4, 22), (-17, 30, 4.4, 15), (-34, -4, 3.2, 10), (24, 26, 3.6, 12))):
        s.pillar(61 + k, x, y, height(x, y) - 2.0, w, h, mix(GREY, SNOW_SHADE, 0.25))
        s.keep(x, y, w + 0.5)
    low, mid = col("#4F7368"), col("#6E8F84")
    far = fir(4, low, mid, SNOW, 5)
    s.plant(46, 2.8, [fir(k, low, mid, SNOW) for k in (3, 4, 5, 6)], 0.85, 1.6, 0.26, far)
    s.plant(28, 1.6, [shrub(k, mid, SNOW) for k in range(3)], 0.5, 1.1)
    s.stones(34, 1.8, [boulder(k, GREY, SNOW) for k in range(4)], 0.5, 2.0)
    s.grass(420, [tuft(k, col("#A9B9A6"), col("#E6EEE8")) for k in range(4)], 0.6, 1.0, lambda x, y: pond_d(x, y) > POND_R + 1.5)
    return s.finish({"landing_at": (-8.0, -22.0), "pond": [POND_AT[0], 1.1, -POND_AT[1]]})


def main():
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rows = [wetland(), windland(), caveland(), coldland()]
    with open(os.path.join(OUT, "isles.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump({"isles": rows}, fh, indent=1)


main()
