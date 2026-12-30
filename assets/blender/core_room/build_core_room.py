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
from kit import linear
import bpy
from mathutils import Vector, noise

OUT = os.path.join(ROOT, "game", "assets", "models", "core_room")
TAU = 2 * math.pi
PI = math.pi

CX, FLOOR, FRONT = 20.0, -5.5, 116.0
IN_R, IN_H = 11.6, 6.2
OUT_R, OUT_H, OUT_D = 14.0, 8.3, 26.0
TER_R, TER_D = 14.5, 6.0
STAIR = [(51.0, 2.45, 90.6), (36.0, FLOOR, 98.0), (36.6, FLOOR, 108.5), (34.0, FLOOR, 117.0), (29.0, FLOOR, 119.0)]
WIDTH, CLEAR = 2.6, 3.2
CORE = (CX, FLOOR, 108.0)


def col(h):
    return Vector(linear(h)[:3])


ROCK = col("#C4A584")
ROCK_DARK = col("#9C826A")
GRASS = col("#93B466")
STONE = col("#CDB595")
STONE_PALE = col("#DCC9A8")
STONE_WARM = col("#B89A7C")
STONE_DEEP = col("#A38A72")
EARTH = col("#8C715C")
WALL_LOW = col("#F8ECD2")
WALL_HIGH = col("#DECBAE")
TRIM = col("#F4E8CF")
LIGHT = col("#BFF0E0")
LIGHT_SOFT = col("#9FD9CC")


def mix(a, b, t):
    return a.lerp(b, max(0.0, min(1.0, t)))


def V(x, y, z):
    return Vector((x, y, z))


def nz(p, f):
    return noise.noise(p * f)


class Soup:
    def __init__(self):
        self.v, self.f, self.c, self.u = [], [], [], []
        self.g, self.limit = [], {}
        self.part = 0

    def begin(self, degrees=55.0):
        self.part += 1
        self.limit[self.part] = math.cos(math.radians(degrees))

    def face(self, pts, colors, away=None, toward=None):
        pts = [Vector(p) for p in pts]
        if not isinstance(colors, list):
            colors = [colors] * len(pts)
        n = Vector((0, 0, 0))
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            n += a.cross(b)
        if n.length < 1e-6:
            return
        mid = sum(pts, Vector((0, 0, 0))) / len(pts)
        want = mid - Vector(away) if away is not None else Vector(toward) - mid
        if n.dot(want) < 0:
            pts, colors = pts[::-1], colors[::-1]
        base = len(self.v)
        self.v += [(p.x, -p.z, p.y) for p in pts]
        self.c += colors
        self.u += [(0.5, 0.5)] * len(pts)
        self.f.append(tuple(range(base, base + len(pts))))
        self.g.append(self.part)

    def grid(self, rows, colors, away=None, toward=None, closed=False):
        for j in range(len(rows) - 1):
            n = len(rows[j])
            for i in range(n if closed else n - 1):
                k = (i + 1) % n
                q = [(j, i), (j, k), (j + 1, k), (j + 1, i)]
                pts, cs, seen = [], [], []
                for a, b in q:
                    p = Vector(rows[a][b])
                    if all((p - s).length > 1e-4 for s in seen):
                        seen.append(p)
                        pts.append(p)
                        cs.append(colors[a][b])
                if len(pts) > 2:
                    self.face(pts, cs, away, toward)

    def lathe(self, at, rows, sides, color_shift=0.06, seed=0, wave=0.0, degrees=55.0):
        self.begin(degrees)
        r = random.Random(seed)
        at = Vector(at)
        rings, colors = [], []
        for rad, y, tint in rows:
            ring = []
            for i in range(sides):
                a = TAU * i / sides
                k = 1 + wave * r.uniform(-1, 1)
                ring.append(at + V(math.cos(a) * rad * k, y, math.sin(a) * rad * k))
            rings.append(ring)
            colors.append([tint * (1 + color_shift * r.uniform(-1, 1)) for i in range(sides)])
        for j in range(len(rows) - 1):
            axis = at + V(0, (rows[j][1] + rows[j + 1][1]) * 0.5, 0)
            self.grid(rings[j:j + 2], colors[j:j + 2], away=axis, closed=True)
        self.face(rings[0], colors[0], away=at + V(0, rows[0][1] + 1, 0))
        self.face(rings[-1], colors[-1], away=at + V(0, rows[-1][1] - 1, 0))
        return self

    def rock(self, at, rx, ry, rz, color, seed, top=None, sides=14, levels=8, lump=0.12):
        self.begin(180.0)
        at = Vector(at)
        shift = V(seed * 1.37 % 50, seed * 2.11 % 50, seed * 0.73 % 50)
        rings, colors = [], []
        for j in range(levels + 1):
            t = -PI / 2 + PI * j / levels
            ring, cs = [], []
            for i in range(sides):
                a = TAU * i / sides
                d = V(math.cos(a) * math.cos(t), math.sin(t), math.sin(a) * math.cos(t))
                k = 1 + lump * 1.6 * nz(d + shift, 0.95)
                ring.append(at + V(d.x * rx * k, d.y * ry * k, d.z * rz * k))
                c = color * (0.88 + 0.2 * (j / levels))
                if top is not None:
                    c = mix(c, top, (d.y + 0.35 * nz(d + shift, 1.7) - 0.25) / 0.35)
                cs.append(c)
            rings.append(ring)
            colors.append(cs)
        self.grid(rings, colors, away=at, closed=True)
        return self

    def slab(self, loop, y0, y1, color, side=None, soft=0.0):
        self.begin()
        mid = V(sum(q[0] for q in loop) / len(loop), y1, sum(q[1] for q in loop) / len(loop))
        rows = []
        for inset, y in (((soft, y1), (soft * 0.3, y1 - soft * 0.3), (0.0, y1 - soft), (0.0, y0)) if soft else ((0.0, y1), (0.0, y0))):
            ring = []
            for i in range(len(loop)):
                a, q, b = loop[i - 1], loop[i], loop[(i + 1) % len(loop)]
                n = V(b[1] - a[1], 0, a[0] - b[0])
                n = n.normalized() if n.length > 1e-6 else V(1, 0, 0)
                if n.dot(V(q[0] - mid.x, 0, q[1] - mid.z)) < 0:
                    n = -n
                ring.append(V(q[0], y, q[1]) - n * inset)
            rows.append(ring)
        self.face(rows[0], color, toward=mid + V(0, 9, 0))
        self.face(rows[-1], side or color, away=mid)
        tints = [[color] * len(loop)] * (len(rows) - 1) + [[side or color] * len(loop)]
        self.grid(rows, tints, away=V(mid.x, (y0 + y1) * 0.5, mid.z), closed=True)
        return self

    def normals(self):
        faces, spots = [], {}
        for k, f in enumerate(self.f):
            n = Vector((0, 0, 0))
            for i in range(len(f)):
                n += Vector(self.v[f[i]]).cross(Vector(self.v[f[(i + 1) % len(f)]]))
            faces.append((n, n.normalized()))
            for i in f:
                spots.setdefault((self.g[k],) + tuple(round(x, 3) for x in self.v[i]), []).append(k)
        out = []
        for k, f in enumerate(self.f):
            floor = self.limit.get(self.g[k], 0.57)
            for i in f:
                total = Vector((0, 0, 0))
                for m in spots[(self.g[k],) + tuple(round(x, 3) for x in self.v[i])]:
                    if faces[m][1].dot(faces[k][1]) >= floor:
                        total += faces[m][0]
                out.append(total.normalized() if total.length > 1e-9 else faces[k][1])
        return out

    def ship(self, name, kind):
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        data = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
        uv = me.uv_layers.new(name="bias").data
        for lp in me.loops:
            c = self.c[lp.vertex_index]
            data[lp.index].color = (c[0], c[1], c[2], 1)
            uv[lp.index].uv = self.u[lp.vertex_index]
        me.shade_smooth()
        me.normals_split_custom_set(self.normals())
        o = bpy.data.objects.new(name, me)
        rock_mesh.ship(name, [o], kind, OUT)
        bpy.data.objects.remove(o)
        return sum(len(q) - 2 for q in self.f)


rocks, built, far, solid, glow = Soup(), Soup(), Soup(), Soup(), Soup()


def shell_point(t, p, rx, ry, rz, lump):
    base = V(CX + math.cos(t) * math.cos(p) * rx, FLOOR + math.sin(p) * ry, FRONT - math.sin(t) * math.cos(p) * rz)
    if lump:
        edge = min(1.0, math.sin(t) * 3)
        k = 1 + max(-0.02, 0.09 * nz(base, 0.21) + 0.05 * nz(base, 0.55)) * edge
        base = V(CX + (base.x - CX) * k, FLOOR + (base.y - FLOOR) * k, FRONT + (base.z - FRONT) * k)
    return base


def dome(soup, rx, ry, rz, seg, lvl, color, lump, inward):
    soup.begin(180.0)
    rows, colors = [], []
    for j in range(lvl + 1):
        p = PI / 2 * j / lvl
        rows.append([shell_point(PI * i / seg, p, rx, ry, rz, lump) for i in range(seg + 1)])
        colors.append([color(q, j / lvl) for q in rows[-1]])
    ref = V(CX, FLOOR + 1.0, FRONT - 3.0)
    soup.grid(rows, colors, toward=ref if inward else None, away=None if inward else ref)


def rock_tint(p, t):
    c = mix(ROCK_DARK, ROCK, 0.5 + 0.9 * nz(p, 0.13) + 0.2 * t)
    return mix(c, GRASS, (p.y - 0.4) / 1.2)


def wall_tint(p, t):
    c = mix(WALL_LOW, WALL_HIGH, (p.y - FLOOR) / IN_H * 1.15 - 0.1)
    return c * (1.0 + 0.09 * nz(p, 0.45))


dome(rocks, OUT_R, OUT_H, OUT_D, 48, 16, rock_tint, True, False)
dome(solid, OUT_R, OUT_H, OUT_D, 24, 8, rock_tint, True, False)
dome(far, OUT_R, OUT_H, OUT_D, 16, 5, rock_tint, False, False)
dome(built, IN_R, IN_H, IN_R, 48, 14, wall_tint, False, True)
dome(solid, IN_R, IN_H, IN_R, 20, 6, wall_tint, False, True)


def inner(t, p):
    at = shell_point(t, p, IN_R, IN_H, IN_R, False)
    n = V(-math.cos(t) * math.cos(p) / IN_R, -math.sin(p) / IN_H, math.sin(t) * math.cos(p) / IN_R).normalized()
    return at, n


def molding(points, wide, deep, color):
    built.begin(180.0)
    rows = []
    for k, (at, n) in enumerate(points):
        along = (points[min(k + 1, len(points) - 1)][0] - points[max(k - 1, 0)][0]).normalized()
        side = along.cross(n).normalized()
        rows.append([at + side * math.cos(PI * a / 6) * wide - n * 0.04 + n * math.sin(PI * a / 6) * (deep + 0.04) for a in range(7)])
    for k in range(len(rows) - 1):
        built.grid(rows[k:k + 2], [[color] * 7] * 2, away=(points[k][0] + points[k + 1][0]) * 0.5 - (points[k][1] + points[k + 1][1]) * 0.1)


for k in range(1, 9):
    molding([inner(PI * k / 9, math.radians(82) * j / 14) for j in range(15)], 0.26, 0.2, TRIM)
molding([inner(0.02 + (PI - 0.04) * j / 44, math.radians(7)) for j in range(45)], 0.2, 0.07, STONE)
molding([inner(0.02 + (PI - 0.04) * j / 44, math.radians(30)) for j in range(45)], 0.16, 0.07, TRIM)
for k in range(9):
    at, n = inner(PI * (k + 0.5) / 9, math.radians(42))
    side = V(0, 1, 0).cross(n).normalized()
    up = n.cross(side).normalized()
    tips = []
    for m in range(8):
        a = TAU * m / 8
        size = 0.34 if m % 2 == 0 else 0.1
        tips.append(at + n * 0.05 + (side * math.cos(a) * 0.8 + up * math.sin(a)) * size)
    glow.begin()
    for m in range(8):
        glow.face([at + n * 0.05, tips[m], tips[(m + 1) % 8]], [LIGHT, LIGHT_SOFT, LIGHT_SOFT], toward=at + n)


def lip(soup, seg):
    soup.begin(180.0)
    rows, colors = [], []
    for rx, ry in ((IN_R, IN_H), (OUT_R, OUT_H)):
        rows.append([V(CX + math.cos(PI * i / seg) * rx, FLOOR + math.sin(PI * i / seg) * ry, FRONT) for i in range(seg + 1)])
        colors.append([mix(ROCK_DARK, ROCK, 0.5 + 0.8 * nz(q, 0.3)) for q in rows[-1]])
    soup.grid(rows, colors, away=V(CX, FLOOR + 2, FRONT - 5))


lip(rocks, 32)
lip(solid, 16)
lip(far, 12)

for i in range(19):
    a = PI * (i + 0.5) / 19
    r = random.Random(100 + i)
    p = V(CX + math.cos(a) * (IN_R + 0.55), FLOOR + math.sin(a) * (IN_H + 0.5), FRONT + 0.1)
    built.rock(p, r.uniform(0.75, 1.0), r.uniform(0.6, 0.8), 0.65, mix(STONE, STONE_PALE, r.random()), 200 + i)
for i in range(26):
    r = random.Random(300 + i)
    a = PI * (i + r.random()) / 26
    p = V(CX + math.cos(a) * (OUT_R - 0.5), FLOOR + math.sin(a) * (OUT_H - 0.4), FRONT - r.uniform(0.3, 1.2))
    rocks.rock(p, r.uniform(0.9, 1.7), r.uniform(0.7, 1.2), r.uniform(0.8, 1.4), mix(ROCK_DARK, ROCK, r.random()), 400 + i, GRASS if p.y > -0.5 else None)


def outline(n):
    pts = []
    for i in range(n):
        t = PI * i / n
        pts.append((CX + math.cos(t) * OUT_R if i else CX + TER_R, FRONT - math.sin(t) * OUT_D))
    for i in range(n):
        t = PI + PI * i / n
        pts.append((CX + math.cos(t) * TER_R, FRONT - math.sin(t) * TER_D))
    return pts


floor_loop = outline(24)
built.slab(outline(48), FLOOR - 0.6, FLOOR, STONE_PALE, STONE, 0.22)
solid.slab(floor_loop, FLOOR - 0.6, FLOOR, STONE)
far.slab(outline(10), FLOOR - 0.6, FLOOR, STONE, ROCK)


def keel(soup, loop, levels, lumpy):
    soup.begin(180.0)
    hub = V(CX, -20.0, 101.0)
    rows, colors = [], []
    for j in range(levels + 1):
        t = j / levels
        ring = []
        for x, z in loop:
            p = V(x, FLOOR - 0.55, z).lerp(hub, t ** 1.5)
            p.y = FLOOR - 0.55 - (FLOOR - 0.55 - hub.y) * t
            if lumpy and 0 < j < levels:
                p += V(nz(p, 0.17), nz(p + V(9, 0, 0), 0.17) * 0.5, nz(p + V(0, 0, 9), 0.17)) * 1.6
            ring.append(p)
        rows.append(ring)
        colors.append([mix(mix(ROCK, ROCK_DARK, t * 1.2), EARTH, nz(q, 0.19) * 1.4) for q in ring])
    for j in range(levels):
        soup.grid(rows[j:j + 2], colors[j:j + 2], away=V(CX, (rows[j][0].y + rows[j + 1][0].y) * 0.5, 104.0), closed=True)


keel(rocks, outline(32), 10, True)
keel(far, outline(10), 4, False)

for i in range(29):
    a = PI + PI * (i + 0.5) / 29
    x, z = CX + math.cos(a) * (TER_R - 0.45), FRONT - math.sin(a) * (TER_D - 0.45)
    if x > 29.0 and z < 121.0:
        continue
    r = random.Random(500 + i)
    h = 1.05 if i % 4 == 0 else 0.8
    built.lathe((x, FLOOR, z), [(0.42, 0.0, STONE_WARM), (0.47, h * 0.25, STONE), (0.46, h * 0.5, STONE), (0.42, h * 0.74, STONE_PALE), (0.32, h * 0.9, STONE_PALE), (0.17, h * 0.98, STONE_PALE), (0.03, h, STONE_PALE)], 14, 0.03, 500 + i, 0.02)
    nxt = a + PI / 29
    solid.lathe((x, FLOOR, z), [(0.55, 0.0, STONE), (0.55, 1.0, STONE)], 7)
    if math.cos(nxt) < 0.93:
        x2, z2 = CX + math.cos(nxt) * (TER_R - 0.45), FRONT - math.sin(nxt) * (TER_D - 0.45)
        for k in (0.33, 0.66):
            solid.lathe((x + (x2 - x) * k, FLOOR, z + (z2 - z) * k), [(0.35, 0.0, STONE), (0.35, 0.9, STONE)], 6)
        built.rock(((x + x2) * 0.5, FLOOR + 0.24, (z + z2) * 0.5), 0.62, 0.3, 0.42, STONE_WARM, 600 + i)


def flat(v):
    return V(v.x, 0, v.z)


path = [V(*p) for p in STAIR]


def side_of(i):
    d = flat(path[i + 1] - path[i]).normalized()
    n = V(-d.z, 0, d.x)
    if n.dot(flat(V(CX, 0, 100.0) - path[i])) < 0:
        n = -n
    return n


SIDES = [side_of(i) for i in range(len(path) - 1)]


def station(i, t):
    a, b = SIDES[max(0, i - 1)] if t == 0 else SIDES[i], SIDES[min(len(SIDES) - 1, i + 1)] if t == 1 else SIDES[i]
    n = (a + b).normalized()
    stretch = 1.0 / max(0.5, n.dot(SIDES[i]))
    return path[i].lerp(path[i + 1], t), n * stretch


def band(soup, p0, n0, p1, n1, o0, o1, y0, y1, color, under=None):
    soup.begin()
    q = [p0 + n0 * o0, p0 + n0 * o1, p1 + n1 * o1, p1 + n1 * o0]
    top = [x + V(0, y1, 0) for x in q]
    bot = [x + V(0, y0, 0) for x in q]
    mid = sum(top + bot, Vector((0, 0, 0))) / 8
    soup.face(top, color, away=mid)
    soup.face(bot, under or color, away=mid)
    for i in range(4):
        k = (i + 1) % 4
        soup.face([bot[i], bot[k], top[k], top[i]], under or color, away=mid)


half = WIDTH / 2
for seg in range(len(path) - 1):
    a, na = station(seg, 0)
    b, nb = station(seg, 1)
    run = flat(b - a).length
    rise = b.y - a.y
    band(solid, a, na, b, nb, -half - 0.3, half + 0.3, -0.6, 0.0, STONE)
    if abs(rise) > 0.1:
        steps = round(abs(rise) / 0.17)
        for s in range(steps):
            p0, m0 = station(seg, s / steps)
            p1, m1 = station(seg, (s + 1) / steps)
            y = p1.y + 0.04
            p0, p1 = V(p0.x, y, p0.z), V(p1.x, y, p1.z)
            band(built, p0, m0, p1, m1, -half, half, -0.5, 0.0, mix(STONE, STONE_PALE, random.Random(700 + s).random()), STONE_DEEP)
    else:
        slabs = max(1, round(run / 1.4))
        for s in range(slabs):
            p0, m0 = station(seg, s / slabs)
            p1, m1 = station(seg, (s + 1) / slabs)
            band(built, p0, m0, p1, m1, -half, half, -0.5, 0.0 + 0.004 * (s % 2), mix(STONE, STONE_PALE, random.Random(800 + s + seg * 20).random()), STONE_DEEP)

    parts = max(2, round(run / 2.6))
    for s in range(parts + 1):
        p, n = station(seg, s / parts)
        r = random.Random(900 + seg * 30 + s)
        clear = abs(rise) / run * 2.3
        if seg == 0 or (seg == 1 and s < parts):
            rocks.rock(p + n * 2.9 + V(0, -3.4 - r.random() - clear, -1.0), 2.5, 2.6, 2.5, mix(ROCK_DARK, ROCK, r.random() * 0.5), 950 + seg * 30 + s)
    if seg > 2:
        continue
    start = 0.14 if seg == 0 else 0.0
    for s in range(parts):
        t0 = start + (1 - start) * s / parts
        t1 = start + (1 - start) * (s + 1) / parts
        if seg == 2 and s == parts - 1:
            break
        p0, n0 = station(seg, t0)
        p1, n1 = station(seg, t1)
        band(solid, p0, n0, p1, n1, half, half + 0.45, -0.5, CLEAR - 0.5, STONE_WARM)
        band(solid, p0, n0, p1, n1, -half - 0.4, -half, -0.5, 0.55, STONE_WARM)
        arc = [(half + 0.45, CLEAR - 0.5), (half * 0.55, CLEAR + 0.1), (0.0, CLEAR + 0.28), (-half * 0.55, CLEAR + 0.1), (-half - 0.3, CLEAR - 0.5)]
        for k in range(len(arc) - 1):
            (o0, y0), (o1, y1) = arc[k], arc[k + 1]
            q = [p0 + n0 * o0 + V(0, y0, 0), p0 + n0 * o1 + V(0, y1, 0), p1 + n1 * o1 + V(0, y1, 0), p1 + n1 * o0 + V(0, y0, 0)]
            solid.face(q, STONE, toward=sum(q, Vector((0, 0, 0))) / 4 + V(0, -1, 0))
        post = p0 - n0 * (half + 0.2)
        built.lathe(post, [(0.35, -0.5, STONE_WARM), (0.35, 0.66, STONE_WARM), (0.27, 0.7, STONE), (0.25, 0.8, STONE), (0.22, 1.7, STONE_PALE), (0.2, CLEAR - 1.05, STONE_PALE), (0.25, CLEAR - 1.0, STONE_PALE), (0.25, CLEAR - 0.52, STONE_PALE)], 14, 0.02, 1000 + s, degrees=40.0)
        solid.lathe(post, [(0.3, -0.5, STONE), (0.3, CLEAR - 0.35, STONE)], 7)
        glow.rock(p0 + n0 * (half - 0.08) + V(0, 1.9, 0), 0.13, 0.19, 0.13, LIGHT, 1100 + s, None, 12, 8, 0.0)


def stations(first, last, spacing):
    out = []
    for seg in range(int(first), math.ceil(last)):
        t0, t1 = max(0.0, first - seg), min(1.0, last - seg)
        count = max(1, round(flat(path[seg + 1] - path[seg]).length * (t1 - t0) / spacing))
        out += [station(seg, t0 + (t1 - t0) * k / count) for k in range(0 if not out else 1, count + 1)]
    return out


def sweep(soup, line, section, tint, hub, closed=False, degrees=60.0):
    soup.begin(degrees)
    rows, colors = [], []
    for k, (p, n) in enumerate(line):
        spots = section(k, p)
        rows.append([p + n * o + V(0, y, 0) for o, y in spots])
        colors.append([tint(q, m / (len(spots) - 1)) for m, q in enumerate(rows[-1])])
    for k in range(len(rows) - 1):
        middle = (line[k][0] + line[k + 1][0]) * 0.5 + (line[k][1] + line[k + 1][1]) * 0.5 * hub[0] + V(0, hub[1], 0)
        soup.grid(rows[k:k + 2], colors[k:k + 2], away=middle, closed=closed)
    return rows


COVER = 2.0 + 2.0 / 3.0
ROOF_N = 12


def roof_under(k, p):
    return [(half + 0.45 + (-2 * half - 1.05) * m / ROOF_N, CLEAR - 0.5 + 0.78 * math.sin(PI * m / ROOF_N)) for m in range(ROOF_N + 1)]


def roof_over(k, p):
    wave = 0.16 * nz(p, 0.4)
    body = [(half + 0.62 + (-2 * half - 1.44) * m / ROOF_N, CLEAR - 0.22 + (0.92 + wave) * math.sin(PI * m / ROOF_N) ** 0.75) for m in range(ROOF_N + 1)]
    return [(half + 0.5, CLEAR - 0.52)] + body + [(-half - 0.84, CLEAR - 0.42), (-half - 0.74, CLEAR - 0.55), (-half - 0.55, CLEAR - 0.52)]


def roof_tint(p, t):
    return mix(mix(ROCK_DARK, ROCK, 0.6 + nz(p, 0.3)), GRASS, min(t, 1 - t) * 6.0 - 0.7 + 0.8 * nz(p, 0.35))


def skirt(k, p):
    deep = 2.9 + 1.3 * nz(p, 0.23)
    wide = half + 0.85 + 0.5 * nz(p + V(7, 3, 1), 0.3)
    body = [(math.cos(PI * m / 12) * wide, -0.5 - math.sin(PI * m / 12) ** 0.7 * deep) for m in range(13)]
    return [(0.0, -0.3), (half + 0.3, -0.3), (wide - 0.18, -0.34)] + body + [(0.18 - wide, -0.34), (-half - 0.3, -0.3), (0.0, -0.3)]


def skirt_tint(p, t):
    return mix(mix(ROCK_DARK, ROCK, 0.6 + 1.1 * nz(p, 0.2)), EARTH, math.sin(PI * t) * 0.45)


def wall_side(k, p):
    return [(half, -0.5), (half, 0.9), (half, CLEAR - 0.4), (half + 0.45, CLEAR - 0.4), (half + 0.45, -0.5)]


def parapet(k, p):
    return [(-half, -0.5), (-half, 0.45), (-half - 0.06, 0.56), (-half - 0.2, 0.6), (-half - 0.34, 0.56), (-half - 0.4, 0.45), (-half - 0.4, -0.5)]


def beam(k, p):
    return [(-half + 0.06, CLEAR - 0.78), (-half + 0.12, CLEAR - 0.68), (-half + 0.12, CLEAR - 0.02), (-half - 0.46, CLEAR - 0.32), (-half - 0.5, CLEAR - 0.68), (-half - 0.44, CLEAR - 0.78)]


covered = stations(0.14, COVER, 0.8)
sweep(built, covered, roof_under, lambda p, t: mix(WALL_LOW, STONE, abs(t - 0.5) * 1.4), (0.0, CLEAR + 1.5), degrees=180.0)
built.limit[built.part] = -1.1
sweep(rocks, covered, roof_over, roof_tint, (0.0, CLEAR - 0.15), degrees=180.0)
sweep(far, stations(0.14, COVER, 5.0), roof_over, roof_tint, (0.0, CLEAR - 0.15), degrees=180.0)
sweep(built, covered, wall_side, lambda p, t: mix(WALL_LOW, STONE, t), (half + 0.22, 1.2), True)
sweep(built, covered, parapet, lambda p, t: STONE, (-half - 0.2, 0.1), True)
sweep(built, covered, beam, lambda p, t: STONE_PALE, (-half - 0.18, CLEAR - 0.5), True)
sweep(rocks, stations(0.0, 3.6, 0.9), skirt, skirt_tint, (0.0, -0.6), degrees=180.0)
for (p, n), way_out in ((covered[0], -1), (covered[-1], 1)):
    at = 0 if way_out < 0 else -1
    over = [p + n * o + V(0, y, 0) for o, y in roof_over(at, p)[1:ROOF_N + 2]]
    under = [p + n * o + V(0, y, 0) for o, y in roof_under(at, p)]
    d = flat(covered[1][0] - covered[0][0]) if at == 0 else flat(covered[-1][0] - covered[-2][0])
    rocks.begin()
    rocks.grid([over, under], [[ROCK] * (ROOF_N + 1), [STONE] * (ROOF_N + 1)], away=p + V(0, CLEAR, 0) - d.normalized() * way_out)

top = path[0]
entry = V(top.x + 1.6, top.y, top.z - 1.4)
ahead = flat(path[1] - path[0]).normalized()
seaward = V(0.56, 0, 0.83)
loop = []
for i in range(32):
    a = TAU * i / 32
    p = entry + V(math.cos(a), 0, math.sin(a)) * 3.2
    over = (p - top).dot(ahead)
    if over > 0:
        p -= ahead * over
    loop.append((p.x, p.z))
for again in range(2):
    loop = [((loop[i - 1][0] + loop[i][0] * 2 + loop[(i + 1) % 32][0]) / 4, (loop[i - 1][1] + loop[i][1] * 2 + loop[(i + 1) % 32][1]) / 4) for i in range(32)]
built.slab(loop, top.y - 0.9, top.y, STONE_PALE, STONE, 0.2)
solid.slab(loop, top.y - 0.9, top.y, STONE)
rocks.begin(180.0)
rows, colors = [], []
hub = entry - seaward * 3.4
for j in range(8):
    t = j / 7
    ring_now = []
    for x, z in loop:
        d = flat(V(x, 0, z) - entry).normalized()
        q = (V(x, 0, z) + d * 0.35 * math.sin(PI * min(1.0, t * 1.6))).lerp(flat(hub), t ** 1.7)
        q.y = top.y - 0.35 - 6.0 * t
        ring_now.append(q + V(nz(q, 0.3), 0, nz(q + V(5, 0, 0), 0.3)) * 0.7 * math.sin(PI * t))
    rows.append(ring_now)
    colors.append([mix(mix(ROCK_DARK, ROCK, 0.65 + nz(q, 0.25)), EARTH, t * 0.6) for q in ring_now])
for j in range(7):
    rocks.grid(rows[j:j + 2], colors[j:j + 2], away=entry.lerp(hub, ((j + 0.5) / 7) ** 1.7) + V(0, -0.35 - 6.0 * (j + 0.5) / 7, 0), closed=True)
for i in range(0, 32, 2):
    p = V(loop[i][0], top.y, loop[i][1])
    d = flat(p - entry).normalized()
    if d.dot(seaward) < 0.1 or (p - top).dot(ahead) > -0.55:
        continue
    r = random.Random(1250 + i)
    spot = p - d * 0.38
    tall = r.uniform(0.42, 0.56)
    built.rock(spot + V(0, tall * 0.45, 0), 0.46, tall * 0.62, 0.42, mix(STONE, STONE_PALE, r.random()), 1250 + i)
    solid.lathe(spot, [(0.44, -0.1, STONE), (0.44, tall, STONE)], 7)
cobbles = [(TAU * 20.3 / 32, 0.7 + 0.5 * k) for k in range(6)] + [(TAU * 31.5 / 32, 0.7 + 0.5 * k) for k in range(5)] + [(TAU * a / 32, None) for a in (15.2, 16.2, 17.2, 18.2, 19.2)]
for i, (a, reach) in enumerate(cobbles):
    r = random.Random(1400 + i)
    d = V(math.cos(a), 0, math.sin(a))
    if reach is None:
        reach = 0.0
        while reach < 3.1 and (entry + d * (reach + 0.1) - top).dot(ahead) < 0:
            reach += 0.1
    size = r.uniform(0.24, 0.34)
    built.rock(entry + d * reach + V(r.uniform(-0.08, 0.08), 0.02, r.uniform(-0.08, 0.08)), size, 0.11, size * 0.85, mix(STONE, STONE_PALE, r.random()), 1400 + i, None, 12, 6)
for side in (-1, 1):
    p, n = station(0, 0.14)
    post = p + n * side * (half + 0.35)
    built.lathe(post, [(0.5, -0.6, STONE_WARM), (0.5, 1.15, STONE_WARM), (0.42, 1.21, STONE), (0.38, 1.4, STONE), (0.34, CLEAR - 0.42, STONE_PALE), (0.46, CLEAR - 0.35, STONE_PALE), (0.48, CLEAR - 0.29, STONE_PALE), (0.48, CLEAR - 0.05, STONE_PALE), (0.42, CLEAR + 0.03, STONE_PALE), (0.25, CLEAR + 0.12, STONE_PALE), (0.02, CLEAR + 0.16, STONE_PALE)], 18, 0.02, 1300 + side, degrees=40.0)
    for k in range(9 if side > 0 else 0):
        r = random.Random(1500 + k + side * 20)
        a = TAU * k / 9
        at = post + V(math.cos(a), 0, math.sin(a)) * 0.6
        if (at - p).dot(n * side) < half + 0.12:
            continue
        built.rock(V(at.x, top.y - 0.04, at.z), r.uniform(0.2, 0.27), 0.15, r.uniform(0.18, 0.24), mix(STONE, STONE_PALE, r.random()), 1500 + k + side * 20, None, 12, 6)
    spot = p + n * side * (half + 1.15) - ahead * 0.2
    rocks.rock(V(spot.x, top.y + 0.05, spot.z), 0.62, 0.55, 0.6, ROCK, 1320 + side, GRASS)
    solid.lathe(post, [(0.42, -0.4, STONE), (0.42, CLEAR, STONE)], 7)

core = V(*CORE)
for soup in (built, solid):
    soup.lathe(core, [(3.0, 0.0, STONE_WARM), (2.9, 0.16, STONE_PALE)], 40)
    soup.lathe(core, [(1.7, 0.1, STONE_DEEP), (1.35, 0.45, STONE_WARM), (1.1, 0.75, STONE), (1.3, 0.95, STONE_PALE)], 24)
for i in range(7):
    a = TAU * i / 7
    glow.rock(core + V(math.cos(a) * 1.65, 2.75 + 0.35 * math.sin(a * 2), math.sin(a) * 1.65), 0.1, 0.16, 0.1, LIGHT_SOFT, 20 + i, None, 12, 8, 0.0)


def ring(soup, at, r0, r1, a0, a1, y, color, seg):
    soup.begin()
    for i in range(seg):
        a, b = a0 + (a1 - a0) * i / seg, a0 + (a1 - a0) * (i + 1) / seg
        q = [at + V(math.cos(t) * r, y, math.sin(t) * r) for t, r in ((a, r0), (a, r1), (b, r1), (b, r0))]
        soup.face(q, color, toward=q[0] + V(0, 5, 0))


ring(glow, core, 3.3, 3.42, 0, TAU, 0.02, LIGHT_SOFT, 64)
ring(glow, core, 5.6, 5.68, 0, TAU, 0.02, LIGHT_SOFT, 80)
for i in range(8):
    a = TAU * (i + 0.5) / 8
    d = V(math.cos(a), 0, math.sin(a))
    s = V(-d.z, 0, d.x) * 0.045
    q = [core + d * 3.42 - s, core + d * 3.42 + s, core + d * 5.6 + s, core + d * 5.6 - s]
    glow.face([p + V(0, 0.02, 0) for p in q], LIGHT_SOFT, toward=core + V(0, 9, 0))

helm = V(CX, FLOOR, 113.2)
pivot = helm + V(0, 0, -3.4)


def arc_band(soup, r0, r1, a0, a1, y0, y1, color, seg):
    soup.begin()
    for i in range(seg):
        a, b = a0 + (a1 - a0) * i / seg, a0 + (a1 - a0) * (i + 1) / seg
        foot = [pivot + V(math.cos(t) * r, 0, math.sin(t) * r) for t, r in ((a, r0), (a, r1), (b, r1), (b, r0))]
        top = [q + V(0, y1, 0) for q in foot]
        bot = [q + V(0, y0, 0) for q in foot]
        mid = sum(top + bot, Vector((0, 0, 0))) / 8
        soup.face(top, color, away=mid)
        soup.face(bot, color, away=mid)
        sides = [(0, 3), (1, 2)] + ([(0, 1)] if i == 0 else []) + ([(3, 2)] if i == seg - 1 else [])
        for m, n in sides:
            soup.face([bot[m], bot[n], top[n], top[m]], color, away=mid)


for soup in (built, solid):
    arc_band(soup, 3.2, 3.62, PI / 2 - 0.55, PI / 2 + 0.55, 0.0, 0.14, STONE_DEEP, 14)
    arc_band(soup, 3.28, 3.54, PI / 2 - 0.5, PI / 2 + 0.5, 0.14, 0.86, STONE_WARM, 14)
arc_band(solid, 3.08, 3.74, PI / 2 - 0.57, PI / 2 + 0.57, 0.86, 1.04, STONE_PALE, 16)
turns = [-math.cos(PI * k / 28) for k in range(29)]
desk, spine = [], []
for t in turns:
    a = PI / 2 + 0.62 * t
    wide = max(0.02, 0.34 * min(1.0, math.sqrt(max(0.0, 1 - (max(0.0, abs(t) - 0.85) / 0.15) ** 2))))
    out = V(math.cos(a), 0, math.sin(a))
    spine.append(pivot + out * 3.41 + V(0, 0.95, 0))
    desk.append([spine[-1] + out * o * wide + V(0, y, 0) for o, y in ((-0.86, -0.09), (0.86, -0.09), (1.0, -0.04), (1.0, 0.04), (0.86, 0.09), (-0.86, 0.09), (-1.0, 0.04), (-1.0, -0.04))])
built.begin(70.0)
for k in range(28):
    built.grid(desk[k:k + 2], [[STONE_PALE] * 8] * 2, away=(spine[k] + spine[k + 1]) * 0.5, closed=True)
for i in range(5):
    a = PI / 2 + (i - 2) * 0.2
    size = 0.19 if i == 2 else 0.12
    glow.rock(pivot + V(math.cos(a) * 3.41, 1.05, math.sin(a) * 3.41), size, size * 0.45, size, LIGHT if i == 2 else LIGHT_SOFT, 40 + i, None, 14, 8, 0.0)

table = V(CX - 7.0, FLOOR, 111.0)
for soup in (built, solid):
    soup.lathe(table, [(1.3, 0.0, STONE_DEEP), (0.9, 0.3, STONE_WARM), (0.8, 0.7, STONE_WARM), (2.0, 0.82, STONE), (2.05, 1.0, STONE_PALE)], 28)
ring(built, table, 0.0, 1.82, 0, TAU, 1.012, col("#8FB8B4"), 40)

isles = json.load(open(os.path.join(ROOT, "game", "assets", "models", "islands", "isles.json"), encoding="utf-8"))["isles"]
tints = {"wetland": GRASS, "windland": col("#C3CE86"), "caveland": col("#9C8C7C"), "coldland": col("#EEF2F1")}
marks = [(0.0, 0.0, 100.0, GRASS)] + [(i["center"][0], i["center"][2], i["radius"], tints[i["id"]]) for i in isles]
span = max(math.hypot(x, z) for x, z, r, c in marks)
for k, (x, z, rad, tint) in enumerate(marks):
    at = table + V(x / span * 1.45, 1.02, z / span * 1.45)
    size = 0.09 + rad / 100.0 * 0.22
    built.lathe(at, [(size * 0.35, 0.02, ROCK_DARK), (size, 0.14, ROCK), (size * 0.96, 0.19, tint), (size * 0.4, 0.25, tint)], 14, 0.04, 50 + k, 0.12)
    if k == 0:
        glow.rock(at + V(0, 0.36, 0), 0.05, 0.08, 0.05, LIGHT, 60, None, 10, 6, 0.0)

for i, (x, z, s) in enumerate(((27.6, 111.0, 1.0), (28.6, 112.6, 0.6), (12.0, 114.6, 0.7), (25.6, 106.4, 0.8), (7.6, 117.6, 0.75))):
    base = V(x, FLOOR, z)
    for soup in (built, solid):
        soup.lathe(base, [(0.44 * s, 0.0, STONE_DEEP), (0.55 * s, 0.08 * s, col("#A87556")), (0.67 * s, 0.22 * s, col("#B8805F")), (0.72 * s, 0.38 * s, col("#B8805F")), (0.7 * s, 0.56 * s, col("#C28A66")), (0.66 * s, 0.7 * s, col("#C28A66"))], 26, 0.02)
    built.rock(base + V(0, 0.95 * s, 0), 0.72 * s, 0.45 * s, 0.72 * s, col("#86A862"), 70 + i)

counts = {
    "rocks": rocks.ship("core_rocks", "zone_rock"),
    "built": built.ship("core_built", "zone_plain"),
    "far": far.ship("core_far", "zone_rock"),
    "glow": glow.ship("core_glow", "zone_glow"),
    "solid": solid.ship("core_solid", "zone_plain"),
}
info = {"floor": FLOOR, "opening": IN_R * 2, "ceiling": IN_H, "path": [list(p) for p in STAIR], "entry": list(entry),
        "core": list(CORE), "terrace": [CX, FLOOR, FRONT + TER_D * 0.5], "table": list(table)}
json.dump(info, open(os.path.join(OUT, "core_room.json"), "w", encoding="utf-8"), indent=1)
print("CORE_ROOM", counts)
