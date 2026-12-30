import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paintkit import *

BARK_LOW, BARK, BARK_HIGH = lin("#6A482C"), lin("#96693E"), lin("#C39560")
GREEN = (lin("#5B8A3A"), lin("#9DBB48"), lin("#E9E27C"))
ROSE = (lin("#D77F98"), lin("#F7AFBF"), lin("#FFE9E4"))
SPRUCE = (lin("#4E7F42"), lin("#86AC4C"), lin("#D2D872"))
RIME = (lin("#5E9474"), lin("#A9CDB4"), lin("#FBF6E8"))
WILLOW = (lin("#6C953E"), lin("#A9C255"), lin("#EAE389"))
BREEZE = (lin("#74953E"), lin("#B2C052"), lin("#EEE286"))
BUSH = (lin("#5A8636"), lin("#97B546"), lin("#E2DD76"))


def tone(shades, t):
    return mix(shades[0], shades[1], t * 2) if t < .5 else mix(shades[1], shades[2], t * 2 - 1)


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
            f += [(a, b, c), (b, d, c)] if j % 2 else [(a, b, d), (a, d, c)]
    k = 1 + (rows - 2) * cols
    f += [(k + i, k + (i + 1) % cols, len(v) - 1) for i in range(cols)]
    return v, f


LITE = [False]
VARY = [0]


def crown(mesh, lobes, seed, leaves, shades, mat, sway=.45, flat=.66, leaf_size=1.0):
    if VARY[0]:
        w = random.Random(seed * 10 + VARY[0])
        big = max(q for _, q, *_ in lobes)
        lobes = [((p[0] + w.uniform(-.24, .24) * q, p[1] + w.uniform(-.24, .24) * q, p[2] + w.uniform(-.24, .16) * q), q * (w.uniform(.94, 1.06) if q == big else w.uniform(.80, 1.20)), a, b) for p, q, a, b in lobes]
        seed += VARY[0] * 7
    if LITE[0]:
        lobes = [(p, q, max(4, a - 2), max(6, round(b * .66))) for p, q, a, b in lobes]
    r = random.Random(seed)
    middle = sum((Vector(p) * q for p, q, *_ in lobes), Vector()) / sum(q for _, q, *_ in lobes)
    low, high = min(p[2] - q * flat for p, q, *_ in lobes), max(p[2] + q * .86 for p, q, *_ in lobes)

    def buried(p, skip):
        return max((1 - (p - Vector(at)).length / size for k, (at, size, *_) in enumerate(lobes) if k != skip), default=-1)

    def shade(p, d, skip):
        k = .02 + .74 * (d.z * .5 + .5) ** 1.15 + .22 * (p.z - low) / (high - low) + .05 * (d.x - d.y)
        near = max(0.0, 1 + min(0, buried(p, skip)) * 4)
        return max(0, min(1, k - .42 * near * max(0, .75 - d.z)))

    for k, (at, size, rows, cols) in enumerate(lobes):
        at = Vector(at)
        dirs, f = ball(rows, cols)
        v = []
        for d in dirs:
            bump = noise.noise(d * 2.1 + Vector((seed * 3.1, k * 5.7, 1.3)))
            puff = abs(noise.noise(d * 3.3 + Vector((k * 2.3, seed, 4.1))))
            v.append(at + Vector((d.x, d.y, d.z * (.86 if d.z > 0 else flat))) * size * (1 + .07 * bump + .10 * puff))
        n = [d * 1.0 + (p - middle).normalized() * .22 for d, p in zip(dirs, v)]
        keep = [q for q in f if min(buried(v[i], k) for i in q) < .10]
        used = sorted({i for q in keep for i in q})
        order = {i: j for j, i in enumerate(used)}
        mesh.add([v[i] for i in used], [tuple(order[i] for i in q) for q in keep], [n[i] for i in used],
                 [(*tone(shades, shade(v[i], dirs[i], k)), 1 - sway) for i in used], [dirs[i].copy() for i in used], mat)
    total = sum(q * q for _, q, *_ in lobes)
    for k, (at, size, *_) in enumerate(lobes):
        at = Vector(at)
        for _ in range(round(leaves * size * size / total)):
            for _ in range(20):
                d = Vector((r.gauss(0, 1), r.gauss(0, 1), r.gauss(-.05, .8))).normalized()
                p = at + Vector((d.x, d.y, d.z * (.86 if d.z > 0 else flat))) * size * 1.03
                if buried(p, k) < 0 and d.z > -.75:
                    break
            down = Vector((r.uniform(-.7, .7), r.uniform(-.7, .7), -1))
            down = (down - d * down.dot(d)).normalized()
            down = (down * .95 + d * .20).normalized()
            side = d.cross(down).normalized()
            s = size * r.uniform(.20, .30) * leaf_size
            tip = [(-.74, .10), (-.96, .50), (-.62, .90), (0, 1.04), (.62, .90), (.96, .50), (.74, .10)]
            v = [p - d * .05 * size - down * s * .35] + [p + side * x * s + down * y * s * .8 + d * .03 * size for x, y in tip]
            base = shade(p, d, k)
            c = [(*tone(shades, base), .6)] + [(*tone(shades, min(1, base + (.07 if 0 < i < 6 else .0))), .5) for i in range(7)]
            mesh.add(v, [(0, i, i + 1) for i in range(1, 7)], [d * .7 + (p - middle).normalized() * .5] * 8, c, [d.copy()] * 8, mat.replace("zone_", "zone_tuft_"))


def limb(mesh, path, sides, roots=0, dark=0.0):
    sides = max(4, sides // 2) if LITE[0] else sides
    v, f, uv, c = [], [], [], []
    far = 0.0
    top = max(p[2] for p, _ in path)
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
            uv.append((i / sides * max(1, round(path[0][1] * 3)), far * .42))
            k = .5 + .35 * math.sin(t * 2 + j) - dark
            c.append((*((mix(BARK_LOW, BARK, k * 2) if k < .5 else mix(BARK, BARK_HIGH, k * 2 - 1)) * ((.42 + .58 * max(0, min(1, p.z / .8))) if roots else 1)), 1 - .3 * max(0, p.z / max(top, 1)) ** 2))
    n = sides + 1
    for j in range(len(path) - 1):
        f += [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for i in range(sides)]
    normal = smooth(v, f)
    for j in range(len(path)):
        normal[j * n] = normal[j * n + sides] = normal[j * n] + normal[j * n + sides]
    mesh.add(v, f, normal, c, uv, "zone_bark")


def oak(leaves=90, name="oak"):
    m = Mesh(name, 1606)
    limb(m, [((0, 0, -.35), .86), ((.04, 0, .15), .64), ((.30, .02, .95), .46), ((.12, .05, 1.9), .39), ((-.20, 0, 2.9), .37), ((-.08, 0, 4.0), .29), ((.15, 0, 5.3), .17)], 10, 5)
    limb(m, [((-.14, 0, 2.55), .27), ((-.8, .1, 3.45), .20), ((-1.7, .2, 4.5), .11), ((-2.3, .3, 5.3), .07)], 6, 0, .15)
    limb(m, [((-.1, 0, 2.3), .27), ((.75, -.2, 3.0), .20), ((1.6, -.35, 3.75), .11), ((2.4, -.4, 4.5), .07)], 6, 0, .15)
    limb(m, [((-.05, .05, 3.4), .14), ((.1, .9, 4.4), .10), ((-.2, 1.7, 5.3), .06)], 5, 0, .2)
    crown(m, [((.1, .1, 7.0), 2.40, 8, 14), ((-2.75, .2, 5.75), 1.72, 7, 11), ((2.85, -.35, 5.25), 1.55, 7, 10), ((.85, -2.05, 5.65), 1.50, 7, 10), ((-.5, 2.1, 5.9), 1.6, 6, 10), ((-1.55, -1.55, 6.5), 1.30, 6, 9), ((2.0, .9, 6.55), 1.35, 6, 9)], 5, leaves, GREEN, "zone_leaf")
    return m


def sakura(leaves=100):
    m = Mesh("sakura", 1606)
    limb(m, [((0, 0, -.3), .72), ((-.05, 0, .12), .52), ((-.34, .05, .8), .38), ((-.10, .05, 1.6), .33), ((.42, 0, 2.3), .28), ((.55, 0, 3.2), .20), ((.30, 0, 4.0), .12)], 10, 5)
    limb(m, [((-.08, 0, 1.55), .25), ((-.95, .1, 2.15), .19), ((-1.75, .15, 2.55), .12), ((-2.5, .2, 3.15), .07)], 6, 0, .1)
    limb(m, [((.42, 0, 2.2), .20), ((1.25, -.2, 2.65), .14), ((2.05, -.3, 3.2), .07)], 6, 0, .1)
    crown(m, [((.25, .1, 4.75), 1.70, 8, 13), ((-1.25, .35, 4.15), 1.30, 7, 11), ((-2.65, .2, 3.45), 1.12, 6, 10), ((1.75, .35, 4.0), 1.22, 7, 10), ((2.75, -.35, 3.35), .92, 6, 9), ((.35, -1.45, 3.95), 1.10, 6, 9), ((-.9, -1.15, 3.55), .92, 6, 9), ((.55, 1.45, 3.95), 1.10, 6, 9)], 9, leaves, ROSE, "zone_blossom", flat=.52, leaf_size=.95)
    return m


def _join_crowns(points, rings, tips, near, scale=1.0):
    """讓每層尖端伸入上層內側，保留枝梢、樹高、底部與原有面數。"""
    weights = (0, 0, 0, .22, .68, 1) if near else (0, 0, 1)
    for k, (tip, above) in enumerate(zip(tips, tips[1:])):
        # 上層基準取自本株實際的隨機高度，近遠景共同保留 0.56 公尺交疊。
        tall = 1.75 - .35 * (k + 1) / (len(tips) - 1)
        base = above[2] - scale * tall * (.86 if near else .88)
        dx, dy, dz = above[0] - tip[0], above[1] - tip[1], base + .56 * scale - tip[2]
        for row, weight in zip(rings[k], weights):
            if weight:
                for i in row:
                    x, y, z = points[i]
                    points[i] = (x + dx * weight, y + dy * weight, z + dz * weight)
        # 收小上層底部的空洞，遠景用原有底圈包住交界，避免仰視時透出天空。
        shrink = .24 if near else .12
        for i in rings[k + 1][0]:
            x, y, z = points[i]
            points[i] = (above[0] + shrink * (x - above[0]), above[1] + shrink * (y - above[1]), z)


def conifer(name, seed, shades, tiers=5, snow=False, near=True):
    r = random.Random(seed + VARY[0] * 17)
    m = Mesh(name, 790)
    limb(m, [((0, 0, -.35), .42), ((0, 0, .15), .30), ((.03, 0, 1.0), .21), ((0, 0, 1.9), .18)], 7, 4)
    lobes = 5
    rings, tips = [], []
    for k in range(tiers):
        t = k / (tiers - 1)
        rad, z = (1.95 * (1 - t) ** .85 + .62) * (1 + r.uniform(-.13, .10) * (1 - t)), 1.0 + 4.35 * t + r.uniform(-.36, .36) * math.sin(math.pi * t)
        lean, toward = r.uniform(.05, .15) * (1 - .6 * t), r.random() * TAU
        tall = 1.75 - .35 * t
        off = Vector((r.uniform(-.22, .22), r.uniform(-.22, .22), 0)) * (1 - .5 * t)
        spin = r.random() * TAU
        n = lobes * (4 if near else 2)
        rows = [(.40, .16, 0, .0), (.88, .00, .6, .06), (1.0, .10, 1.0, .46), (.86, .40, .6, .66), (.52, .70, .2, .62), (0, .86, 0, .72)] if near else [(.90, .00, .6, .10), (.94, .30, .8, .60), (0, .88, 0, .72)]
        v, c, uv, f, normal = [], [], [], [], []
        grow = [r.uniform(.80, 1.16) for _ in range(lobes)]
        for j, (q, h, lob, shade) in enumerate(rows):
            for i in range(n + 1):
                a = spin + TAU * i / n
                step_in = n // lobes
                bulge = abs(math.sin(math.pi * (i % step_in) / step_in)) ** .7
                g = 1 + (grow[(i // step_in) % lobes] - 1) * bulge
                reach = rad * q * (1 + lob * (.36 * bulge - .24)) * g
                drop = -lob * (.36 * bulge - .10) * (.7 + .3 * rad / 2.5)
                v.append(off + Vector((math.cos(a) * reach, math.sin(a) * reach, z + tall * h + drop - lean * reach * math.cos(a - toward) - lob * .20 * (g - 1) * rad)))
                k2 = shade * .84 - .10 + .30 * t + (.24 * bulge - .14) * lob
                if snow and h >= .10:
                    k2 = .30 + .85 * shade + .10 * bulge
                c.append((*tone(shades, max(0, min(1, k2))), 1 - .28 * ((z + tall * h) / 7.5)))
                uv.append((i / n * 3, -h * tall * .52 + k * .31))
                way = a + (0 if step_in < 3 else (((i % step_in) / step_in - .5) * .5 if i % step_in else 0))
                normal.append(Vector((math.cos(way), math.sin(way), -.5 if h == 0 or j == 0 else .25 + 1.3 * h)))
        w = n + 1
        for j in range(len(rows) - 1):
            f += [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for i in range(n)] if j < len(rows) - 2 else [(j * w + i, j * w + i + 1, (j + 1) * w + i) for i in range(n)]
        rings.append([range(len(m.v) + j * w, len(m.v) + (j + 1) * w) for j in range(len(rows))])
        tips.append(tuple(v[-1]))
        m.add(v, f, normal, c, uv, "zone_needle")
    _join_crowns(m.v, rings, tips, near)
    return m


def willow(leaves=24):
    r = random.Random(4)
    m = Mesh("willow", 1500)
    limb(m, [((0, 0, -.3), .66), ((0, 0, .15), .50), ((.18, 0, .9), .37), ((-.05, .04, 1.9), .31), ((.05, 0, 3.0), .20), ((0, 0, 3.8), .12)], 9, 5)
    limb(m, [((-.02, 0, 1.9), .19), ((-.7, .1, 2.6), .13), ((-1.3, .2, 3.3), .07)], 5, 0, .15)
    limb(m, [((.0, 0, 2.1), .19), ((.7, -.15, 2.75), .13), ((1.3, -.2, 3.3), .07)], 5, 0, .15)
    crown(m, [((0, 0, 4.35), 1.55, 7, 12), ((-1.35, .2, 3.85), 1.15, 6, 9), ((1.4, -.1, 3.8), 1.12, 6, 9), ((.2, 1.35, 3.8), 1.08, 6, 9), ((.1, -1.35, 3.85), 1.08, 6, 9)], 14, leaves, WILLOW, "zone_leaf", flat=.5)
    for i in range(30):
        a = TAU * i / 30 + r.uniform(-.1, .1)
        d, long, wide = r.uniform(1.75, 2.45), r.uniform(1.5, 2.6), r.uniform(.17, .27)
        out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        v, c, uv, f = [], [], [], []
        for j, (t, w) in enumerate(((0, .55), (.28, 1), (.55, .86), (.80, .55), (1, .10))):
            p = out * (d + .34 * math.sin(t * 2.2) - .10 * t) + UP * (3.95 - long * t)
            for s in (-1, 0, 1):
                v.append(p + side * s * wide * w + out * (.07 * w if s == 0 else 0))
                c.append((*tone(WILLOW, .72 - .55 * t + (.12 if s == 0 else 0) + (.18 if j == 4 else 0)), 1 - .25 - .55 * t))
                uv.append((s * .11 + i * .17, t * long * .42))
            if j:
                b = j * 3
                f += [(b - 3, b - 2, b + 1, b), (b - 2, b - 1, b + 2, b + 1)]
        m.add(v, f, [out + UP * .5] * len(v), c, uv, "zone_tuft_needle")
    return m


def windtree(leaves=34):
    m = Mesh("windtree", 1500)
    limb(m, [((0, 0, -.3), .62), ((0, 0, .12), .46), ((-.22, 0, .8), .34), ((.05, 0, 1.6), .28), ((.55, 0, 2.4), .22), ((1.0, 0, 3.2), .12)], 9, 5)
    limb(m, [((.0, 0, 1.5), .19), ((-.6, .15, 2.1), .13), ((-1.05, .2, 2.7), .07)], 5, 0, .1)
    crown(m, [((1.05, 0, 4.0), 1.45, 7, 12), ((2.35, .2, 3.6), 1.05, 6, 9), ((-.35, .25, 3.55), 1.12, 6, 10), ((-1.25, .2, 2.95), .82, 6, 8), ((1.0, -1.2, 3.35), 1.0, 6, 9), ((1.2, 1.25, 3.4), 1.0, 6, 9)], 22, leaves, BREEZE, "zone_leaf", flat=.45)
    return m


def shrub(leaves=26, shades=BUSH, name="shrub"):
    m = Mesh(name, 480)
    crown(m, [((0, 0, .42), .72, 6, 11), ((.66, .16, .30), .50, 5, 8), ((-.60, .26, .32), .54, 5, 8), ((.10, -.58, .27), .46, 5, 7)], 31, leaves, shades, "zone_leaf", sway=.12, flat=.7, leaf_size=1.15)
    return m


def blade(m, r, at, a, lean, tall, wide, shades, steps=2, loose=.8, tip=1.0):
    out = Vector((math.cos(a), math.sin(a), 0))
    side = Vector((-out.y, out.x, 0))
    v, c, n = [], [], []
    for j in range(steps + 1):
        t = j / steps
        p = Vector(at) + out * lean * t * t + UP * (tall * (t - .30 * t * t))
        k = wide * (1 - t ** 1.8) * (.75 + .5 * math.sin(math.pi * min(1, t * 1.3)))
        tint = (*tone(shades, min(1, .08 + t * .92 * tip)), 1 - loose * t * t)
        for s in ((-1, 1) if j < steps else (0,)):
            v.append(p + side * s * k)
            c.append(tint)
            n.append(UP + out * .5 + side * s * .3)
    f = [(j * 2, j * 2 + 1, j * 2 + 3, j * 2 + 2) for j in range(steps - 1)] + [((steps - 1) * 2, (steps - 1) * 2 + 1, steps * 2)]
    m.add(v, f, n, c, None, "zone_herb")


def flower(m, r, at, tall, petal, heart, size=.058):
    lean = Vector((r.uniform(-.06, .06), r.uniform(-.06, .06), 0))
    top = Vector(at) + lean + UP * tall
    side = Vector((.007, 0, 0))
    stem = (*lin("#6E9A45"), 1)
    m.add([Vector(at) - side, Vector(at) + side, top], [(0, 1, 2)], [UP] * 3, [stem, stem, (*stem[:3], .3)], None, "zone_herb")
    face = Vector((r.uniform(-.6, .6), r.uniform(-.6, .6), 1)).normalized()
    u = face.orthogonal().normalized()
    w = face.cross(u)
    spin = r.random() * TAU
    for i in range(5):
        a = spin + TAU * i / 5
        d, e = u * math.cos(a) + w * math.sin(a), u * -math.sin(a) + w * math.cos(a)
        v = [top, top + (d * .60 + e * .42) * size + face * .008, top + d * size + face * .014, top + (d * .60 - e * .42) * size + face * .008]
        m.add(v, [(0, 1, 2, 3)], [face] * 4, [(*(petal * .78), .3), (*petal, .3), (*petal, .3), (*petal, .3)], None, "zone_herb")
    v = [top + face * .022] + [top + (u * math.cos(TAU * i / 4) + w * math.sin(TAU * i / 4)) * size * .28 + face * .01 for i in range(4)]
    m.add(v, [(0, 1 + i, 1 + (i + 1) % 4) for i in range(4)], [face] * 5, (*heart, .3), None, "zone_herb")


GRASS = (lin("#7C9A3C"), lin("#A9BE4C"), lin("#EBE08A"))
HAY = (lin("#70803A"), lin("#B0AE4C"), lin("#F2D488"))
WHITE, LILAC, GOLD, MILK = lin("#FFF8E8"), lin("#B9A4E2"), lin("#F0B443"), lin("#F9E08E")


def grass(name, seed, blades, flowers, spread, shades=GRASS, tall=(.20, .46), ears=0):
    r = random.Random(seed)
    m = Mesh(name, 220)
    for k in range(blades):
        a, d = r.random() * TAU, spread * math.sqrt(r.random())
        blade(m, r, (math.cos(a) * d, math.sin(a) * d, -.02), a + r.uniform(-.9, .9), r.uniform(.10, .30), r.uniform(*tall), r.uniform(.026, .040), shades)
    for k in range(flowers):
        a = r.random() * TAU
        flower(m, r, (math.cos(a) * spread * .7, math.sin(a) * spread * .7, 0), r.uniform(.28, .42), (WHITE, WHITE, LILAC, MILK)[k % 4], GOLD)
    for k in range(ears):
        a = r.random() * TAU
        lean, high = r.uniform(.16, .30), r.uniform(.55, .74)
        out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        path = [out * lean * t * t + UP * high * (t - .16 * t ** 3) for t in (0, .4, .72)]
        m.add([path[0] - side * .006, path[0] + side * .006, path[1] + side * .006, path[1] - side * .006, path[2]], [(0, 1, 2, 3), (3, 2, 4)], [UP] * 5, [(*HAY[1], 1), (*HAY[1], 1), (*HAY[1], .7), (*HAY[1], .7), (*HAY[2], .4)], None, "zone_herb")
        way = (path[2] - path[1]).normalized() + out * .5
        for j in range(4):
            p = path[2] + way * .052 * j - UP * .006 * j * j
            for s in (-1, 1):
                q = p + (way * .080 + side * s * .044 + UP * .010)
                m.add([p, q - side * s * .030, q + way * .030, p + way * .040], [(0, 1, 2, 3)], [UP + out * .4] * 4, [(*(HAY[2] * .72), .35), (*HAY[2], .3), (*lin("#FBE7AE"), .3), (*HAY[2], .3)], None, "zone_herb")
    return m


def cattail():
    r = random.Random(12)
    m = Mesh("cattail", 300)
    stem = (lin("#5C7F3C"), lin("#8FA94C"), lin("#C9C877"))
    for a, out, h in ((.5, .10, 1.70), (2.4, .26, 1.45), (4.1, .24, 1.28), (5.6, .30, 1.08)):
        root = Vector((math.cos(a) * .07, math.sin(a) * .07, 0))
        tip = Vector((math.cos(a) * out, math.sin(a) * out, h))
        for spin in (0, math.pi / 2):
            s = Vector((math.cos(spin), math.sin(spin), 0)) * .017
            m.add([root - s * 1.2, root + s * 1.2, tip + s, tip - s], [(0, 1, 2, 3)], [UP] * 4, [(*stem[0], 1), (*stem[0], 1), (*stem[1], .72), (*stem[1], .72)], None, "zone_herb")
        d = (tip - root).normalized()
        brown, light = lin("#7E5438"), lin("#A87650")
        tube(m, [(tip - d * .02, .022, (*brown, .72)), (tip + d * .02, .052, (*brown, .72)), (tip + d * .24, .056, (*light, .7)), (tip + d * .29, .024, (*light, .7)), (tip + d * .38, .006, (*lin("#E3C98C"), .68))], 6, brown, "zone_solid", cap=False)
    for k in range(11):
        a = TAU * k / 11 + r.uniform(-.25, .25)
        blade(m, r, (math.cos(a) * .06, math.sin(a) * .06, 0), a, r.uniform(.22, .52), r.uniform(.85, 1.35), .030, stem, 4, .3)
    return m




def giant():
    m = oak(150, "giant")
    return m


SNOWY = (lin("#5E8478"), lin("#B4CCC8"), lin("#F5F5EE"))
FROSTY = (lin("#7C9A8C"), lin("#B9CDBE"), lin("#F1F3E8"))
BUILD = {"oak": oak, "sakura": sakura, "fir": lambda: conifer("fir", 3, SPRUCE, 4), "snowfir": lambda: conifer("snowfir", 8, RIME, 4, True), "willow": willow, "windtree": windtree, "shrub": shrub,
         "snowbush": lambda: shrub(20, SNOWY, "snowbush"), "giant": giant,
         "grass_a": lambda: grass("grass_a", 1, 20, 0, .24), "grass_b": lambda: grass("grass_b", 2, 16, 2, .26), "grass_c": lambda: grass("grass_c", 3, 12, 1, .16),
         "tuft": lambda: grass("tuft", 7, 14, 0, .20, HAY, (.22, .50), 1), "tuft_b": lambda: grass("tuft_b", 9, 16, 0, .20, GRASS, (.20, .44), 0), "tuft_snow": lambda: grass("tuft_snow", 5, 14, 0, .16, FROSTY, (.16, .34), 0), "cattail": cattail}


def bloom():
    r = random.Random(21)
    m = grass("bloom", 21, 7, 0, .24, GRASS, (.14, .28))
    for k in range(6):
        a = TAU * k / 6 + r.uniform(-.3, .3)
        d = r.uniform(.08, .30)
        flower(m, r, (math.cos(a) * d, math.sin(a) * d, 0), r.uniform(.16, .30), (WHITE, WHITE, WHITE, MILK)[k % 4], GOLD, r.uniform(.070, .100))
    return m


BUILD["bloom"] = bloom


def varied(make, k):
    VARY[0] = k
    m = make()
    VARY[0] = 0
    return m


def light(make):
    LITE[0] = True
    m = make()
    LITE[0] = False
    return m


FAR = {"oak": lambda: light(lambda: oak(0)), "sakura": lambda: light(lambda: sakura(0)), "giant": lambda: light(lambda: oak(24, "giant")), "shrub": lambda: light(lambda: shrub(0)), "fir": lambda: light(lambda: conifer("fir", 3, SPRUCE, 4, False, False))}
if __name__ == "__main__":
    reset()
    for make in BUILD.values():
        make().save()
