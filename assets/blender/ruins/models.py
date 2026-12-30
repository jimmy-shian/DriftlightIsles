from kit_ruins import *

LAKE, DEEP = 17.0, 4.5


def bed(x, y):
    return -DEEP * max(0.0, 1 - (math.hypot(x, y) / LAKE) ** 2.5)


def spot(r, a):
    return r * math.cos(a), r * math.sin(a)


def bookmark(g):
    m = Mesh("bookmark", 900)
    slab(m, (0, 0, 0), .60, .47, -.30, .13, STONE_WARM, 14, 3, .04, .35, edge=.05)
    slab(m, (0, 0, 0), .49, .37, .10, .27, STONE, 14, 5, .03, .20, edge=.045)
    outline = [(-.335, .22), (-.35, .55), (-.345, .90), (-.31, 1.10), (-.20, 1.25), (-.03, 1.315), (.14, 1.28), (.27, 1.16), (.325, .98), (.34, .62), (.325, .22)]
    v, c, uv, f = [], [], [], []
    n = len(outline)
    layers = ((.90, -.105), (1.0, -.075), (1.0, .075), (.90, .105))
    for k, y in layers:
        for x, z in outline:
            p = Vector((x * k, y + .012 * noise.noise(Vector((x * 4, z * 4, y))), .22 + (z - .22) * (k * .35 + .65)))
            v.append(p)
            c.append(tuple(mix(STONE_PALE, STONE_GREY, noise.noise(Vector((x * 2.2, z * 2.2, 2))) * .8 + .12) * (.92 if k == 1 else 1.04)))
            uv.append((x * .9 + y, z * .9 + y))
    for j in range(3):
        f += [(j * n + i, (j + 1) * n + i, (j + 1) * n + i + 1, j * n + i + 1) for i in range(n - 1)]
    f += [tuple(range(n)), tuple(reversed(range(3 * n, 4 * n)))]
    if (v[f[-2][1]] - v[f[-2][0]]).cross(v[f[-2][2]] - v[f[-2][0]]).y > 0:
        f = [tuple(reversed(q)) for q in f]
    normals = smooth(v, f)
    for i in range(n):
        normals[i] = normals[i].normalized() * .35 + Vector((0, -1, 0))
        normals[3 * n + i] = normals[3 * n + i].normalized() * .35 + Vector((0, 1, 0))
    m.add(v, f, normals, c, uv, "zone_stone")
    curl = [(-.255 + .02 * t, .76 + .24 * t) for t in (0, .5, 1)]
    for at, r0, turn, long in (((-.02, 1.075), .115, 2.6, 1.75), ((-.175, .885), .070, 2.9, 1.6)):
        pts = []
        for i in range(19):
            t = i / 18
            a = turn - long * TAU * t * .62
            r = r0 * (1 - .74 * t)
            pts.append((at[0] + math.cos(a) * r, -.118, at[1] + math.sin(a) * r))
        lead = [(at[0] - r0 * 1.7, -.118, at[1] - r0 * 1.15), (at[0] - r0 * 1.35, -.118, at[1] - r0 * .35)]
        line(m, lead + pts, .026, GOLD, (0, -1, 0), .008, "zone_glow")
    grass(m, (-.36, -.30, .10), 5, 4, .20, spread=.12)
    grass(m, (.38, -.26, .10), 4, 9, .18, spread=.10)
    vine(m, [(.33, -.02, .28), (.36, -.04, .50), (.34, -.03, .74)], 2, .10, .10)
    return m


def channel(g):
    m, r = Mesh("stream_channel", 12000), random.Random(12)
    half = 9.0

    def mid(t):
        return Vector((1.5 * math.sin(t * math.pi * 1.1), -half + 2 * half * t, 0))

    def way(t):
        return (mid(min(1, t + .01)) - mid(max(0, t - .01))).normalized()

    ends = [g(mid(t).x, mid(t).y) for t in (0, .25, .5, .75, 1)]
    level = [sum(ends[max(0, i - 1):i + 2]) / len(ends[max(0, i - 1):i + 2]) for i in range(5)]

    def floor(t):
        k = min(3, int(t * 4))
        q = t * 4 - k
        return level[k] * (1 - q) + level[k + 1] * q + .03

    for i in range(15):
        t = (i + .5) / 15
        d, p = way(t), mid(t)
        s = Vector((d.y, -d.x, 0))
        for k, x in enumerate((-.52, .52) if i % 2 else (-.72, .10, .78)):
            q = p + s * x + d * r.uniform(-.08, .08)
            slab(m, (q.x, q.y, floor(t)), (.50 if i % 2 else .40) * r.uniform(.94, 1.06), .60, -.35, .03 + .02 * r.random(), STONES[(i + k) % 4], 9, i * 3 + k, .10, .18, math.atan2(d.y, d.x) + 1.57, .035)
    wall = {}
    for side in (-1, 1):
        count = 13
        for i in range(count):
            t = (i + .5) / count
            if side == 1 and i == 9:
                continue
            d, p = way(t), mid(t)
            s = Vector((d.y, -d.x, 0)) * side
            tall = .60 + .10 * noise.noise(Vector((i * .7, side, 0))) + (.18 if side < 0 and 3 < i < 9 else 0)
            q = p + s * (1.46 + .04 * r.random())
            z = floor(t)
            block(m, (q.x, q.y, z + tall / 2 - .30), (2 * half / count * 1.02, .52, tall + .60), math.atan2(d.y, d.x), STONES[(i * 2 + (side > 0)) % 4], i + 20 * side, .34, 3, .09)
            wall[side, i] = (p, s, z, tall)
        for deep in (.17, .26, .35, .43):
            pts = []
            for i in range(27):
                t = .20 + .52 * i / 26
                d, p = way(t), mid(t)
                s = Vector((d.y, -d.x, 0)) * side
                q = p + s * 1.17
                pts.append((q.x, q.y, floor(t) + deep + .008 * math.sin(i * 1.3 + deep * 40)))
            if side < 0:
                line(m, pts, .020, INK, lambda p: Vector((1, 0, .2)), .012)
    for i in range(30):
        t, side = r.random(), r.choice((-1, 1))
        d, p = way(t), mid(t)
        s = Vector((d.y, -d.x, 0)) * side
        q = p + s * r.uniform(1.85, 2.5)
        z = g(q.x, q.y)
        if i % 3 == 0:
            flower(m, (q.x, q.y, z), i)
        grass(m, (q.x, q.y, z), 6, i, .36)
    for i in range(26):
        t = r.random()
        p = mid(t) + Vector((r.uniform(-1, 1), 0, 0))
        fallen(m, (p.x, p.y, floor(t) + .04), i)
    for i, (t, side, size) in enumerate(((.06, -1, .55), (.98, 1, .62), (.70, 1, .48), (.93, -1, .42))):
        d, p = way(t), mid(t)
        q = p + Vector((d.y, -d.x, 0)) * side * 2.25
        rock(m, (q.x, q.y, g(q.x, q.y) + size * .25), (size * 1.2, size, size * .8), i + 4, STONE_GREY, .45, turn=i)
    w = Mesh("channel_water", 200)
    v, uv, f = [], [], []
    for i in range(31):
        t = i / 30
        d, p = way(t), mid(t)
        s = Vector((d.y, -d.x, 0))
        for x in (-1, 1):
            q = p + s * x * 1.12
            v.append((q.x, q.y, floor(t) + .16))
            uv.append(((x + 1) / 2, t))
    f = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(30)]
    w.add(v, f, [(0, 0, 1)] * len(v), (1, 1, 1), uv, "zone_glow")
    return m, w


def pottery(g):
    m, r = Mesh("leaf_pottery", 6000), random.Random(6)
    top = .60
    for i, y in enumerate((-.42, -.13, .16, .44)):
        bar(m, (-1.35, y, top), (1.35, y, top), .275, .11, (WOOD, WOOD_PALE, WOOD, WOOD_PALE)[i] * (.92 + .05 * i), cuts=3, seed=i, chamfer=.022)
    for x in (-1.02, 1.02):
        bar(m, (x, -.50, top - .10), (x, .52, top - .10), .16, .12, WOOD * .8, cuts=2, seed=9)
        for y in (-.36, .38):
            low = min(0, g(x, y)) - .15
            bar(m, (x, y * 1.15, low), (x, y, top - .10), .17, .17, WOOD * .82, cuts=2, seed=11, chamfer=.03)
    deck = top + .055
    jar = [(.20, 0), (.31, .06), (.38, .22), (.385, .36), (.33, .50), (.265, .57), (.262, .61), (.30, .65)]
    pot(m, (.06, .06, deck), jar, CLAY, 3, 16, .05)
    pot(m, (-.62, -.05, deck), [(.10, 0), (.135, .03), (.145, .13), (.155, .20)], CLAY_PALE, 5, 11, .06)
    pot(m, (.72, -.08, deck), [(.10, 0), (.20, .06), (.26, .15), (.28, .19)], CREAM_POT, 8, 13, .09)
    pot(m, (.62, .32, deck), [(.13, 0), (.19, .06), (.20, .22), (.165, .34), (.185, .40)], CLAY_PALE, 2, 12, .07)
    pot(m, (1.10, .10, deck), [(.085, 0), (.12, .05), (.10, .15), (.115, .21)], CREAM_POT, 11, 11, .06)
    pot(m, (-.98, .22, deck), [(.09, 0), (.17, .05), (.21, .12)], CLAY, 14, 12, .10)
    for i, (x, y, k) in enumerate(((-2.05, .45, 1.0), (-2.75, -.35, .94))):
        z = g(x, y)
        pot(m, (x, y, z - .04), [(.30 * k, 0), (.46 * k, .10), (.54 * k, .36), (.50 * k, .62), (.43 * k, .76), (.47 * k, .84)], (CLAY, CLAY_PALE)[i], 20 + i, 18, .05)
    at, rad = Vector((.06, .06, deck + .29)), .392
    spine, center = [], -1.45
    for i in range(9):
        t = i / 8
        spine.append(at + Vector((math.cos(center) * (rad + .004), math.sin(center) * (rad + .004), -.15 + .30 * t)))
    out = Vector((math.cos(center), math.sin(center), 0))

    def on(a, z):
        k = 1 - .9 * max(0, z - .08) ** 1.5 - .5 * max(0, -z - .05) ** 1.4
        return at + Vector((math.cos(center + a) * (rad * k + .010), math.sin(center + a) * (rad * k + .010), z))

    line(m, [on(0, -.17 + .33 * i / 8) for i in range(9)], .016, CLAY_DARK, out, .008)
    for s in (-1, 1):
        line(m, [on(s * .30 * math.sin(math.pi * i / 10) ** .8, -.13 + .27 * i / 10) for i in range(11)], .013, CLAY_DARK, out, .008)
        for k in range(4):
            z = -.08 + .055 * k
            line(m, [on(s * .24 * q * math.sin(math.pi * (z + .15 + .05 * q) / .30), z + .055 * q) for q in (0, .33, .66, 1)], .009, CLAY_DARK, out, .008)
    leaf(m, (-.26, -.20, deck + .62), (-.25, -.45, -.85), (.88, -.42, 0), .44, .13, GRASS_LOW, lin("#8FB255"), .05)
    bar(m, (.28, -.40, deck + .035), (.74, -.33, deck + .035), .06, .06, WOOD_PALE, cuts=2, seed=3)
    for i in range(4):
        rock(m, (-.42 + .13 * i, -.38 + .05 * (i % 2), deck + .02), (.05, .04, .035), i, CLAY, rows=4, sides=6)
    for i in range(3):
        slab(m, (-.7 + 1.1 * i, -1.25, g(-.7 + 1.1 * i, -1.25)), .27, .25, -.2, .34, STONES[i], 11, i, .05, .28)
    for i in range(16):
        x, y = r.uniform(-3, 2.4), r.uniform(-1.9, 1.7)
        fallen(m, (x, y, g(x, y)), i, lin("#8FB255") if i % 5 == 0 else None)
    for i in range(12):
        x, y = r.uniform(-3.2, 2.6), r.choice((r.uniform(-2.1, -1.6), r.uniform(1.0, 1.9)))
        grass(m, (x, y, g(x, y)), 6, i, .34)
        if i % 3 == 0:
            flower(m, (x + .2, y, g(x + .2, y)), i)
    return m


def column(m, x, y, low, high, seed, broken):
    r = random.Random(seed)
    slab(m, (x, y, low), .66, .66, -.35, .28, STONE_WARM, 12, seed, .03, .45, edge=.06)
    z = low + .26
    while z < high - .1:
        tall = min(r.uniform(.72, .95), high - z)
        last = z + tall >= high - .12
        slab(m, (x + r.uniform(-.03, .03), y + r.uniform(-.03, .03), z), .44, .44, 0, tall, STONES[seed % 4 if not last else 1], 14, seed + int(z * 7), .03 if not (last and broken) else .10, .5 if z > -1.4 else .25, edge=.05, tilt=(.10, .06) if last and broken else (0, 0))
        z += tall - .01
    if not broken:
        slab(m, (x, y, z), .60, .60, 0, .20, STONE_PALE, 14, seed + 5, .03, .55, edge=.06)
        slab(m, (x, y, z + .18), .70, .70, 0, .20, STONE, 12, seed + 6, .03, .65, edge=.06)


def bench(m, x, y, z, yaw, seed, long=1.7, moss=.25):
    d, s = Vector((math.cos(yaw), math.sin(yaw), 0)), Vector((-math.sin(yaw), math.cos(yaw), 0))
    block(m, (x, y, z + .50), (long, .66, .17), yaw, STONES[seed % 4], seed, moss, 3, .05)
    for k in (-1, 1):
        p = Vector((x, y, 0)) + d * k * long * .32
        block(m, (p.x, p.y, z + .13), (.34, .50, .60), yaw, STONE_WARM, seed + 3, moss * .6, 2, .05)


def courtyard(g):
    m, r = Mesh("sunken_courtyard", 20000), random.Random(4)
    slab(m, (0, 0, bed(0, 0)), 1.45, 1.45, -.4, .14, STONE_PALE, 18, 1, .04, .15)
    for k, (rad, count, size) in enumerate(((2.75, 8, 1.02), (4.85, 13, 1.12))):
        for i in range(count):
            a = TAU * i / count + k * .3
            if k == 1 and i in (4, 9):
                continue
            x, y = spot(rad, a)
            slab(m, (x, y, bed(x, y)), size, size * .92, -.4, .11 + .03 * r.random(), STONES[(i + k) % 4], 9, i * 5 + k, .13, .20, a, .045, (r.uniform(-.02, .02), r.uniform(-.02, .02)))
    for i, (a, high, broken) in enumerate(((20, .75, False), (68, -1.9, True), (116, .55, False), (190, -2.7, True), (238, .70, False), (300, -1.2, True))):
        x, y = spot(6.7, math.radians(a))
        column(m, x, y, bed(x, y), high, 30 + i, broken)
    for i, (x, y, t) in enumerate(((-7.6, -3.2, .4), (-8.0, -1.9, .7))):
        a, b = Vector((x, y, bed(x, y) + .38)), Vector((x + math.cos(t) * .9, y + math.sin(t) * .9, 0))
        b.z = bed(b.x, b.y) + .40
        tube(m, [(a, .36), (a.lerp(b, .06), .43), (a.lerp(b, .94), .43), (b, .36)], 13, STONES[i], "zone_stone", rough=.02, seed=i)
    for i, a in enumerate((45, 135, 225, 318)):
        x, y = spot(3.75, math.radians(a))
        bench(m, x, y, bed(x, y) + .1, math.radians(a) + 1.57, i + 2)
    for i in range(11):
        a = math.radians(-62 + 11.5 * i)
        if i in (5, 6):
            continue
        x, y = spot(8.4, a)
        z, tall = bed(x, y), (1.5, 1.1, 1.35, .8, 1.5, 0, 0, 1.6, 1.2, .9, .6)[i]
        for k in range(2):
            block(m, (x, y, z + tall * (k + .5) / 2 - .15), (1.66, .50, tall / 2 + (.3 if k == 0 else 0)), a + 1.57, STONES[(i + k) % 4], i * 2 + k, .35, 2, .06)
    gate = math.radians(1)
    gx, gy = spot(8.4, gate)
    arch(m, (gx, gy, bed(gx, gy) - .1), gate + 1.57, 1.02, 1.55, .42, .55, 60)
    cx, cy = spot(11.2, gate)
    slab(m, (cx, cy, bed(cx, cy)), 1.7, 1.7, -.6, .12, STONE_PALE, 14, 71, .06, .2)
    for i, a in enumerate((-58, 0, 58)):
        q = gate + math.radians(a)
        x, y = cx + math.cos(q) * 1.75, cy + math.sin(q) * 1.75
        slab(m, (x, y, bed(x, y)), .44, .40, -.4, .62, STONES[i + 1], 12, 80 + i, .05, .3)
    for i in range(3):
        x, y = cx - .3 + .9 * i, cy + 2.6 - .25 * i
        block(m, (x, y, bed(x, y) + .12 + .12 * i), (1.1, .7, .5), .2, STONE_WARM, 90 + i, .3)
    a = math.radians(145)
    d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
    for i in range(10):
        p = d * (17.4 - .92 * i)
        z = .42 - .40 * i
        low = min(bed(p.x, p.y), z - .5) - .2
        for k in (-1, 1):
            q = p + s * k * .82
            block(m, (q.x, q.y, (z + low) / 2), (1.62, 1.06, z - low), a + 1.57, STONES[(i + (k > 0)) % 4], i * 2 + k, .45 if i < 3 else .2, 2, .06)
    for i in range(3):
        p = d * (18.6 + 1.5 * i) + s * (.3 * (-1) ** i)
        z = g(p.x, p.y)
        slab(m, (p.x, p.y, z), 1.25, 1.0, -.5, .07, STONES[i], 11, 50 + i, .09, .35, a)
    for k in (-1, 1):
        p = d * 17.6 + s * k * 2.1
        z = g(p.x, p.y)
        slab(m, (p.x, p.y, z), .42, .42, -.8, .85, STONE_WARM, 12, 55 + k, .04, .5)
        rock(m, (p.x, p.y, z + .98), (.34, .34, .26), 57 + k, STONE_PALE, .5)
        grass(m, (p.x + .4, p.y, g(p.x + .4, p.y)), 7, 70 + k, .5)
    for i in range(12):
        x, y = spot(r.uniform(2, 7.4), r.random() * TAU)
        grass(m, (x, y, bed(x, y) + .05), 7, i, .9, lin("#4F8C7A"), lin("#8CC0A0"), .25)
    for i in range(9):
        x, y = spot(r.uniform(7, 11), r.uniform(2.2, 4.6))
        rock(m, (x, y, bed(x, y) + .12), (r.uniform(.3, .6), r.uniform(.3, .5), .3), i, STONE_GREY, .3, rows=6, sides=10)
    return m


def arch(m, at, yaw, radius, leg, thick, deep, seed, moss=.4, count=9):
    at, d = Vector(at), Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-d.y, d.x, 0))
    mid = radius + thick / 2
    pieces = []
    for s in (-1, 1):
        n = max(2, round(leg / .62))
        for i in range(n):
            pieces.append((at + d * s * (mid + .02 * math.sin(i * 2 + s)) + UP * (leg * i / n), at + d * s * mid + UP * (leg * (i + 1) / n), d, .10 * (1 - i / n)))
    for i in range(count):
        a, b = math.pi * i / count, math.pi * (i + 1) / count
        p, q = (at + d * math.cos(t) * mid + UP * (leg + math.sin(t) * mid) for t in (a, b))
        way = (q - p).normalized() * .02
        pieces.append((p - way, q + way, None, 0))
    for i, (p, q, _, fat) in enumerate(pieces):
        start = len(m.v)
        bar(m, p, q, deep * (1 + .06 * math.sin(i * 1.9 + seed)) + fat, thick * (1 + .07 * math.sin(i * 2.7 + seed)) + fat, STONES[(i * 3 + seed) % 4], "zone_stone", up=side, cuts=2, seed=seed + i, chamfer=.07, soft=.10)
        for k in range(start, len(m.v)):
            v = m.v[k]
            c = Vector(m.c[k][:3])
            m.c[k] = (*mix(c, mix(MOSS, MOSS_PALE, noise.noise(Vector(v) * 2) * .5 + .5), moss_at(v, moss, seed) * .75), 1.0)


def reed_arch(g):
    m, r = Mesh("reed_arch", 9000), random.Random(9)
    base = min(g(-2, 0), g(2, 0)) - .25
    arch(m, (0, 0, base), 0, 1.75, 2.0, .62, .80, 3, .42, 11)
    for s in (-1, 1):
        slab(m, (s * 2.07, 0, g(s * 2.07, 0)), .72, .66, -.5, .16, STONE_WARM, 12, 5 + s, .07, .5)
    top = base + 2.0
    a, b = Vector((-1.66, -.1, top + .55)), Vector((1.66, -.1, top + .55))
    rope = [a.lerp(b, i / 12) - UP * .34 * math.sin(math.pi * i / 12) for i in range(13)]
    tube(m, [(p, .022) for p in rope], 5, ROPE, "zone_solid", cap=False)
    for i, k in enumerate((2, 5, 8, 10)):
        p = rope[k]
        tube(m, [(p, .012), (p - UP * .28, .012)], 4, ROPE, "zone_solid", cap=False)
        q = p - UP * .28
        if i in (0, 2):
            tube(m, [(q, .05), (q - UP * .04, .16 if i == 0 else .12), (q - UP * .13, .17 if i == 0 else .125), (q - UP * .16, .13)], 9, STRAW, "zone_solid")
            for j in range(4):
                t = TAU * j / 4 + .4
                e = q + Vector((math.cos(t) * .10, math.sin(t) * .10, -.16))
                tube(m, [(e, .008), (e - UP * .12, .008)], 3, ROPE, "zone_solid", cap=False)
                tube(m, [(e - UP * .12, .024), (e - UP * (.40 + .09 * j), .024)], 6, mix(STRAW, WOOD_PALE, j / 4), "zone_solid")
        else:
            ring = [q + Vector((math.cos(TAU * j / 10) * .13, 0, -.13 + math.sin(TAU * j / 10) * .13)) for j in range(11)]
            tube(m, [(w, .022) for w in ring], 5, STRAW, "zone_solid", cap=False)
            for j in range(7):
                leaf(m, q - UP * .26, (.55 * (j - 3) / 3, .1 * (j % 2), -1), (0, 1, 0), .34, .022, STRAW, GOLD, 0, .6)
    vine(m, [(-2.42, -.42, base + .2), (-2.40, -.44, base + 1.2), (-2.25, -.44, base + 2.3), (-1.75, -.44, base + 3.4), (-.9, -.44, base + 4.2), (.1, -.42, base + 4.45)], 4, .20, .13, out=(0, -1, 0))
    vine(m, [(2.40, -.42, base + .3), (2.42, -.42, base + 1.3), (2.32, -.42, base + 2.1)], 5, .18, .15, out=(0, -1, 0))
    bench(m, 3.75, -.5, g(3.75, -.5), .12, 2, 1.9)
    for i in range(7):
        x, y = (.4 * (-1) ** i, -2.6 + .95 * i) if i < 6 else (1.6, -1.7)
        slab(m, (x, y, g(x, y)), .46, .36, -.3, .05, STONES[i % 4], 9, 40 + i, .12, .25, i)
    for i in range(16):
        x, y = r.choice((-1, 1)) * r.uniform(2.6, 4.6), r.uniform(-1.5, 1.8)
        if x > 2.5 and y < .4:
            y += 1.4
        z = g(x, y)
        grass(m, (x, y, z), 9, i, 1.15, GRASS_LOW, STRAW, .34)
    for i, (x, y, k) in enumerate(((-3.1, -.5, .55), (-2.7, -1.2, .36), (2.9, 1.0, .42))):
        rock(m, (x, y, g(x, y) + k * .2), (k * 1.2, k, k * .8), 60 + i, STONE_GREY, .4)
    return m


def edge_point(a, rx, ry, seed, rough, lift=0.0):
    d = Vector((math.cos(a), math.sin(a), 0))
    bump = 1 + rough * noise.noise(d * 1.7 + Vector((seed * 3.1, 1, 0))) * 1.6 + rough * .5 * noise.noise(d * 4.3 + Vector((seed, 7, .3)))
    return Vector((d.x * (rx * bump + lift), d.y * (ry * bump + lift), 0))


def shore_stone(g):
    m, r = Mesh("shore_stone", 6000), random.Random(15)
    rx, ry, seed, rough = 3.1, 2.2, 7, .05
    slab(m, (0, 0, 0), rx, ry, -1.7, .82, STONE, 26, seed, rough, .42, edge=.10)
    for i, z in enumerate((.06, .20, .33, .43)):
        pts = []
        for k in range(30):
            a = -2.75 + 2.45 * k / 29
            p = edge_point(a, rx, ry, seed, rough, .035)
            pts.append((p.x, p.y, z + .010 * math.sin(k * 1.1 + i * 2)))
        line(m, pts, .026 if i != 1 else .034, INK, lambda p: Vector((p.x / rx, p.y / ry, 0)), .010)
    middle = -1.42

    def on(u, w):
        p = edge_point(middle + u / 2.9, rx, ry, seed, rough, .045)
        return Vector((p.x, p.y, .585 + w))

    out = lambda p: Vector((p.x / rx, p.y / ry, 0))
    shape = [(-.27, 0), (-.16, .070), (.02, .095), (.18, .050), (.27, .0), (.18, -.050), (.02, -.080), (-.16, -.055), (-.27, 0)]
    line(m, [on(*q) for q in shape], .020, INK, out, .012)
    line(m, [on(*q) for q in ((.26, 0), (.40, .085), (.36, 0), (.40, -.085), (.26, 0))], .018, INK, out, .012)
    line(m, [on(*q) for q in ((-.13, .06), (-.10, 0), (-.13, -.05))], .014, INK, out, .012)
    for x in (0, .09, .17):
        line(m, [on(x, .055), on(x + .03, 0), on(x, -.045)], .010, INK, out, .012)
    line(m, [on(-.205, .022), on(-.185, .022)], .022, INK, out, .013)
    for i in range(4):
        block(m, (3.9 + .05 * i, 1.3 - .78 * i, .30 - .26 * i - .30), (1.7, .84, .9), .06, STONES[i % 4], i + 5, .40 - .08 * i, 2, .06)
    slab(m, (-3.75, -.55, g(-3.75, -.55)), .62, .50, -.6, .50, STONE_GREY, 13, 33, .08, .25)
    tip = g(-3.75, -.55) + .50
    for i in range(4):
        line(m, [(-4.12 + .74 * k / 10, -.55 - .27 + .16 * i + .040 * math.sin(k * 1.15 + i * .9), tip + .01) for k in range(11)], .022, INK, (0, 0, 1), .012)
    for i, (x, y, k) in enumerate(((-2.9, 1.7, .62), (3.0, 2.5, .50), (5.2, .4, .62), (1.2, -2.9, .5), (-1.4, -3.1, .42))):
        z = g(x, y)
        rock(m, (x, y, z + k * .22), (k * 1.25, k, k * .8), 21 + i, STONE_GREY, .4 if z > -.2 else .1)
    for i in range(16):
        x, y = r.choice((-1, 1)) * r.uniform(1.4, 4.6), r.uniform(2.0, 3.2)
        grass(m, (x, y, g(x, y)), 8, i, .95, GRASS_LOW, STRAW, .3)
        if i % 4 == 0:
            flower(m, (x + .3, y + .2, g(x + .3, y + .2)), i)
    for i in range(7):
        fallen(m, (r.uniform(-2, 2), r.uniform(-1.1, 1.2), .82), i)
    return m


def observatory(g):
    m, r = Mesh("cloud_terrace", 9000), random.Random(21)
    low = min(g(*spot(4.2, TAU * i / 12)) for i in range(12))
    base = max(g(*spot(3.5, TAU * i / 12)) for i in range(12))
    slab(m, (0, 0, 0), 4.4, 4.0, low - .5, base + .30, STONE_WARM, 30, 2, .045, .42, edge=.12)
    slab(m, (.1, .1, base + .28), 3.5, 3.15, 0, .30, STONE, 28, 4, .035, .25, edge=.10)
    top = base + .58
    for i in range(12):
        a = TAU * i / 12
        x, y = spot(2.25, a)
        line(m, [(x * .55, y * .55, top), (x * .8, y * .8, top), (x * 1.22, y * 1.22, top)], .022, STONE_DEEP, (0, 0, 1), .012)
    for rad in (1.22, 2.75):
        line(m, [(*spot(rad, TAU * k / 40), top) for k in range(41)], .030, STONE_DEEP, (0, 0, 1), .012)
    for i in range(3):
        y = -4.35 - .62 * i
        z = base + .30 - .26 * (i + .2)
        ground = g(0, y)
        if z < ground + .02:
            z = ground + .05
        block(m, (0, y, (z + ground - .4) / 2), (2.3 - .1 * i, .76, z - ground + .4), 0, STONES[i], 3 + i, .3, 3, .06)
    slab(m, (0, 1.15, top), .78, .54, -.02, .46, STONE_PALE, 16, 9, .05, .12, .1, .06)
    desk = top + .47
    turn = Matrix.Translation((0, 1.12, desk)) @ Matrix.Rotation(.16, 4, "Z")
    book = Mesh("book")
    bar(book, (-.40, 0, .014), (.40, 0, .014), .58, .03, lin("#9A6A47"), "zone_solid", cuts=2, seed=1, chamfer=.008)
    for s in (-1, 1):
        rows, v, c = 7, [], []
        for i in range(rows):
            t = i / (rows - 1)
            for y in (-.265, .265):
                v.append((s * (.004 + .375 * t), y, .036 + .058 * math.sin(math.pi * min(1, t * 1.15) * .9) * (1 - t * .55)))
                c.append(tuple(PAPER * (.86 + .14 * min(1, t * 3))))
        f = [(i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1) if s > 0 else (i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(rows - 1)]
        book.add(v, f, None, c, None, "zone_solid")
        for q, (cy, k) in enumerate(((.11, 1.0), (-.10, .78))):
            puff = [(s * .19 + k * .105 * math.cos(TAU * i / 26) * (1 + .20 * math.cos(5 * TAU * i / 26)), cy + k * .050 * math.sin(TAU * i / 26) * (1 + .24 * math.cos(5 * TAU * i / 26)), .098 - .030 * abs(s * .19) / .19) for i in range(27)]
            line(book, puff, .010, lin("#7D8FA0"), (0, 0, 1), .004)
    b = len(m.v)
    for q in book.mats:
        if q not in m.mats:
            m.mats.append(q)
    m.v += [tuple(turn @ Vector(p)) for p in book.v]
    m.n += [tuple(turn.to_3x3() @ Vector(p)) for p in book.n]
    m.c += book.c
    m.uv += book.uv
    m.f += [tuple(i + b for i in q) for q in book.f]
    m.m += [m.mats.index(book.mats[i]) for i in book.m]
    bench(m, -2.15, .7, top - .05, 1.35, 3, 1.6)
    slab(m, (1.95, .9, top), .42, .38, -.02, .42, STONE_WARM, 12, 15, .06, .25)
    slab(m, (2.1, -.5, top), .38, .36, -.02, .36, STONE_GREY, 12, 17, .06, .25)
    for i in range(22):
        a = r.random() * TAU
        if abs(math.sin(a) + 1) < .12:
            continue
        x, y = spot(r.uniform(4.5, 5.0), a)
        grass(m, (x, y, g(x, y)), 7, i, .42, GRASS_LOW, STRAW)
        if i % 3 == 0:
            flower(m, (x * 1.05, y * 1.05, g(x * 1.05, y * 1.05)), i)
    for i, (a, k) in enumerate(((2.6, .8), (.5, .62), (3.5, .5))):
        x, y = spot(4.7, a)
        rock(m, (x, y, g(x, y) + k * .25), (k * 1.2, k, k), 70 + i, STONE_GREY, .45)
    vine(m, [(3.9, -1.2, base + .28), (4.25, -1.35, base - .1), (4.4, -1.4, low - .2)], 6, .17, .10, out=(1, -.3, 0))
    return m


def wind_ledge(g):
    m, r = Mesh("wind_ledge", 6000), random.Random(31)
    slab(m, (0, -.4, 0), 3.5, 4.3, -1.0, .30, ROCK, 26, 11, .08, .30, edge=.16)
    slab(m, (.1, -2.1, 0), 2.9, 3.6, -2.0, -.7, STONE_WARM, 22, 13, .10, .1, edge=.25)
    slab(m, (0, -.8, 0), 2.2, 3.4, -3.3, -1.7, ROCK * .9, 18, 14, .12, .0, edge=.35)
    slab(m, (.2, .4, 0), 1.7, 2.4, -4.6, -3.0, STONE_WARM * .85, 16, 16, .12, .0, edge=.4)
    slab(m, (.4, -2.4, .30), .92, .66, -.03, .24, STONE_PALE, 14, 18, .07, .15, .3)
    for i, (x, y) in enumerate(((.02, -2.10), (.86, -2.62))):
        rock(m, (x, y, .60), (.13, .10, .09), i, STONE_GREY, rows=6, sides=9)
    v = [(-.02, -2.62, .565), (.80, -2.80, .565), (.94, -2.18, .565), (.10, -2.02, .565)]
    m.add(v, [(0, 1, 2, 3)], [(0, 0, 1)] * 4, tuple(PAPER), None, "zone_solid")
    line(m, [(.2 + .52 * k / 8, -2.45 + .03 * math.sin(k * 1.7), .567) for k in range(9)], .012, INK, (0, 0, 1), .004)
    slab(m, (-1.4, -1.9, .30), .44, .40, -.03, .40, STONE_GREY, 12, 19, .07, .3)
    slab(m, (-1.25, -3.0, .30), .40, .38, -.03, .34, STONE_WARM, 12, 20, .07, .3)
    for i, (x, y, k) in enumerate(((-2.6, 2.2, 1.0), (2.7, 1.9, 1.25), (3.2, .5, .6), (-3.0, .7, .55))):
        rock(m, (x, y, .25 + k * .15), (k * 1.1, k, k * 1.1), 80 + i, ROCK, .35, rows=8, sides=12)
    for i in range(16):
        x, y = r.choice((-1, 1)) * r.uniform(1.6, 3.0), r.uniform(-2.8, 2.4)
        grass(m, (x, y, .28), 7, i, .40, GRASS_LOW, STRAW)
        if i % 4 == 0:
            flower(m, (x * .8, y, .30), i, .28)
    vine(m, [(-2.6, -3.0, .25), (-2.9, -3.3, -.4), (-2.8, -3.4, -1.5)], 8, .18, .11, out=(-.4, -1, 0))
    vine(m, [(1.6, -4.3, .25), (1.8, -4.8, -.3), (1.75, -4.9, -1.7)], 9, .18, .11, out=(.2, -1, 0))
    return m


def cold_cave(g):
    m, r = Mesh("echo_cave", 9000), random.Random(8)
    n, loops, colors = 20, [], []

    def half(y, w, h, rough, seed, inner):
        ring = []
        floor = g(0, max(-7.5, min(5.5, y)))
        for i in range(n + 1):
            a = math.pi * i / n
            d = Vector((math.cos(a), y * .22, math.sin(a)))
            k = 1 + rough * (1.5 * noise.noise(d * 1.6 + Vector((seed, 0, 0))) + .7 * noise.noise(d * 4.0 + Vector((0, seed, 0))))
            strata = 1 + (.028 if inner else .05) * math.sin(math.sin(a) * h * 4.2 + y * .7)
            x, z = math.cos(a) * w * k * strata, floor + math.sin(a) * h * k
            if i in (0, n):
                z = min(g(x, y), floor) - 1.0
            ring.append(Vector((x, y, z)))
        return ring

    for t in (1.0, .985, .93, .82, .66, .48, .30, .15, .05):
        y = -6.0 + 13.2 * t
        k = math.sqrt(max(.0009, 1 - t ** 3.4))
        loops.append((half(y, 6.3 * k, 6.7 * k, .13, 3, False), False))
    loops.append((half(-6.4, 5.4, 5.9, .11, 3, False), False))
    loops.append((half(-6.5, 4.3, 4.9, .09, 5, True), True))
    for t in (.03, .12, .25, .40, .55, .70, .82, .91, .97, 1.0):
        y = -6.0 + 11.0 * t
        k = math.sqrt(max(.0009, 1 - t ** 4.2))
        loops.append((half(y, (3.5 + .5 * math.sin(t * 5)) * k, (4.3 + .4 * math.sin(t * 4 + 1)) * k, .08, 5, True), True))
    v = [p for ring, _ in loops for p in ring]
    w = n + 1
    f = [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(len(loops) - 1) for i in range(n)]
    normal = smooth(v, f)
    c = []
    for q, (ring, inner) in enumerate(loops):
        for i, p in enumerate(ring):
            up = normal[q * w + i].normalized().z if normal[q * w + i].length else 0
            band = .5 + .5 * math.sin(p.z * 3.6 + 2 * noise.noise(p * .35))
            tone = mix(ROCK_COLD, STONE_WARM, .16 + .34 * band)
            if inner:
                tone = mix(tone, lin("#8E94A6"), .35 * (q - 9) / 11) * (.93 - .018 * (q - 9))
            else:
                tone = mix(tone, SNOW, step(.42, .70, up + .22 * noise.noise(p * .8)))
            c.append(tuple(tone))
    m.add(v, f, normal, c, [skin(p, .5) for p in v], "zone_stone")
    lip = loops[10][0]
    for i in range(4, 17):
        for q in range(2):
            p = lip[i].lerp(lip[i + 1], .25 + .5 * q)
            long = r.uniform(.25, .95) * (1.15 - abs(i - 10) / 9)
            tube(m, [(p + Vector((0, .06, .12)), .085), (p + Vector((0, .05, -long * .4)), .050), (p + Vector((0, .05, -long)), .004)], 6, mix(lin("#CFE6EE"), SNOW, r.random()), "zone_solid", cap=False)
    x, y = 3.6, -8.0
    z = g(x, y)
    for i, k in enumerate((.50, .40, .31, .22, .14)):
        slab(m, (x + .03 * math.sin(i * 2), y + .03 * math.cos(i * 3), z), k, k * .86, -.2 if i == 0 else 0, .20 - .018 * i, (ROCK_COLD, STONE_GREY)[i % 2], 11, 90 + i, .10, 0, i, .06, top=SNOW if i in (0, 4) else None)
        z += .19 - .018 * i
    for i in range(12):
        side = r.choice((-1, 1))
        x, y, k = side * r.uniform(4.2, 6.6), r.uniform(-7.6, -5.2), r.uniform(.45, 1.05)
        rock(m, (x, y, g(x, y) + k * .2), (k * 1.2, k, k * .85), i + 100, ROCK_COLD, 0, SNOW, rows=7, sides=11, turn=i)
    for i in range(5):
        x, y, k = r.choice((-1, 1)) * r.uniform(1.9, 2.6), r.uniform(-2, 2.6), r.uniform(.25, .5)
        rock(m, (x, y, g(x, y) + k * .15), (k * 1.2, k, k * .8), i + 120, ROCK_COLD, 0, None, rows=6, sides=10)
    return m


def melt_pool(g):
    m, r = Mesh("melt_pool", 5000), random.Random(17)
    slab(m, (0, 0, 0), 3.3, 2.7, -.06, .055, SNOW_SHADE, 28, 3, .10, 0, edge=.05, top=SNOW)
    slab(m, (.1, 0, 0), 2.45, 1.95, .0, .066, lin("#7FB4BE"), 26, 6, .10, 0, edge=.012, top=lin("#8CC3CC"))
    for i in range(3):
        line(m, [(.6 + math.cos(TAU * k / 30) * (.22 + .26 * i), .3 + math.sin(TAU * k / 30) * (.18 + .22 * i), .067) for k in range(31)], .026, lin("#D9F0F2"), (0, 0, 1), .008)
    for i, (x, y) in enumerate(((-1.1, -.8), (-.5, .9), (1.6, -.7))):
        slab(m, (x, y, .05), .34, .24, 0, .05, SNOW, 9, 40 + i, .16, 0, i, .02, top=SNOW)
    for i in range(11):
        a = TAU * i / 11 + r.uniform(-.1, .1)
        if i in (2, 8):
            continue
        k = r.uniform(.42, .85)
        x, y = 3.45 * math.cos(a), 2.85 * math.sin(a)
        rock(m, (x, y, k * .22), (k * 1.25, k, k * .85), i + 50, ROCK_COLD, 0, SNOW, rows=7, sides=11, turn=a)
    rock(m, (1.5, 2.9, 1.0), (1.35, .95, 1.75), 66, ROCK_COLD, 0, SNOW, rows=10, sides=14)
    rock(m, (.75, 1.6, 2.35), (1.0, 1.25, .48), 67, ROCK_COLD, 0, SNOW, rows=8, sides=13, foot=-.8)
    for i in range(7):
        x, y = .28 + .15 * i, .62 + .12 * (i % 3)
        long = (.75, .4, .95, .55, .8, .35, .5)[i]
        tube(m, [((x, y, 2.18), .075), ((x, y, 2.18 - long * .45), .045), ((x, y, 2.18 - long), .004)], 6, mix(lin("#CFE6EE"), SNOW, i / 7), "zone_solid", cap=False)
    return m


def ancient_trace(g):
    m, r = Mesh("ancient_trace", 7000), random.Random(44)
    wide, tall, nx, nz = 11.0, 6.6, 60, 38
    low = min(g(x, 0) for x in range(-5, 6)) - .8
    bumps = ((-2.35, 2.05, 1.35), (.15, 2.75, 1.75), (2.65, 1.95, 1.30), (-1.0, 1.4, 1.4), (1.4, 1.4, 1.5))

    def mask(x, z):
        d = max(q - math.hypot((x - a) * .92, z - b) for a, b, q in bumps)
        return step(-.10, .34, min(d, (z - .62) * .8 + .1 * math.sin(x * 1.4)))

    def face(x, z):
        u = z + .16 * math.sin(x * .55 + 1) + .22 * noise.noise(Vector((x * .35, z * .5, 1)))
        layer = .13 * abs((u * 1.25) % 1 - .5) + .10 * math.floor(u * 1.25) % .17
        rough = .16 * noise.noise(Vector((x * .8, z * 1.6, 5))) + .5 * noise.noise(Vector((x * .22, z * .25, 9)))
        return -(layer + rough) - .10 * z + .52 * mask(x, z) + .9 * step(3.6, 5.5, abs(x)) ** 2

    v, c = [], []
    for j in range(nz + 1):
        for i in range(nx + 1):
            x = wide * (i / nx - .5)
            cap = tall * (.80 + .20 * math.cos(x * .42 + .5) + .06 * noise.noise(Vector((x * .9, 3, 3))))
            z = low + (cap - low) * j / nz
            v.append(Vector((x, face(x, z), z)))
            u = z + .16 * math.sin(x * .55 + 1) + .22 * noise.noise(Vector((x * .35, z * .5, 1)))
            tone = mix(lin("#C3A98C"), ROCK_COLD, .35 + .35 * math.sin(math.floor(u * 1.25) * 2.4) + .3 * noise.noise(Vector((x, z, 2))))
            tone = tone * (1 - .16 * step(.40, .5, abs((u * 1.25) % 1 - .5)))
            k = mask(x, z)
            tone = mix(tone, lin("#A98B72"), k * .55) * (1 - .22 * k * (1 - k) * 4 * .7)
            tone = mix(tone, SNOW, step(.955, .985, j / nz + .02 * noise.noise(Vector((x * 2, 0, 0)))))
            c.append(tuple(tone))
    w = nx + 1
    f = [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(nz) for i in range(nx)]
    back = len(v)
    crest = [nz * w + i for i in range(w)]
    for k, (y, drop) in enumerate(((.55, -.10), (1.5, .5), (2.4, 1.6), (3.0, 6.0))):
        for i in range(w):
            p = v[crest[i]]
            v.append(Vector((p.x * (1 - .03 * k), p.y + y + .2 * noise.noise(Vector((p.x, k, 0))), max(low, p.z - drop))))
            c.append(tuple(SNOW if k < 2 else mix(SNOW_SHADE, ROCK_COLD, .4 * (k - 1))))
    rows = [crest] + [[back + k * w + i for i in range(w)] for k in range(4)]
    f += [(a[i], a[i + 1], b[i + 1], b[i]) for a, b in zip(rows, rows[1:]) for i in range(nx)]
    m.add(v, f, None, c, [(p.x * .55, p.z * .55 + p.y * .4) for p in v], "zone_stone")
    for i, (x, y, k) in enumerate(((-5.6, .4, 1.9), (5.7, .6, 2.1), (-4.9, -1.1, .85), (5.0, -1.2, .75), (-3.6, -1.5, .45), (3.4, -1.7, .5))):
        rock(m, (x, y, g(x, y) + k * .35), (k * 1.05, k, k * 1.25), 130 + i, ROCK_COLD, 0, SNOW, rows=9, sides=13)
    slab(m, (0, -3.1, g(0, -3.1)), 1.55, 1.15, -.5, .10, ROCK_COLD, 16, 77, .10, 0, .2, .07)
    z = g(0, -3.1) + .112
    for a, k in ((-.62, .34), (-.05, .42), (.56, .34)):
        q = 1.57 + a
        tip = Vector((math.cos(q) * .55, -3.2 + math.sin(q) * .50, z))
        line(m, [(0 + (tip.x) * .45 + math.cos(TAU * t / 14) * .15 * k * 2, -3.2 + (tip.y + 3.2) * .95 + math.sin(TAU * t / 14) * .22 * k * 1.6, z) for t in range(15)], .045, lin("#8F8078"), (0, 0, 1), .006)
    line(m, [(math.cos(TAU * t / 20) * .36, -3.38 + math.sin(TAU * t / 20) * .26, z) for t in range(21)], .05, lin("#8F8078"), (0, 0, 1), .006)
    return m


def fall_perch(g):
    m, r = Mesh("fall_perch", 9000), random.Random(52)
    slab(m, (0, 0, 0), 4.2, 3.5, -.9, 0.0, ROCK, 28, 6, .10, .55, edge=.22, top=lin("#A9C06B"))
    slab(m, (.2, .1, 0), 3.5, 2.9, -2.6, -.7, STONE_WARM, 22, 7, .13, .05, edge=.4)
    slab(m, (-.1, .1, 0), 2.3, 2.0, -4.6, -2.2, ROCK * .92, 18, 8, .15, 0, edge=.6)
    slab(m, (.1, 0, 0), 1.1, 1.0, -6.4, -4.1, STONE_WARM * .86, 14, 9, .18, 0, edge=.6)
    for i, (x, y, k) in enumerate(((-2.7, 1.5, .85), (2.9, 1.3, 1.05), (-3.1, -.6, .5), (1.4, 2.6, .6))):
        rock(m, (x, y, k * .2), (k * 1.2, k, k), 140 + i, ROCK, .5)
    for i in range(24):
        x, y = spot(r.uniform(1.6, 3.4), r.random() * TAU)
        grass(m, (x, y * .8, 0), 7, i, .38)
        if i % 3 == 0:
            flower(m, (x * .8, y * .7, 0), i)
    for i in range(11):
        a = TAU * i / 11 + .2
        x, y = 4.15 * math.cos(a), 3.45 * math.sin(a)
        long = r.uniform(1.6, 3.8)
        vine(m, [(x * .95, y * .95, .02), (x * 1.03, y * 1.03, -.5), (x * 1.0, y * 1.0, -long)], 20 + i, .20, .13, out=(math.cos(a), math.sin(a), 0))
    return m
