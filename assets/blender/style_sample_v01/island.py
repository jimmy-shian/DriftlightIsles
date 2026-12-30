import os
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from kit import *
from mathutils.geometry import delaunay_2d_cdt
import traveler

TAU = 2 * math.pi
RND = random.Random(24)
SOFT = "--" in sys.argv and sys.argv[sys.argv.index("--") + 1] == "D"

CLIFF = [(-116, 2), (-84, 4), (-73, 16), (-60, 30), (-36, 38), (-24, 45), (-10, 47), (6, 46), (16, 50), (24, 62), (28, 80), (34, 118)]
PLATEAU = CLIFF + [(-40, 140), (-140, 100)]
POND = [(2 + 27 * math.cos(a) * (1 + .10 * math.sin(3 * a + 1)), 22 + 20 * math.sin(a) * (1 + .08 * math.sin(2 * a))) for a in [TAU * i / 44 for i in range(44)]]
STREAM = [(-6, 8), (-13, 0), (-15, -10), (-13, -21), (-15, -32), (-21, -42), (-29, -52), (-33, -63), (-31, -76), (-33, -99)]


def flow(ps, n=4):
    out = []
    for i in range(len(ps) - 1):
        a, b, c, d = (Vector(ps[max(0, min(len(ps) - 1, i + k))]) for k in (-1, 0, 1, 2))
        for k in range(n):
            t = k / n
            q = .5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
            out.append((q.x, q.y))
    return out + [ps[-1]]


if SOFT:
    STREAM = flow(STREAM)
TERR = (68, 34)
STEPS = [(41, 1.6), (34, 4.0), (27, 6.4), (20, 8.8), (13, 11.2)]
ALTAR = (31, -8)
NEAR_INK = 34.0
ARCH = (-46.5, 32.4)
ARCH_RZ = 0.32
FALL = (-3, 46.6)
BRIDGE = (-21, -42)
COURT = (-41.5, 19)


def sstep(a, b, x):
    t = max(0, min(1, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def seg_dist(p, a, b):
    ax, ay = a
    dx, dy = b[0] - ax, b[1] - ay
    t = max(0, min(1, ((p[0] - ax) * dx + (p[1] - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(p[0] - ax - dx * t, p[1] - ay - dy * t)


def line_dist(p, pts):
    return min(seg_dist(p, pts[i], pts[i + 1]) for i in range(len(pts) - 1))


def inside(p, poly):
    r = False
    for i in range(len(poly)):
        a, b = poly[i - 1], poly[i]
        if (a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0]:
            r = not r
    return r


def nz(x, y, f, k=0.0):
    return noise.noise(Vector((x * f, y * f, k)))


def radius(a):
    v = Vector((math.cos(a), math.sin(a), 0))
    return 101 + 9 * noise.noise(v * 1.4 + Vector((3, 1, 0))) + 5 * noise.noise(v * 4.2)


def cliff_d(p):
    d = line_dist(p, CLIFF)
    return d if inside(p, PLATEAU) else -d


def water_d(p):
    dp = line_dist(p, POND + POND[:1])
    dp = -dp if inside(p, POND) else dp
    return min(dp, line_dist(p, STREAM) - 3.4)


def terr_r(x, y):
    dx, dy = x - TERR[0], y - TERR[1]
    return math.hypot(dx, dy) * (1 + .06 * math.sin(3 * math.atan2(dy, dx) + .6))


def height(x, y):
    p = (x, y)
    h = 2.3 + 1.7 * nz(x, y, .028) + .5 * nz(x, y, .09, 4)
    h += 5.5 * math.exp(-((x - 44) ** 2 + (y + 58) ** 2) / 560)
    h += 4.0 * math.exp(-((x + 62) ** 2 + (y + 38) ** 2) / 420)
    h += 2.6 * math.exp(-((x - 4) ** 2 + (y + 72) ** 2) / 260)
    r = terr_r(x, y)
    for k, (rad, top) in enumerate(STEPS):
        if r < rad:
            h = top + 1.6 + .25 * nz(x, y, .12, k)
    for c, rad, lv in ((ALTAR, 15, 2.0), (COURT, 11, 2.2), (BRIDGE, 13, 1.7)):
        d = math.hypot(x - c[0], y - c[1])
        k = 1 - sstep(rad * .7, rad * 1.35, d)
        if r >= STEPS[0][0]:
            h = h * (1 - k) + lv * k
    d = cliff_d(p)
    if d > 0:
        top = 22 + 2.5 * nz(x, y, .05, 9) + 5 * sstep(30, 62, d)
        ft = math.hypot(x - FALL[0], y - FALL[1])
        top = top * sstep(3, 9, ft) + 20.5 * (1 - sstep(3, 9, ft))
        return h + (top - h) * sstep(0, 3.2, d)
    w = water_d(p)
    if w < 5:
        h = -1.8 + (max(h, 1.0) + 1.8) * sstep(-3, 3.2, w)
    return h


def terrain():
    outline = [(math.cos(a) * radius(a), math.sin(a) * radius(a)) for a in [TAU * i / 110 for i in range(110)]]
    pts, edges = [], []

    def loop(ps, closed=True):
        b = len(pts)
        pts.extend(ps)
        n = len(ps)
        edges.extend((b + i, b + (i + 1) % n) for i in range(n if closed else n - 1))

    loop(outline)
    keep = lambda p: math.hypot(*p) < radius(math.atan2(p[1], p[0])) - 1.6
    guides = []
    for rad, _ in STEPS:
        for e in (-.35, .35):
            guides.append([(TERR[0] + math.cos(a) * (rad + e) / (1 + .06 * math.sin(3 * a + .6)), TERR[1] + math.sin(a) * (rad + e) / (1 + .06 * math.sin(3 * a + .6))) for a in [TAU * i / 60 for i in range(60)]])
    for g in guides:
        pts.extend(p for p in g if keep(p) and cliff_d(p) < -1 and water_d(p) > 4)
    bank = []
    for i, p in enumerate(POND):
        d = (Vector(p) - Vector((2, 22))).normalized()
        bank += [(p[0] + d.x * e, p[1] + d.y * e) for e in (-3.0, .2, 1.8, 3.4)]
    for i in range(len(STREAM) - 1):
        a, b = Vector(STREAM[i]), Vector(STREAM[i + 1])
        sd = Vector((-(b - a).y, (b - a).x)).normalized()
        nn = max(2, int((b - a).length / 2.6))
        for k in range(nn):
            q = a.lerp(b, k / nn)
            bank += [(q.x + sd.x * e, q.y + sd.y * e) for e in (-6.8, -5.2, -3.6, 0, 3.6, 5.2, 6.8)]
    for p in bank:
        if keep(p) and cliff_d(p) < -1 and all(math.hypot(p[0] - q[0], p[1] - q[1]) > .9 for q in pts):
            pts.append(p)
    for i in range(len(CLIFF) - 1):
        a, b = Vector(CLIFF[i]), Vector(CLIFF[i + 1])
        n = Vector((-(b - a).y, (b - a).x)).normalized()
        for k in range(max(2, int((b - a).length / 4))):
            q = a.lerp(b, k / max(2, int((b - a).length / 4)))
            for off in (-.2, 1.3, 2.2, 3.4):
                w = q + n * off
                if keep(w):
                    pts.append((w.x, w.y))
    base = [Vector(p) for p in pts]
    grid = {}
    for p in pts:
        grid.setdefault((int(p[0] // 3), int(p[1] // 3)), []).append(p)
    s = 3.3
    for j in range(-40, 41):
        for i in range(-40, 41):
            x = (i + .5 * (j % 2)) * s + RND.uniform(-.9, .9)
            y = j * s * .87 + RND.uniform(-.9, .9)
            if not keep((x, y)):
                continue
            c = (int(x // 3), int(y // 3))
            near = [q for u in (-1, 0, 1) for w in (-1, 0, 1) for q in grid.get((c[0] + u, c[1] + w), ())]
            if any(math.hypot(q[0] - x, q[1] - y) < 1.5 for q in near):
                continue
            pts.append((x, y))
    v2, _, tris, *_ = delaunay_2d_cdt([Vector(p) for p in pts], edges, [list(range(len(outline)))], 1, 1e-4)
    verts = [(p.x, p.y, height(p.x, p.y)) for p in v2]
    cols, faces = [], []
    for t in tris:
        a, b, c = (Vector(verts[i]) for i in t)
        n = (b - a).cross(c - a)
        if n.z < 0:
            t, n = tuple(reversed(t)), -n
        n.normalize()
        m = (a + b + c) / 3
        w = water_d((m.x, m.y))
        if n.z < .66:
            if m.z > 5 and cliff_d((m.x, m.y)) > -1:
                col = RND.choice(["rock", "rock", "rock_light", "rock_dark"])
            else:
                col = RND.choice(["rock_light", "rock", "stone"])
        elif w < 1.1:
            col = "rock_light"
        else:
            k = nz(m.x, m.y, .05, 2) + .3 * nz(m.x, m.y, .3, 5)
            col = "grass_light" if k > .22 else "grass_dark" if k < -.25 else "grass"
        faces.append(tuple(t))
        cols.append(col)
    top = Shape().add(verts, faces, cols)

    prof = [(1.0, 0, "lip"), (1.004, -1.8, "lip"), (.985, -2.4, "rock_light"), (.99, -7, "rock_light"), (.965, -8.2, "rock_dark"),
            (.98, -13, "rock_light"), (.945, -14.5, "rock"), (.95, -22, "rock"), (.90, -24, "rock_dark"), (.875, -33, "rock"),
            (.80, -36, "rock_dark"), (.74, -48, "rock"), (.60, -58, "rock"), (.42, -72, "rock_dark"), (.20, -86, "rock"), (.03, -99, "rock_dark")]
    n = len(outline)
    v, f, c = [], [], []
    for j, (k, z, _) in enumerate(prof):
        for i, (x, y) in enumerate(outline):
            a = math.atan2(y, x)
            depth = -z / 100
            rib = (.16 * noise.noise(Vector((math.cos(a) * 7, math.sin(a) * 7, z * .035))) + .07 * noise.noise(Vector((math.cos(a) * 16, math.sin(a) * 16, z * .09)))) * min(1, max(0, -z - 2) / 14) if SOFT else 0
            crag = 1 + (.22 * depth + .02 * (j > 1)) * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, z * .03))) + ((.012 if SOFT else .028) if j > 1 else 0) * RND.uniform(-1, 1)
            zz = height(x, y) if j == 0 else max(height(x, y), 0) * (1 if j < 4 else .5 if j < 8 else 0) + z * (1 + .35 * depth * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, 7)))) + (RND.uniform(-.8, .8) if j > 1 else 0)
            v.append((x * k * (crag + rib), y * k * (crag + rib), zz))
    for j in range(len(prof) - 1):
        for i in range(n):
            q = (i + 1) % n
            a, b, d, e = j * n + i, j * n + q, (j + 1) * n + q, (j + 1) * n + i
            f += [(a, e, d, b)] if SOFT else [(a, e, d), (a, d, b)] if (i + j) % 2 else [(a, e, b), (b, e, d)]
            col = prof[j + 1][2]
            if col == "lip" and v[a][2] > 12:
                col = "rock"
            c += [col] if SOFT else [col, col]
    f.append(tuple((len(prof) - 1) * n + i for i in reversed(range(n))))
    c.append("rock_dark")
    return top, Shape().add(v, f, c), outline


def rock_shape(seed, col, tall=1.0):
    s = ico(1, col, .75, seed, (1, .85, .75 * tall), 1.1)
    r = random.Random(seed)
    s.c = [r.choice([col, col, "rock_light" if col == "rock" else "stone_light", "rock_dark"]) for _ in s.f]
    return s


def soft_pillar(seed, col, cap, root=()):
    n = 22
    prof = [(1.06, -.12), (1.03, .02), (.96, .12), (.93, .24), (.97, .30), (.88, .36), (.84, .50), (.88, .57), (.78, .63), (.74, .76), (.79, .83), (.74, .90), (.66, .945), (.46, .975), (.20, .985)]
    prof = list(root) + prof[1 if root else 0:]
    v, f, c = [], [], []
    k0 = seed * 5.3
    for j, (rad, z) in enumerate(prof):
        for i in range(n):
            a = TAU * i / n
            d = Vector((math.cos(a), math.sin(a), 0))
            lobe = .42 * noise.noise(d * 1.1 + Vector((k0, 0, z * .7))) + .26 * noise.noise(d * 2.6 + Vector((0, k0, z * 1.1))) + .10 * noise.noise(d * 5 + Vector((k0, k0, z * 5)))
            q = rad * (1 + lobe)
            tilt = .07 * noise.noise(d * 1.2 + Vector((k0, 3, 0))) if z > .1 else 0
            v.append((d.x * q + .10 * z * z, d.y * q, z + tilt))
    for j in range(len(prof) - 1):
        for i in range(n):
            m = (i + 1) % n
            f.append((j * n + i, j * n + m, (j + 1) * n + m, (j + 1) * n + i))
            t = noise.noise(Vector((math.cos(TAU * i / n) * .8, math.sin(TAU * i / n) * .8, prof[j][1] * 7 + k0)))
            c.append("grass" if cap and prof[j][1] >= .89 else "rock_light" if t > .16 else "rock_dark" if t < -.2 else col)
    f.append(tuple((len(prof) - 1) * n + i for i in range(n)))
    c.append("grass" if cap else col)
    f.append(tuple(reversed(range(n))))
    c.append(col)
    return Shape().add(v, f, c)


def pillar(seed, col="rock", sides=7, cap=True):
    if SOFT:
        return soft_pillar(seed, col, cap)
    r = random.Random(seed)
    prof = [(1.0, -.12), (1.02, .1), (.9, .34), (.84, .36), (.74, .66), (.62, .70), (.42, .93), (.12, 1.0)]
    s = ring_solid(prof, sides, col, .13, seed)
    s.c = []
    for j in range(len(prof) - 1):
        for i in range(sides):
            s.c.append(r.choice([col, col, "rock_light", "rock_dark"]) if j < 6 else ("grass" if cap else col))
    s.c += [col, "grass" if cap else col]
    s.v = [(x + .16 * z * z, y, z) for x, y, z in s.v]
    return s


def pine(seed):
    s = ring_solid([(.22, 0), (.16, 1.6)], 6, "trunk")
    r = random.Random(seed)
    for k in range(4):
        rad, z = 1.75 - k * .38, 1.1 + k * 1.35
        c = ring_solid([(rad * .5, z + .10), (rad, z - .05), (rad * .92, z + .35), (rad * .48, z + 1.2), (.16, z + 2.1), (.05, z + 2.3)] if SOFT else [(rad, z), (.12, z + 2.15)], 8, "pine", .10, seed * 9 + k, phase=r.random())
        c.c = [r.choice(["pine", "pine", "pine_dark", "leaf_dark"]) for _ in c.f]
        s.merge(c)
    return s


def shaded(b, cols, r):
    if not SOFT:
        return [r.choice(cols) for _ in b.f]
    order = {"pink": ("pink", "pink", "pink_light")}.get(cols[0], ("leaf_dark", "leaf", "grass_light"))
    top = max(p[2] for p in b.v)
    out = []
    for f in b.f:
        z = sum(b.v[i][2] for i in f) / len(f) / top + r.uniform(-.25, .25)
        out.append(order[0] if z < -.15 else order[1] if z < .55 else order[2])
    return out


def leafy(seed, cols, blobs=9, spread=1.6, trunk=2.6):
    r = random.Random(seed)
    blobs = blobs + 5 if SOFT else blobs
    s = ring_solid([(.36, -.2), (.24, trunk * .5), (.18, trunk + .6)], 6, "trunk", .08, seed)
    for k in range(blobs):
        a = TAU * k / max(1, blobs - 1) + r.random()
        d = 0 if k == 0 else spread * r.uniform(.7, 1)
        rad = 1.5 if k == 0 else r.uniform(.62, 1.12) if SOFT else r.uniform(.8, 1.25)
        b = ico((4 if "pink" in cols else 3) if SOFT else 2, cols[0], .24 if SOFT else .42, seed * 5 + k, (rad, rad, rad * .82), 1.7 if SOFT else 1.3)
        b.c = shaded(b, cols, r)
        s.merge(b, trs(math.cos(a) * d, math.sin(a) * d, trunk + (1.6 if k == 0 else r.uniform(.2, 1.7))))
    return s


def bush(seed, cols):
    s = Shape()
    r = random.Random(seed)
    for k in range(3):
        b = ico(3 if SOFT else 1, cols[0], .3 if SOFT else .4, seed + k, (.62, .62, .5))
        b.c = shaded(b, cols, r)
        s.merge(b, trs(r.uniform(-.55, .55), r.uniform(-.55, .55), .25))
    return s


def strip_band(rows, cols_n, fn, color_fn):
    v, f, c = [], [], []
    for j in range(rows + 1):
        for i in range(cols_n + 1):
            v.append(fn(i / cols_n, j / rows))
    w = cols_n + 1
    for j in range(rows):
        for i in range(cols_n):
            f.append((j * w + i, (j + 1) * w + i, (j + 1) * w + i + 1, j * w + i + 1))
            c.append(color_fn(i, j))
    return Shape().add(v, f, c)


def arch_model():
    s, g = Shape(), Shape()
    ri, ro, jamb, dep = 2.7, 4.15, 4.3, 2.6
    r = random.Random(5)
    for sx in (-1, 1):
        for k in range(4):
            w = (ro - ri) * r.uniform(.97, 1.08)
            s.merge(block(w, dep * r.uniform(.96, 1.05), jamb / 4 * .97, r.choice(["stone", "stone_dark", "stone"]), .97), trs(sx * (ri + ro) / 2, 0, k * jamb / 4))
        s.merge(block(2.1, dep + .7, .55, "stone_dark", .94), trs(sx * (ri + ro) / 2, 0, -.05))
    n = 11
    for k in range(n):
        a0, a1 = math.pi * (k + .02) / n, math.pi * (k + .98) / n
        o = ro + (.55 if k == n // 2 else r.uniform(-.05, .12))
        y = dep / 2 + (.18 if k == n // 2 else r.uniform(-.05, .05))
        v = [(math.cos(a) * q, yy, jamb + math.sin(a) * q) for yy in (-y, y) for a, q in ((a0, ri), (a0, o), (a1, o), (a1, ri))]
        s.add(v, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], r.choice(["stone", "stone_light", "stone_dark"]))
    m = 16
    arc = [(math.cos(math.pi * i / m), jamb + math.sin(math.pi * i / m) * 1.0) for i in range(m + 1)]
    path = lambda q: [(q, 0.1)] + [(math.cos(math.pi * i / m) * q, jamb + math.sin(math.pi * i / m) * q) for i in range(m + 1)] + [(-q, 0.1)]
    p = path(ri + .05)
    s.add([(x, .55, z) for x, z in p], [tuple(range(len(p)))], "rock_dark")
    for q0, q1, y in ((2.42, 2.66, .30), (1.70, 1.80, .46), (3.30, 3.42, -dep / 2 - .09)):
        a, b = path(q0), path(q1)
        v = [(x, y, z) for x, z in a] + [(x, y, z) for x, z in b]
        g.add(v, [(i, i + 1, len(a) + i + 1, len(a) + i) for i in range(len(a) - 1)], "gold_light")
    g.merge(traveler.star(.95, .22, .06, "gold_light", 1.5), trs(0, .42, 4.6))
    g.merge(traveler.star(.42, .13, .10, "gold_light", 1.4), trs(0, -dep / 2 - .24, jamb + 3.65))
    for k in range(3):
        s.merge(ring_solid([(5.4 - k * 1.05, -.5), (5.3 - k * 1.05, .32 + k * .3)], 22, "stone_light" if k % 2 == 0 else "stone", .012, k, 1, .8), trs(0, -dep / 2 - .3, -.32))
    return s, g


def altar_model():
    s, g = Shape(), Shape()
    s.merge(ring_solid([(11.2, -2), (11.0, .55)], 28, "stone_dark", .006, 1))
    s.merge(ring_solid([(9.6, 0), (9.4, 1.15)], 28, "stone", .004, 2))
    s.merge(ring_solid([(8.0, 1), (7.9, 1.32)], 40, "stone_light"))
    s.merge(ring_solid([(4.7, 1.2), (4.6, 1.48)], 40, "stone"))
    for r0, z in ((7.2, 1.345), (5.6, 1.345), (3.7, 1.505), (2.0, 1.505)):
        n = 56
        v = [(math.cos(TAU * i / n) * q, math.sin(TAU * i / n) * q, z) for q in (r0 - .11, r0 + .11) for i in range(n)]
        g.add(v, [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)], "gold")
    for i in range(12):
        a = TAU * i / 12
        d = traveler.star(.42, .12, .03, "gold_light", 1.5)
        g.merge(d, trs(math.cos(a) * 6.4, math.sin(a) * 6.4, 1.36, rz=a + math.pi / 2, rx=-math.pi / 2))
    g.merge(traveler.star(1.35, .3, .03, "gold_light", 1), trs(0, 0, 1.53, rx=-math.pi / 2))
    for q in range(4):
        for k in range(4):
            s.merge(block(4.2, 1.0, 1.5, "stone_light" if k % 2 else "stone"), trs(0, 0, 0, rz=q * math.pi / 2 + .4) @ trs(0, -12.6 + k * .85, -1.45 + k * .33))
    return s, g


def bridge_model():
    s = Shape()
    n, L, H, W = 15, 13.0, 1.75, 3.4
    pt = lambda t: ((t - .5) * L, H * math.sin(math.pi * t))
    for i in range(n):
        x, z = pt((i + .5) / n)
        x0, z0 = pt(i / n)
        x1, z1 = pt((i + 1) / n)
        s.merge(block(L / n * .95, W, .18, "wood" if i % 3 else "wood_dark"), trs(x, 0, z, ry=-math.atan2(z1 - z0, x1 - x0)))
    for sy in (-1, 1):
        for i in range(8):
            (x0, z0), (x1, z1) = pt(i / 8), pt((i + 1) / 8)
            ln = math.hypot(x1 - x0, z1 - z0) * 1.04
            for up, th in ((1.0, .16), (-.25, .3)):
                s.merge(block(ln, .2, th, "wood_dark"), trs((x0 + x1) / 2, sy * W / 2, (z0 + z1) / 2 + up, ry=-math.atan2(z1 - z0, x1 - x0)))
        for i in range(1, 8):
            x, z = pt(i / 8)
            s.merge(block(.2, .22, 1.15, "wood"), trs(x, sy * W / 2, z))
        for sx in (-1, 1):
            s.merge(block(1.25, 1.1, 3.4, "stone_dark", .9), trs(sx * L / 2, sy * (W / 2 + .1), -1.7))
            s.merge(block(1.35, 1.2, .25, "stone_light", .9), trs(sx * L / 2, sy * (W / 2 + .1), 1.7))
    return s


def lantern_model():
    s = block(.7, .7, .3, "stone_dark", .9).merge(block(.32, .32, 1.0, "stone"), trs(0, 0, .3)).merge(block(.8, .8, .16, "stone_light"), trs(0, 0, 1.28))
    for x in (-1, 1):
        for y in (-1, 1):
            s.merge(block(.1, .1, .5, "stone"), trs(x * .27, y * .27, 1.42))
    s.merge(block(1.05, 1.05, .4, "stone_dark", .25), trs(0, 0, 1.92))
    return s, block(.36, .36, .42, "gold_light").merge(Shape(), None)


def ground_paint(st):
    pal = {k: Vector(v[:3]) for k, v in st.pal.items()}

    def paint(p, n):
        k = nz(p.x, p.y, .045, 2) + .35 * nz(p.x, p.y, .17, 5)
        g = pal["grass"].lerp(pal["grass_light"], .8 * sstep(.05, .5, k)).lerp(pal["grass_dark"], .8 * sstep(.05, .5, -k))
        q = noise.noise(Vector((p.x * .05, p.y * .05, p.z * .22)))
        r = pal["rock"].lerp(pal["rock_light"], sstep(-.1, .45, q)).lerp(pal["rock_dark"], .7 * sstep(.1, .5, -q))
        g = g.lerp(r, sstep(-.80, -.58, -n.z))
        if p.z < 5:
            w = water_d((p.x, p.y)) + .5 * nz(p.x, p.y, .3, 1)
            g = g.lerp(pal["rock_light"], 1 - sstep(.7, 2.0, w))
        return tuple(g)

    return paint


def build(st):
    mg = st.material("terrain", wash=.07)
    mr = st.material("rock", wash=.16)
    mf = st.material("foliage", wash=.5)
    ms = st.material("stone", wash=.7)
    mw = st.material("water", wash=.10, soft=True)
    mc = st.material("cloud", wash=.010, soft=True)
    glow = st.material("glow", emit=1.15)
    L = .10

    top, skirt, outline = terrain()
    st.place(st.mesh("home_top", top, mg, vary=.10, paint=ground_paint(st)), line=L)
    st.place(st.mesh("home_cliff", skirt, mr, vary=.16), line=L * 1.8)

    cx, cy = 2, 22
    rings = [(1.10, 0), (.985, 0), (.95, 0), (.80, 0), (.64, 0), (.46, 0), (.26, 0), (.0, 0)]
    n = len(POND)
    v, f, c = [], [], []
    for k, _ in rings:
        v += [(cx + (x - cx) * k * (1 + .10 * nz(x * k, y * k, .13) * (k < .9)), cy + (y - cy) * k * (1 + .10 * nz(x * k, y * k, .13, 6) * (k < .9)), .0) for x, y in POND]
    for j in range(len(rings) - 1):
        for i in range(n):
            q = (i + 1) % n
            f.append((j * n + i, j * n + q, (j + 1) * n + q, (j + 1) * n + i))
            c.append("foam" if j == 1 else "water" if j < 3 else RND.choice(["water", "water_mid"]) if j == 3 else "water_mid" if j == 4 else "water_deep")
    st.place(st.mesh("pond", Shape().add(v, f, c), mw, vary=.05), shadow=False)
    ex = [p for p in STREAM[:-1] if math.hypot(*p) < radius(math.atan2(p[1], p[0])) - 4]
    a = math.atan2(-99, -33)
    edge = (math.cos(a) * radius(a), math.sin(a) * radius(a))
    ex = ex + [edge]
    pts = [Vector((*p, .03)) for p in ex]
    dense = []
    for i in range(len(pts) - 1):
        dense += [pts[i].lerp(pts[i + 1], k / 6) for k in range(6)]
    dense.append(pts[-1])

    def side_of(i):
        d = (dense[min(i + 1, len(dense) - 1)] - dense[max(i - 1, 0)]).normalized()
        return Vector((-d.y, d.x, 0))

    r = random.Random(8)
    st.place(st.mesh("stream", strip_band(len(dense) - 1, 10, lambda u, t: tuple(dense[round(t * (len(dense) - 1))] + side_of(round(t * (len(dense) - 1))) * (.5 - u) * -9.5),
                                          lambda i, j: "foam" if j > len(dense) - 4 or i in (1, 8) and nz(i, j, .37, 2) > .05 else "water" if i in (0, 1, 2, 7, 8, 9) else "water_mid"), mw, vary=.05), shadow=False)

    def fall(name, at, out, width, z0, z1, throw, seed):
        o = Vector((*out, 0)).normalized()
        side = Vector((-o.y, o.x, 0))
        rr = random.Random(seed)
        cols = [rr.choice(["foam", "water", "water", "water_mid", "foam"]) for _ in range(20)]
        jit = [rr.uniform(-.25, .25) for _ in range(21)]

        def fn(u, t):
            z = z0 + (z1 - z0) * max(0, (t - .12) / .88) ** 1.35
            k = -2.5 + 2.5 * min(1, t / .12) + throw * max(0, t - .1) ** .6
            q = Vector((*at, 0)) + o * (k + jit[round(u * 20)]) + side * (u - .5) * width * (1 + .25 * t)
            return (q.x, q.y, z)

        st.place(st.mesh(name, strip_band(12, 20, fn, lambda i, j: "foam" if j > 9 + i % 2 else (("foam" if nz(i * 1.0, j * .75, .43, seed) > .12 else "water" if nz(i * 1.0, j * .8, .31, seed + 4) > -.1 else "water_mid") if SOFT else cols[i])), mw, vary=.05), shadow=False)

    fall("fall_pond", (FALL[0], FALL[1] + 2.2), (.03, -1), 8.5, 21.6, -.1, 3.6, 3)
    st.place(st.mesh("spring", strip_band(6, 4, lambda u, t: (FALL[0] + (u - .5) * 9 + t * 5, FALL[1] + 4 + t * 22, 21.6 + t * .3), lambda i, j: "water" if (i + j) % 3 else "foam"), mw), shadow=False)
    o = (edge[0], edge[1])
    fall("fall_edge", (edge[0] * .995, edge[1] * .995), o, 9.0, .05, -78, 5.5, 6)
    fr = random.Random(2)
    foam = [st.mesh(f"foam_{k}", ico(2 if SOFT else 1, "foam", .3, k, (1, 1, .55)), mw) for k in range(2)]
    for k in range(26):
        st.place(foam[k % 2], trs(FALL[0] + fr.uniform(-5.5, 5.5), FALL[1] - 1.8 + fr.uniform(-1.6, 1.4), .05, fr.random() * 6, fr.uniform(.5, 1.25)), shadow=False)

    crag = [st.mesh(f"crag_{k}", pillar(k, "rock"), mr, vary=.12) for k in range(4)]
    grey = [st.mesh(f"grey_{k}", pillar(k + 20, "rock_cool", 6, False), mr, vary=.12) for k in range(3)]
    for i in range(len(CLIFF) - 1):
        a, b = Vector(CLIFF[i]), Vector(CLIFF[i + 1])
        nrm = Vector(((b - a).y, -(b - a).x)).normalized()
        k = int((b - a).length / 5.2)
        for j in range(k):
            q = a.lerp(b, (j + .5) / k) - nrm * RND.uniform(.6, 2.6)
            if math.hypot(q.x, q.y) > radius(math.atan2(q.y, q.x)) - 1 or math.hypot(q.x - ARCH[0], q.y - ARCH[1]) < 7.2 or abs(q.x - FALL[0]) < 5.6 and q.y > 40:
                continue
            near_fall = abs(q.x - FALL[0]) < 19 and q.y > 38
            h = RND.uniform(14, 24)
            st.place(RND.choice(grey if near_fall else crag), trs(q.x, q.y, .5, RND.random() * 6, (RND.uniform(3.4, 5.0), RND.uniform(3.0, 4.4), h)), L * .9)
    for x, y, rx, h, k in ((-82, 40, 13, 62, 0), (-70, 53, 10, 44, 1), (-88, 24, 9, 38, 2), (-74, 66, 9, 34, 3), (92, 42, 9, 36, 1), (88, 56, 8, 27, 2), (95, 26, 7, 22, 0)):
        st.place(crag[k], trs(x, y, 0 if x > 0 else 4, k * 1.3, (rx, rx * .85, h)), L * .9)

    s, g = arch_model()
    am = trs(*ARCH, 2.35, rz=ARCH_RZ)
    st.place(st.mesh("arch", s, ms, vary=.08), am, L * .7)
    st.place(st.mesh("arch_rune", g, glow), am, shadow=False)
    s, g = altar_model()
    at = trs(*ALTAR, height(*ALTAR) + .15)
    st.place(st.mesh("altar", s, ms, vary=.06), at, L * .7)
    st.place(st.mesh("altar_rune", g, glow), at, shadow=False)
    st.place(st.mesh("bridge", bridge_model(), ms, vary=.10), trs(*BRIDGE, 1.35, rz=-.55), L * .6)

    keepout = [(ALTAR, 13.5), (ARCH, 6.5), (BRIDGE, 8.5)]
    paths = [[(-14.5, -46.2), (-4, -42), (8, -28), (20, -20)], [(-27.6, -37.8), (-41, -27), (-47, -10), (-45, 6), (COURT[0], COURT[1] - 4), (-43.6, 24.5)], [(41, -1), (43, 3)]]
    stones = [st.mesh(f"slab_{k}", ring_solid([(.62, -.4), (.60, .07), (.52, .11)], 6 + k % 2, "stone_light" if k % 2 else "stone", .14, k, 1.15, .85), ms, vary=.08) for k in range(5)]
    for pth in paths:
        for i in range(len(pth) - 1):
            a, b = Vector(pth[i]), Vector(pth[i + 1])
            nn = int((b - a).length / 1.25)
            sd = Vector((-(b - a).y, (b - a).x)).normalized()
            for j in range(nn):
                for w in (-1.15, 0, 1.15):
                    if RND.random() < .16:
                        continue
                    q = a.lerp(b, (j + .5) / nn) + sd * (w + RND.uniform(-.2, .2)) + (b - a).normalized() * RND.uniform(-.25, .25)
                    st.place(RND.choice(stones), trs(q.x, q.y, height(q.x, q.y) + .02, RND.random() * 6, RND.uniform(.85, 1.1)), L * .3)

    dirv = Vector((ALTAR[0] + 6 - TERR[0], ALTAR[1] + 8 - TERR[1])).normalized()
    ang = math.atan2(dirv.y, dirv.x) + math.pi / 2
    stair = Shape()
    n = 38
    for k in range(n):
        t = k / (n - 1)
        rr = 43.5 - t * 32
        z = 2.1 + t * 10.8
        stair.merge(block(3.4, 1.0, 1.7, "stone_light" if k % 2 else "stone"), trs(TERR[0] + dirv.x * rr, TERR[1] + dirv.y * rr, z - 1.55, rz=ang))
    st.place(st.mesh("terrace_stairs", stair, ms, vary=.07), line=L * .5)
    s, g = lantern_model()
    lm, gm = st.mesh("lantern", s, ms), st.mesh("lantern_glow", g, glow)
    lamps = [(-37.5, 21), (-48.5, 18.2), (17, -26), (-31, -44), (-10, -38)]
    for q in (40, 27, 15):
        sd = Vector((-dirv.y, dirv.x))
        for sg in (-1, 1):
            w = Vector(TERR) + dirv * q + sd * 3.0 * sg
            lamps.append((w.x, w.y))
    for x, y in lamps:
        m = trs(x, y, height(x, y) - .05, RND.random(), 1.15)
        st.place(lm, m, L * .35)
        st.place(gm, m @ trs(0, 0, 1.45), shadow=False)

    def free(x, y, pad=0.0):
        if math.hypot(x, y) > radius(math.atan2(y, x)) - 3 - pad or water_d((x, y)) < 3.4 + pad:
            return False
        d = cliff_d((x, y))
        if -5 - pad < d < 5 + pad:
            return False
        if any(math.hypot(x - q[0], y - q[1]) < rd + pad for q, rd in keepout):
            return False
        if any(line_dist((x, y), pth) < 2.4 + pad for pth in paths if len(pth) > 1):
            return False
        w = Vector((x - TERR[0], y - TERR[1]))
        if 0 < w.dot(dirv) < 46 and abs(w.x * -dirv.y + w.y * dirv.x) < 3 + pad:
            return False
        rr = terr_r(x, y)
        return not any(abs(rr - rad) < 1.0 + pad * .4 for rad, _ in STEPS)

    pines = [st.mesh(f"pine_{k}", pine(k + 1), mf, vary=.08) for k in range(3)]
    trees = [st.mesh(f"tree_{k}", leafy(k + 1, ["leaf", "leaf", "leaf_dark", "grass_light"]), mf, vary=.08) for k in range(3)]
    pinks = [st.mesh(f"cherry_{k}", leafy(k + 11, ["pink", "pink", "pink_light"], 10, 1.85, 2.7), mf, vary=.06) for k in range(2)]
    bushes = [st.mesh(f"bush_{k}", bush(k * 5 + 1, ["leaf", "leaf_dark", "grass_light"]), mf, vary=.08) for k in range(3)]
    rocks = [st.mesh(f"stone_{k}", rock_shape(k + 1, "rock_cool" if k % 2 else "rock"), mr, vary=.10) for k in range(5)]
    taken = []

    def grove(cx, cy, rad, cnt, kinds, smin, smax, gap):
        got = tries = 0
        while got < cnt and tries < cnt * 25:
            tries += 1
            a, d = RND.random() * TAU, rad * math.sqrt(RND.random())
            x, y = cx + math.cos(a) * d, cy + math.sin(a) * d
            if not free(x, y, .8) or any(math.hypot(x - q[0], y - q[1]) < gap for q in taken):
                continue
            taken.append((x, y))
            st.place(RND.choice(kinds), trs(x, y, height(x, y) - .15, RND.random() * 6, RND.uniform(smin, smax)), L * (.8 if smin > 1 else .35))
            got += 1

    for g in ((-38, 62, 20, 20), (-6, 78, 16, 13), (20, 88, 10, 7), (46, 74, 16, 18), (28, 60, 9, 7), (12, -62, 15, 17), (-62, -30, 14, 13), (68, -34, 13, 9), (-48, -62, 11, 7)):
        grove(*g, pines, 1.05, 1.75, 3.4)
    for g in ((-72, -8, 12, 5), (10, 66, 12, 3), (42, 32, 8, 3), (82, -6, 12, 6), (34, -72, 16, 5), (-54, -48, 12, 4), (70, 34, 10, 3), (56, 88, 10, 3)):
        grove(*g, trees, 1.3, 2.0, 5)
    for x, y, sc in ((-54.8, 25.2, 1.45), (-37.6, 31.0, 1.35), (-58.5, 16.5, 1.15), (47, -18, 1.35), (75, 40, 1.2)):
        st.place(RND.choice(pinks), trs(x, y, height(x, y) - .15, RND.random() * 6, sc), L * .7)
        taken.append((x, y))
    grove(0, 0, 98, 95, bushes, .8, 1.7, 2.2)
    grove(0, 0, 98, 60, rocks, .5, 1.9, 2.5)
    r = random.Random(77)
    for _ in range(170):
        x, y = r.uniform(-30, 34), r.uniform(-90, 46)
        if 1.6 < water_d((x, y)) < 3.0 and cliff_d((x, y)) < -3 and math.hypot(x - BRIDGE[0], y - BRIDGE[1]) > 8:
            st.place(r.choice(rocks), trs(x, y, height(x, y), r.random() * 6, r.uniform(.4, 1.25)), L * .6)

    tufts, blooms = Shape(), Shape()

    def tuft(x, y, z, sc):
        cl = r.choice(["grass", "grass_light", "leaf", "grass_dark"])
        for k in range(4):
            a = r.random() * TAU
            ln, h = r.uniform(.06, .22) * sc, r.uniform(.22, .48) * sc
            w = .035 * sc
            bx, by = x + r.uniform(-.1, .1) * sc, y + r.uniform(-.1, .1) * sc
            tufts.add([(bx - math.sin(a) * w, by + math.cos(a) * w, z - .04), (bx + math.sin(a) * w, by - math.cos(a) * w, z - .04), (bx + math.cos(a) * ln, by + math.sin(a) * ln, z + h)], [(0, 1, 2)], cl)

    def bloom(x, y, z, sc):
        h = r.uniform(.22, .42) * sc
        cl = r.choice(["flower", "flower", "flower", "flower2", "pink_light"])
        q = .075 * sc
        if SOFT:
            for k in range(5):
                a = TAU * k / 5 + x
                pt = lambda b, d, u: (x + math.cos(b) * d * q, y + math.sin(b) * d * q, z + h + u * q)
                blooms.add([pt(a, .1, 0), pt(a - .5, .85, .30), pt(a, 1.25, .38), pt(a + .5, .85, .30)], [(0, 1, 2, 3)], cl)
            blooms.add([(x - q * .3, y - q * .2, z + h + q * .2), (x + q * .3, y - q * .2, z + h + q * .2), (x, y + q * .33, z + h + q * .2)], [(0, 1, 2)], "flower2")
            return
        blooms.add([(x - q, y, z + h), (x, y - q, z + h), (x + q, y, z + h), (x, y + q, z + h), (x, y, z + h - q * .7), (x, y, z + h + q * .5)],
                   [(0, 1, 5), (1, 2, 5), (2, 3, 5), (3, 0, 5), (1, 0, 4), (2, 1, 4), (3, 2, 4), (0, 3, 4)], cl)

    def scatter(cx, cy, rad, cnt, sc, pf):
        for _ in range(cnt):
            a, d = r.random() * TAU, rad * math.sqrt(r.random())
            x, y = cx + math.cos(a) * d, cy + math.sin(a) * d
            if sc > 1.5 and math.hypot(x - COURT[0], y - COURT[1]) < 30:
                continue
            if nz(x, y, .16, 3) < -.12 or not free(x, y, -.6):
                continue
            z = height(x, y)
            bloom(x, y, z, sc) if r.random() < pf and nz(x, y, .25, 8) > 0 else tuft(x, y, z, sc)

    scatter(-43, 14, 22, 8500, 1.0, .16)
    scatter(0, 0, 99, 7000, 2.3, .30)
    scatter(12, -52, 30, 2600, 2.0, .30)
    st.place(st.mesh("grass_tufts", tufts, mf), shadow=False)
    st.place(st.mesh("wild_flowers", blooms, mf), shadow=False)

    for x, y, z, rx, h, k in ((-140, -22, -58, 11, 66, 1), (-150, -8, -62, 8, 44, 3), (146, -14, -56, 11, 70, 0), (157, -4, -60, 8, 46, 2)):
        if SOFT:
            root = [(.06, -.72), (.24, -.64), (.42, -.48), (.66, -.34), (.80, -.20), (.98, -.08)]
            st.place(st.mesh(f"crag_float_{k}", soft_pillar(k + 40, "rock", True, root), mr, vary=.12), trs(x, y, z, k, (rx, rx, h)), L * .9)
            continue
        st.place(crag[k], trs(x, y, z, k, (rx, rx, h)), L * .9)
        st.place(crag[(k + 1) % 4], trs(x, y, z, k, (rx, rx, h * .6), rx=math.pi), L * .9)
    far = Shape().merge(ring_solid([(4, -52), (22, -30), (38, -10), (41, -1), (38, 1), (20, 5), (6, 7)], 18, "rock", .10, 4))
    far.c = ["grass" if Vector(far.v[f[0]]).z > -2 else "rock" for f in far.f]
    if SOFT:
        far.v = [(p[0] * (1 + .5 * nz(p[0], p[1], .05, p[2] * .06)), p[1] * (1 + .5 * nz(p[0], p[1], .05, 5 + p[2] * .06)), p[2] + (6 * nz(p[0], p[1], .06, 3) if p[2] < -5 else 2 * nz(p[0], p[1], .06, 3))) for p in far.v]
    st.place(st.mesh("far_isle", far, mr, vary=.15), trs(262, 470, 40), L * 3)
    for k in range(14):
        a, d = RND.random() * TAU, RND.uniform(5, 26)
        st.place(pines[k % 3], trs(262 + math.cos(a) * d, 470 + math.sin(a) * d, 43.5, a, 2.2), L * 2)

    puffs = [st.mesh(f"cloud_{k}", ico(4, "cloud", .20 if SOFT else .34, k + 30, (1, 1, .74), 1.7 if SOFT else 2.3), mc, smooth=True) for k in range(3)]
    cr = random.Random(12)

    def cumulus(x, y, z, size, cnt, tall):
        for _ in range(cnt):
            a, d = cr.random() * TAU, size * math.sqrt(cr.random())
            up = cr.random() ** 1.4
            rad = size * cr.uniform(.20, .42) * (1.05 - .45 * up)
            st.place(cr.choice(puffs), trs(x + math.cos(a) * d * (1 - .6 * up), y + math.sin(a) * d * (1 - .6 * up) * .8, z + up * tall, cr.random() * 6, rad), shadow=False)

    for _ in range(150):
        a, d = cr.random() * TAU, 120 + 760 * cr.random() ** 1.3
        x, y = math.cos(a) * d, math.sin(a) * d
        cumulus(x, y, -118 + min(20, d * .05), cr.uniform(50, 80) * (1 + d / 700), 9, 20)
    for x, y, z, sz, cnt, tall in ((130, 330, -90, 78, 44, 190), (-230, 260, -90, 80, 40, 150), (-330, 90, -90, 78, 30, 110), (320, 170, -90, 82, 30, 100), (-30, 520, -80, 120, 36, 140)):
        cumulus(x, y, z, sz, cnt, tall)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    style, shots, scale = args[0], args[1].split(","), float(args[2])
    t0 = time.time()
    st = Stage(style)
    build(st)
    hero = Vector((-40.6, 13.2))
    traveler.build(st, trs(hero.x, hero.y, height(hero.x, hero.y) + .10, rz=math.pi + ARCH_RZ - .12), .016, .02)
    if SOFT:
        st.light(2.1, (50, 0, 38), (1.0, .94, .83), (.47, .50, .60), angle=9)
    elif style == "A":
        st.light(2.35, (52, 0, 38), (1.0, .93, .80), (.40, .46, .60))
    else:
        st.light(2.2, (52, 0, 38), (1.0, .95, .86), (.44, .46, .54))
    st.add_haze(230, 1100, .82)
    print("BUILD", round(time.time() - t0, 1), "OBJECTS", len(st.scene.objects), "TRIS", st.triangles())
    out = os.path.join(HERE, "renders")
    size = (int(1600 * scale), int(900 * scale))
    if "over" in shots:
        eye = (24, -322, 84)
        st.line_scale(1.9, eye if style in "CD" else None, NEAR_INK)
        st.shoot(os.path.join(out, f"island_{style}_overview.png"), eye, (4, 0, -4), 40, size)
    if "hero" in shots:
        hz = height(hero.x, hero.y)
        eye = (hero.x + 2.3, hero.y - 6.0, hz + 2.5)
        st.line_scale(.32, eye if style in "CD" else None, NEAR_INK)
        print("HERO_TRIS", st.triangles())
        st.shoot(os.path.join(out, f"island_{style}_traveler.png"), eye, (hero.x - .9, hero.y + 6, hz + 1.95), 25, size)
    if "save" in shots:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, f"island_{style}.blend"), compress=True)
    print("DONE", round(time.time() - t0, 1))


if __name__ == "__main__":
    main()
