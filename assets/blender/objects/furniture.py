import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paintkit import *

OAK, HONEY, PALE, DARK, ROPE = (lin(h) for h in ("#A87C58", "#C1976C", "#D2AE82", "#7E583F", "#DCC296"))
SAND, CREAM, WARM, SLATE, MOSS = (lin(h) for h in ("#C9B08C", "#E0CDA8", "#B79A78", "#A08C7A", "#8FA050"))
STRAW, GOLD, BURNT = (lin(h) for h in ("#D9A94E", "#F0CB74", "#A9743A"))
CLAY, CLAY_LIGHT, CLAY_DARK, SOIL = (lin(h) for h in ("#BA7858", "#D6956F", "#8E523C", "#5D4233"))
LEAF_LOW, LEAF_HIGH = lin("#5F8A48"), lin("#B4C870")
WOODS = (OAK, HONEY, PALE)


def spread(r, count, low, high, vary):
    k = [1 + r.uniform(-vary, vary) for _ in range(count)]
    out, at = [low], low
    for q in k:
        at += q / sum(k) * (high - low)
        out.append(at)
    out[-1] = high
    return out


def floor_wood():
    m, r = Mesh("floor_wood", 594), random.Random(2)
    rows = spread(r, 5, -1, 1, .22)
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        cut = (.18, -.32, .46, -.10, .28)[k]
        for q, (x, y) in enumerate(((-1, cut), (cut, 1)) if k != 3 else ((-1, 1),)):
            bar(m, (x + .003, (a + b) / 2, .100 + .003 * ((k + q) % 2)), (y - .003, (a + b) / 2, .100 + .003 * ((k + q) % 2)), b - a - .008, .194, WOODS[(k * 2 + q) % 3], cuts=2, seed=k * 3 + q, chamfer=.022)
    m.fit((2, 2, .2))
    m.save()


def wall_wood():
    m, r = Mesh("wall_wood", 594), random.Random(5)
    rows = spread(r, 5, 0, 2.2, .20)
    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        bar(m, (-1, 0, (a + b) / 2), (1, 0, (a + b) / 2), .215 + .02 * (k % 2), b - a - .004, WOODS[(k * 2 + 1) % 3], cuts=4, seed=k + 20, wobble=.004, chamfer=.034)
        for x in (-.88, .88):
            for y in (-1, 1):
                z = (a + b) / 2
                m.add([(x - .02, y * .116, z), (x, y * .116, z - .02), (x + .02, y * .116, z), (x, y * .116, z + .02), (x, y * .128, z)], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)] if y < 0 else [(1, 0, 4), (2, 1, 4), (3, 2, 4), (0, 3, 4)], None, tuple(DARK), None, "zone_wood")
    m.fit((2, .24, 2.2))
    m.save()


def blocks(m, r, rows, place, thick, lift):
    for j, (a, b, cuts) in enumerate(rows):
        for i, (x, y) in enumerate(zip(cuts, cuts[1:])):
            tint = (CREAM, SAND, WARM, SAND, CREAM, SLATE)[(j * 3 + i * 2) % 6]
            tint = mix(tint, SAND, .45)
            if (j * 5 + i) % 7 == 0:
                tint = mix(tint, MOSS, .16)
            place(x + .004, y - .004, a, b, tint, j * 7 + i)


def wall_stone():
    m, r = Mesh("wall_stone", 800), random.Random(3)
    levels = [0, .50, .92, 1.36, 1.74, 2.2]
    cuts = [[-1, -.34, .42, 1], [-1, .08, 1], [-1, -.46, .30, 1], [-1, -.06, 1], [-1, -.40, .36, 1]]

    def place(x, y, a, b, tint, k):
        bar(m, (x, 0, (a + b) / 2), (y, 0, (a + b) / 2), .205 + .03 * r.random(), b - a - .008, tint, "zone_stone", cuts=2, seed=k, wobble=0, chamfer=.052, soft=.16)

    blocks(m, r, [(a, b, c) for a, b, c in zip(levels, levels[1:], cuts)], place, 0, 0)
    m.fit((2, .24, 2.2))
    m.save()


def floor_stone():
    m, r = Mesh("floor_stone", 800), random.Random(8)
    levels = [-1, -.42, .30, 1]
    cuts = [[-1, -.30, .44, 1], [-1, -.52, .18, 1], [-1, .10, 1]]

    def place(x, y, a, b, tint, k):
        z = .098 + .004 * (k % 3)
        bar(m, (x, (a + b) / 2, z), (y, (a + b) / 2, z), b - a - .010, .190, tint, "zone_stone", cuts=2, seed=k + 40, chamfer=.040, soft=.18)

    blocks(m, r, [(a, b, c) for a, b, c in zip(levels, levels[1:], cuts)], place, 0, 0)
    m.fit((2, 2, .2))
    m.save()


def ring(m, at, r0, r1, deep, sides, color, start=0.0, sweep=TAU, squash=1.0, mat="zone_wood"):
    rows = [(r0, -deep * .7), (r0 + (r1 - r0) * .25, -deep), (r1 - (r1 - r0) * .2, -deep), (r1, -deep * .6), (r1, deep * .6), (r1 - (r1 - r0) * .2, deep), (r0 + (r1 - r0) * .25, deep), (r0, deep * .7)]
    v, f, c, uv = [], [], [], []
    for i in range(sides + 1):
        a = start + sweep * i / sides
        for j in range(9):
            q, y = rows[j % 8]
            v.append(Vector(at) + Vector((math.cos(a) * q, y, math.sin(a) * q * squash)))
            c.append(tuple(color * (1.04 if j in (1, 2, 5, 6) else .84)))
            uv.append((a * r0 * .6, j * .06))
    for i in range(sides):
        f += [(i * 9 + j, i * 9 + j + 1, i * 9 + j + 10, i * 9 + j + 9) for j in range(8)]
    n = smooth(v, f)
    for i in range(sides + 1):
        n[i * 9] = n[i * 9 + 8] = n[i * 9] + n[i * 9 + 8]
    if abs(sweep - TAU) < .01:
        for j in range(9):
            n[j] = n[sides * 9 + j] = n[j] + n[sides * 9 + j]
    m.add(v, f, n, c, uv, mat)


def wall_window():
    m, r = Mesh("wall_window", 800), random.Random(6)
    rows, zc, hole = [0, .42, .87, 1.33, 1.78, 2.2], 1.1, .545

    def cut(sign):
        def ends(p, first, tip):
            if first == (sign > 0):
                q = hole * hole - (p.z - zc) ** 2
                p = p.copy()
                p.x = sign * math.sqrt(max(0, q)) + (0 if tip else sign * .02)
            return p
        return ends

    for k, (a, b) in enumerate(zip(rows, rows[1:])):
        z, tint = (a + b) / 2, WOODS[(k * 2) % 3]
        if k in (0, 4):
            bar(m, (-1, 0, z), (1, 0, z), .22, b - a - .004, tint, cuts=2, seed=k + 60, chamfer=.034)
            continue
        bar(m, (-1, 0, z), (-.30, 0, z), .22, b - a - .004, tint, cuts=2, seed=k + 61, chamfer=.034, ends=cut(-1))
        bar(m, (.30, 0, z), (1, 0, z), .22, b - a - .004, tint, cuts=2, seed=k + 65, chamfer=.034, ends=cut(1))
    ring(m, (0, 0, zc), .485, .610, .12, 18, PALE)
    m.fit((2, .24, 2.2))
    m.save()


def wall_door():
    m, r = Mesh("wall_door", 598), random.Random(7)
    for s in (-1, 1):
        bar(m, (s * .905, 0, 0), (s * .905, 0, 2.2), .22, .188, OAK if s < 0 else HONEY, cuts=3, seed=70 + s, chamfer=.030)
        bar(m, (s * .735, 0, 0), (s * .735, 0, 2.2), .22, .145, PALE if s < 0 else OAK, cuts=3, seed=74 + s, chamfer=.028)
    n, top, base = 12, 2.196, 1.83
    pts = [(-.665, base), *[(-.665 * math.cos(math.pi * i / n), base + .235 * math.sin(math.pi * i / n)) for i in range(1, n)], (.665, base)]
    v, f, c, uv = [], [], [], []
    for y in (-.104, .104):
        for x, z in pts:
            v += [(x, y, z), (x, y, top)]
            c += [tuple(HONEY * .82), tuple(HONEY)]
            uv += [(x * .6, z * .6), (x * .6, top * .6)]
    k = 2 * (n + 1)
    for i in range(n):
        f += [(i * 2, i * 2 + 2, i * 2 + 3, i * 2 + 1), (k + i * 2 + 1, k + i * 2 + 3, k + i * 2 + 2, k + i * 2), (i * 2 + 1, i * 2 + 3, k + i * 2 + 3, k + i * 2 + 1), (k + i * 2, k + i * 2 + 2, i * 2 + 2, i * 2)]
    normal = [(0, -1 if i < k else 1, 0) for i in range(2 * k)]
    m.add(v, f, normal, c, uv, "zone_wood")
    ring(m, (0, 0, 1.80), .615, .725, .12, 12, PALE, 0, math.pi, .38)
    m.fit((2, .24, 2.2))
    m.save()


def pillar(stone):
    m = Mesh("pillar_stone" if stone else "pillar_wood", 682)
    if stone:
        r = random.Random(4)
        path, z = [], 0.0
        path += [((0, 0, 0), .146, WARM * .8), ((0, 0, .03), .161, SAND), ((0, 0, .15), .161, CREAM), ((0, 0, .175), .138, WARM * .8)]
        for k, top in enumerate((.62, 1.10, 1.56, 2.03)):
            low = path[-1][0][2]
            rad, tint = .132 + .005 * (k % 2), (SAND, CREAM, WARM, SAND)[k]
            path += [((0, 0, low + .025), rad, tint * .92), ((0, 0, top - .025), rad - .002, tint), ((0, 0, top), rad - .016, tint * .68)]
        path += [((0, 0, 2.055), .161, SAND), ((0, 0, 2.17), .161, CREAM), ((0, 0, 2.2), .146, CREAM)]
        tube(m, path, 14, SAND, "zone_stone", grain=.8, rough=.012)
    else:
        path = [((0, 0, 0), .140, DARK), ((0, 0, .03), .152, DARK * 1.1), ((.004, 0, .5), .136, OAK * .95), ((-.004, .003, 1.0), .130, HONEY), ((.003, -.003, 1.55), .133, HONEY), ((0, 0, 2.17), .142, PALE), ((0, 0, 2.2), .128, PALE)]
        tube(m, path, 12, OAK, "zone_wood", rough=.03, seed=2)
        for z in (.16, 2.0):
            for k in range(2):
                y = z + k * .048
                tube(m, [((0, 0, y - .022), .146, ROPE * .7), ((0, 0, y), .160, ROPE), ((0, 0, y + .022), .146, ROPE * .7)], 12, ROPE, "zone_thatch", grain=2.0, cap=False)
    m.fit((None, None, 2.2))
    m.save()


def roof_thatch():
    m, r = Mesh("roof_thatch", 778), random.Random(11)
    sides = 24
    tiers = [(3.0, 0.0, 1.72, .78), (2.12, .56, .92, 1.22), (1.26, 1.05, .10, 1.72)]
    for t, (wide, z0, inner, z1) in enumerate(tiers):
        rows = [(wide - .34, z0 + .06, BURNT * .7, 0), (wide - .05, z0 + .02, BURNT, .9), (wide, z0 + .12, mix(STRAW, BURNT, .3), 1), (mix(wide, inner, .30), mix(z0 + .12, z1, .36), STRAW, .3), (mix(wide, inner, .68), mix(z0 + .12, z1, .74), mix(STRAW, GOLD, .7), 0), (inner, z1, GOLD, 0)]
        v, f, c, uv = [], [], [], []
        far = 0
        for j, (rad, z, tint, rag) in enumerate(rows):
            far += math.hypot(rad - rows[j - 1][0], z - rows[j - 1][1]) if j else 0
            for i in range(sides + 1):
                a = TAU * i / sides
                k = i % sides
                lump = math.sin(k * 2.4 + t * 2) * .5 + math.sin(k * 4.1 + t) * .5
                q = rad * (1 + .012 * lump * rag)
                v.append((math.cos(a) * q, math.sin(a) * q, max(0, z + .035 * lump * rag)))
                c.append(tuple(tint * (1 + .07 * lump)))
                uv.append((i / sides * (6 - t), far * .45))
        w = sides + 1
        for j in range(len(rows) - 1):
            f += [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for i in range(sides)]
        n = smooth(v, f)
        for j in range(len(rows)):
            n[j * w] = n[j * w + sides] = n[j * w] + n[j * w + sides]
        m.add(v, f, n, c, uv, "zone_thatch")
    tube(m, [((0, 0, 1.66), .16, BURNT), ((0, 0, 1.72), .19, ROPE), ((0, 0, 1.80), .05, ROPE)], 8, ROPE, "zone_thatch", grain=1.5)
    m.fit((6, 6, 1.8))
    m.save()


def roof_dome():
    m, r = Mesh("roof_dome", 800), random.Random(13)
    sides, courses = 18, 5
    edge = lambda t: (2.9 * math.cos(t * math.pi / 2 * .93), .16 + 1.40 * math.sin(t * math.pi / 2 * .93))
    v, f, c, uv, n = [], [], [], [], []

    def quad(p, tints, flat):
        b = len(v)
        v.extend(p)
        c.extend(tuple(q) for q in tints)
        for q in p:
            q = Vector(q)
            n.append(Vector((q.x / 2.9 ** 2, q.y / 2.9 ** 2, q.z / 1.56 ** 2 + .02 if q.z > .1 else -.16)).normalized())
            uv.append((math.atan2(q.y, q.x) * 1.6, q.z * .7))
        if flat:
            uv[b + 1] = (uv[b][0] + 1.6 * TAU / sides, uv[b + 1][1])
            uv[b + 2] = (uv[b + 3][0] + 1.6 * TAU / sides, uv[b + 2][1])
        f.append((b, b + 1, b + 2, b + 3))

    at = lambda rad, z, a: (math.cos(a) * rad, math.sin(a) * rad, z)
    for j in range(courses):
        (r0, z0), (r1, z1) = edge(j / courses), edge((j + 1) / courses)
        shift = .5 * (j % 2)
        for i in range(sides // 2):
            tint = mix((CREAM, SAND, WARM, SAND, CREAM)[(i * 2 + j * 3) % 5], SAND, .62)
            if (i * 3 + j) % 8 == 0:
                tint = mix(tint, MOSS, .15)
            for h in range(2):
                a, b = TAU * (i * 2 + h + shift) / sides, TAU * (i * 2 + h + 1 + shift) / sides
                left, right = (.90, 1.0) if h == 0 else (1.0, .90)
                lift = 1.012
                quad([at(r0 * lift, z0 - .02, a), at(r0 * lift, z0 - .02, b), at(r1 * lift + .02, z1 + .01, b), at(r1 * lift + .02, z1 + .01, a)], [tint * left * .82, tint * right * .86, tint * right, tint * left], True)
                quad([at(r1 * lift + .02, z1 + .01, a), at(r1 * lift + .02, z1 + .01, b), at(r1 * .96, z1 + .015, b), at(r1 * .96, z1 + .015, a)], [tint * .6] * 4, True)
    for i in range(sides):
        a, b = TAU * i / sides, TAU * (i + 1) / sides
        quad([at(2.5, 0, a), at(2.5, 0, b), at(2.9, .05, b), at(2.9, .05, a)], [WARM * .6, WARM * .6, SAND * .9, SAND * .9], True)
        quad([at(2.9, .05, a), at(2.9, .05, b), at(2.9 * 1.012, .14, b), at(2.9 * 1.012, .14, a)], [SAND * .9, SAND * .9, CREAM, CREAM], True)
    m.add(v, f, n, c, uv, "zone_stone")
    top = edge(1)
    tube(m, [((0, 0, top[1] - .04), top[0] + .16, SAND * .8), ((0, 0, top[1] + .04), top[0] + .14, CREAM), ((0, 0, top[1] + .075), top[0] * .6, CREAM), ((0, 0, top[1] + .09), .05, CREAM)], 12, CREAM, "zone_stone", grain=.7)
    m.fit((5.8, 5.8, 1.6))
    m.save()


def roof_slats():
    m, r = Mesh("roof_slats", 717), random.Random(14)
    for x in (-1.62, 1.62):
        bar(m, (x, -2.2, .07), (x, 2.2, .07), .22, .14, DARK * 1.25, lite=True, seed=int(x * 9), chamfer=.03)
    for i in range(7):
        y = (i - 3) * .67
        bar(m, (-2.2 + r.uniform(0, .05), y, .185), (2.2 - r.uniform(0, .05), y + r.uniform(-.03, .03), .185), .21 + r.uniform(-.03, .03), .10, WOODS[(i * 2) % 3], cuts=2, seed=i + 90, wobble=.006, chamfer=.024)
    for x, y, turn in ((1.75, 1.66, 2.6), (-1.7, -1.66, -.6), (1.2, 1.9, 2.0), (-1.95, -1.1, -.2)):
        for k in range(4):
            a = turn + (k - 1.5) * .75
            leaf(m, (x, y, .245), (math.cos(a), math.sin(a), .12), (-math.sin(a), math.cos(a), 0), .30 - .03 * (k % 2), .075, LEAF_LOW, LEAF_HIGH, .25, .0)
    m.fit((4.4, 4.4, .3))
    m.save()


def fence():
    m = Mesh("fence", 792)
    for k, x in enumerate((-.9, 0, .9)):
        tall = (.80, .775, .79)[k]
        tube(m, [((x, 0, 0), .092, DARK), ((x + .004, 0, .05), .100, DARK * 1.2), ((x - .004, .003, .40), .090, OAK), ((x, 0, tall - .05), .094, HONEY), ((x, 0, tall - .012), .078, PALE), ((x, 0, tall), .045, PALE)], 9, OAK, rough=.05, seed=k)
        for z in (.21, .52):
            tube(m, [((x, 0, z - .032), .098, ROPE * .7), ((x, 0, z), .108, ROPE), ((x, 0, z + .032), .098, ROPE * .7)], 9, ROPE, "zone_thatch", grain=2.0, cap=False)
    for k, z in enumerate((.21, .52)):
        bar(m, (-1, .012, z + .012 * (k * 2 - 1)), (1, -.012, z), .070, .125, (HONEY, PALE)[k], cuts=5, seed=k + 100, wobble=.007, chamfer=.028)
    m.fit((2, .2, .8))
    m.save()


def lantern_post():
    m = Mesh("lantern_post", 783)
    tube(m, [((0, 0, 0), .205, DARK), ((0, 0, .035), .215, OAK * .85), ((0, 0, .085), .170, OAK), ((0, 0, .10), .10, DARK)], 10, DARK, "zone_wood", rough=.03)
    arc = [((.22 - .22 * math.cos(math.pi * j / 6), 0, 1.28 + .26 * math.sin(math.pi * j / 6)), .046 - .0025 * j, mix(OAK, HONEY, j / 6)) for j in range(7)]
    tube(m, [((0, 0, .07), .075, DARK), ((.012, 0, .30), .058, OAK), ((-.010, .004, .70), .050, OAK), ((.006, 0, 1.08), .052, HONEY), *arc[:-1], ((.44, 0, 1.30), .030, HONEY)], 8, OAK, rough=.05, seed=5)
    for k in range(2):
        tube(m, [((.0, 0, 1.12 + k * .045), .052, ROPE * .7), ((0, 0, 1.142 + k * .045), .066, ROPE), ((0, 0, 1.164 + k * .045), .052, ROPE * .7)], 8, ROPE, "zone_thatch", grain=2.0, cap=False)
    x = .44
    tube(m, [((x, 0, .865), .085, DARK), ((x, 0, .885), .135, OAK), ((x, 0, .925), .135, OAK), ((x, 0, .94), .10, DARK)], 10, OAK)
    tube(m, [((x, 0, 1.165), .10, DARK), ((x, 0, 1.175), .185, OAK * .8), ((x, 0, 1.20), .182, HONEY), ((x, 0, 1.262), .085, PALE), ((x, 0, 1.31), .022, OAK)], 10, OAK)
    for k in range(4):
        a = TAU * (k + .5) / 4
        p = Vector((x + math.cos(a) * .118, math.sin(a) * .118, 0))
        tube(m, [(p + UP * .925, .012), (p + UP * 1.175, .012)], 4, DARK, cap=False)
    rows = [(.02, .945), (.075, .96), (.098, 1.01), (.098, 1.09), (.070, 1.145), (.02, 1.16)]
    v = [(x + math.cos(TAU * i / 10) * q, math.sin(TAU * i / 10) * q, z) for q, z in rows for i in range(10)]
    f = [(j * 10 + i, j * 10 + (i + 1) % 10, j * 10 + 10 + (i + 1) % 10, j * 10 + 10 + i) for j in range(5) for i in range(10)]
    m.add(v, f, None, [tuple(mix(lin("#FFB852"), lin("#FFF3BD"), .5 + .5 * math.cos((z - 1.05) * 14))) for q, z in rows for i in range(10)], None, "zone_glow")
    m.fit((None, None, 1.6))
    m.save()


def bench():
    m = Mesh("bench", 668)
    for x in (-.61, .61):
        bar(m, (x, .185, 0), (x * .985, .165, .56), .062, .066, OAK, lite=True, seed=int(x * 50) + 110)
        bar(m, (x, -.235, 0), (x * .99, -.205, .775), .064, .068, OAK, lite=True, seed=int(x * 50) + 112)
        bar(m, (x * 1.01, -.215, .570), (x * 1.01, .238, .575), .074, .048, PALE, cuts=2, seed=int(x * 50) + 114)
    for k, y in enumerate((-.115, .018, .150)):
        bar(m, (-.665, y, .405 + .004 * (k % 2)), (.665, y, .405 + .004 * (k % 2)), .125, .042, (HONEY, PALE, OAK)[k], cuts=2, seed=k + 120)
    bar(m, (-.63, .150, .352), (.63, .150, .352), .036, .066, OAK * .9, lite=True, seed=130)
    bar(m, (-.60, -.208, .705), (.60, -.208, .705), .044, .100, HONEY, cuts=5, seed=131, bow=lambda t: .040 * math.sin(math.pi * t))
    bar(m, (-.60, -.206, .500), (.60, -.206, .500), .038, .052, OAK, lite=True, seed=132)
    for k in range(5):
        x = (k - 2) * .215
        v = [(x + i * .040, -.208 + j * .013, z) for z in (.515, .70) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        f = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
        m.add(v, f, None, [tuple(PALE * .8)] * 4 + [tuple(PALE)] * 4, [((p[2]) * .6, p[0] * .6 + k * .3) for p in v], "zone_wood")
    m.fit((1.4, .5, .8))
    m.save()


def table():
    m, r = Mesh("table", 690), random.Random(4)
    cuts = [-.50, -.27, -.02, .25, .50]
    side = lambda y: math.sqrt(max(.0009, .25 - y * y))
    for k, (y0, y1) in enumerate(zip(cuts, cuts[1:])):
        a, b = y0 + .004, y1 - .004
        steps = [a + (b - a) * i / 3 for i in range(4)]
        ring_pts = [(side(y), y) for y in steps] + [(-side(y), y) for y in reversed(steps)]
        tint, z0, z1 = (HONEY, PALE, OAK, HONEY)[k], .640, .700 - .003 * (k % 2)
        v, c, uv, f = [], [], [], []
        mid = Vector((0, (a + b) / 2, 0))
        for z, inset in ((z0, .02), (z0 + .018, 0), (z1 - .014, 0), (z1, .016)):
            for x, y in ring_pts:
                p = Vector((x, y, 0))
                p += (mid - p).normalized() * inset
                v.append((p.x, p.y, z))
                uv.append((p.x * .6 + k * .37, p.y * .6 + z * .6 + k * .6))
                c.append(tuple(tint * (.72 if z < z1 - .02 else 1.0 if inset else .92)))
        q = len(ring_pts)
        for j in range(3):
            f += [(j * q + i, j * q + (i + 1) % q, j * q + q + (i + 1) % q, j * q + q + i) for i in range(q)]
        f += [tuple(reversed(range(q))), tuple(range(3 * q, 4 * q))]
        m.add(v, f, None, c, uv, "zone_wood")
    for k, (x, y) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        bar(m, (x * .345, y * .285, 0), (x * .245, y * .195, .645), .066, .066, OAK, cuts=2, seed=k + 140)
    for y in (-.14, .14):
        bar(m, (-.38, y, .618), (.38, y, .618), .05, .05, DARK * 1.2, lite=True, seed=int(y * 100) + 150)
    bar(m, (.315, .258, .20), (-.315, -.258, .20), .040, .040, OAK * .9, cuts=2, seed=160)
    bar(m, (-.315, .258, .212), (.315, -.258, .212), .040, .040, OAK * .9, cuts=2, seed=161)
    m.fit((1, 1, .7))
    m.save()


def planter():
    m, r = Mesh("planter", 800), random.Random(17)
    rows = [(.108, 0, CLAY_DARK), (.128, .015, CLAY_DARK), (.146, .10, CLAY), (.160, .19, CLAY), (.166, .205, CLAY_DARK), (.184, .215, CLAY_LIGHT), (.188, .262, CLAY_LIGHT), (.172, .276, CLAY_LIGHT), (.152, .268, CLAY), (.146, .235, CLAY_DARK * .8), (.02, .240, SOIL)]
    tube(m, [((0, 0, z), q, SOIL if q < .03 or k == 9 else t) for k, (q, z, t) in enumerate(rows)], 14, CLAY, "zone_stone", grain=1.6, rough=.012, axis=(0, 0, 1))
    for k in range(11):
        a = k * 2.399 + .4
        out = (.05, .10, .16)[k % 3]
        tall = (.21, .15, .08)[k % 3] + r.uniform(-.02, .02)
        root = Vector((math.cos(a) * .035, math.sin(a) * .035, .235))
        top = Vector((math.cos(a) * out, math.sin(a) * out, .245 + tall * .62))
        d, s = (top - root).normalized(), Vector((-math.sin(a), math.cos(a), 0))
        m.add([root - s * .007, root + s * .007, top + s * .005, top - s * .005], [(0, 1, 2, 3)], [d.cross(s)] * 4, tuple(LEAF_LOW * 1.2), None, "zone_herb")
        way = (d + Vector((math.cos(a), math.sin(a), 0)) * .55).normalized()
        leaf(m, top - way * .02, way, s, .235 + r.uniform(-.02, .02), .072, LEAF_LOW * 1.15, LEAF_HIGH, .55, fold=.35)
    m.fit((None, None, .6))
    m.save()


BUILD = [floor_wood, floor_stone, wall_wood, wall_stone, wall_window, wall_door, lambda: pillar(False), lambda: pillar(True), roof_thatch, roof_dome, roof_slats, fence, lantern_post, bench, table, planter]
reset()
for make in BUILD:
    make()
