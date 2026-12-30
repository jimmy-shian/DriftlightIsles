import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "objects"))
from paintkit import *

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "game", "assets", "models", "ruins"))
STONE, STONE_PALE, STONE_WARM, STONE_GREY, STONE_DEEP = (lin(h) for h in ("#D6C19A", "#E7D6B4", "#C2A67C", "#BFB3A3", "#A08B6C"))
ROCK, ROCK_COLD, SNOW, SNOW_SHADE = (lin(h) for h in ("#C9AE88", "#B5AFA8", "#F3F5F3", "#D8E2E8"))
MOSS, MOSS_PALE, GRASS_LOW, GRASS_HIGH = (lin(h) for h in ("#93A557", "#AEBB6C", "#6F9450", "#B9CB74"))
WOOD, WOOD_PALE, ROPE, STRAW = (lin(h) for h in ("#A87C58", "#C9A67C", "#DCC296", "#DDBF7C"))
CLAY, CLAY_PALE, CLAY_DARK, CREAM_POT = (lin(h) for h in ("#BE7D5C", "#D79C76", "#8E523C", "#DCC8A2"))
INK, PETAL, GOLD, PAPER = (lin(h) for h in ("#6B5745", "#F4EFE2", "#F0CB74", "#F6EEDC"))
STONES = (STONE, STONE_PALE, STONE_WARM, STONE_GREY)


def skin(p, k=.6):
    return ((p[0] * .59 + p[2] * .41) * k * 1.5, (p[1] * .78 - p[2] * .62) * k * 1.5)


def moss_at(p, amount, seed=0):
    return step(.62 - amount, .92 - amount, noise.noise(Vector((p[0] * .9 + seed, p[1] * .9, p[2] * .9 + 3))) * .5 + .5)


def slab(m, at, rx, ry, z0, z1, tint, sides=18, seed=0, rough=.06, moss=.0, turn=0.0, edge=.07, tilt=(0, 0), top=None):
    at = Vector(at)
    v, c, uv, f = [], [], [], []
    e = min(edge, (z1 - z0) * .45)
    rows = [(.965, z0), (1.0, z0 + e), (1.0, z1 - e), (.985, z1 - e * .35), (1 - e * 1.1 / max(rx, ry), z1), (.62, z1), (.28, z1)]
    for k, z in rows:
        for i in range(sides):
            a = TAU * i / sides
            d = Vector((math.cos(a), math.sin(a), 0))
            bump = 1 + rough * noise.noise(d * 1.7 + Vector((seed * 3.1, 1, 0))) * 1.6 + rough * .5 * noise.noise(d * 4.3 + Vector((seed, 7, z)))
            x, y = d.x * rx * k * bump, d.y * ry * k * bump
            p = Vector((x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn), z)) + at
            p.z += x * tilt[0] + y * tilt[1]
            v.append(p)
            c.append(paint(p, tint, moss, seed, z >= z1 - e * .5, z <= z0 + e, top))
            uv.append(skin(p))
    n = sides
    for j in range(len(rows) - 1):
        f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
    hub = len(v)
    p = at + Vector((0, 0, z1))
    v.append(p)
    c.append(paint(p, tint, moss, seed, True, False, top))
    uv.append(skin(p))
    f += [((len(rows) - 1) * n + i, (len(rows) - 1) * n + (i + 1) % n, hub) for i in range(n)]
    f.append(tuple(reversed(range(n))))
    m.add(v, f, None, c, uv, "zone_stone")


def paint(p, tint, moss, seed, up, low, top=None):
    base = tint * (1 + .10 * noise.noise(Vector(p) * .7 + Vector((seed, 0, 0))))
    if up:
        base = mix(base, STONE_PALE if top is None else top, .30 if top is None else .92)
    if low:
        base = base * .82
    if moss:
        base = mix(base, mix(MOSS, MOSS_PALE, noise.noise(Vector(p) * 2.3) * .5 + .5), moss_at(p, moss, seed) * (.85 if up else .55))
    return tuple(base)


def rock(m, at, size, seed=0, tint=ROCK, moss=.0, top=None, rows=8, sides=14, turn=0.0, rough=.16, foot=-.45):
    at, v, c, uv, f = Vector(at), [], [], [], []
    for j in range(rows + 1):
        b = math.pi * j / rows
        for i in range(sides):
            a = TAU * i / sides
            d = Vector((math.sin(b) * math.cos(a), math.sin(b) * math.sin(a), -math.cos(b)))
            k = 1 + rough * 1.7 * noise.noise(d * 1.3 + Vector((seed * 2.7, 0, 4))) + rough * .6 * noise.noise(d * 3.1 + Vector((0, seed, 1)))
            q = Vector((d.x * size[0], d.y * size[1], max(foot, d.z) * size[2])) * k
            p = Vector((q.x * math.cos(turn) - q.y * math.sin(turn), q.x * math.sin(turn) + q.y * math.cos(turn), q.z)) + at
            v.append(p)
            tone = tint * (.84 + .22 * (d.z * .5 + .5) + .10 * noise.noise(d * 2 + Vector((seed, 0, 0))))
            if top is not None:
                tone = mix(tone, top, step(.35, .72, d.z + .25 * noise.noise(d * 2.7 + Vector((seed, 2, 0)))))
            if moss:
                tone = mix(tone, mix(MOSS, MOSS_PALE, d.z), moss_at(p, moss, seed) * step(-.1, .6, d.z) * .9)
            c.append(tuple(tone))
            uv.append(skin(p))
    f = [(j * sides + i, j * sides + (i + 1) % sides, (j + 1) * sides + (i + 1) % sides, (j + 1) * sides + i) for j in range(rows) for i in range(sides)]
    f = [tuple(dict.fromkeys(rim(i, sides, rows) for i in q)) for q in f]
    m.add(v, [q for q in f if len(q) > 2], None, c, uv, "zone_stone")


def rim(i, sides, rows):
    return 0 if i < sides else rows * sides if i >= rows * sides else i


def block(m, at, size, yaw=0.0, tint=STONE, seed=0, moss=.0, cuts=2, chamfer=.07, soft=.18, slope=0.0):
    d = Vector((math.cos(yaw), math.sin(yaw), slope))
    at = Vector(at)
    start = len(m.v)
    bar(m, at - d * size[0] / 2, at + d * size[0] / 2, size[1], size[2], tint * (1 + .08 * math.sin(seed * 2.3)), "zone_stone", cuts=cuts, seed=seed, chamfer=min(chamfer, min(size[1], size[2]) * .3), soft=soft)
    if moss:
        for i in range(start, len(m.v)):
            p = m.v[i]
            up = p[2] > at.z + size[2] * .15
            c = Vector(m.c[i][:3])
            m.c[i] = (*mix(c, mix(MOSS, MOSS_PALE, noise.noise(Vector(p) * 2.3) * .5 + .5), moss_at(p, moss, seed) * (.85 if up else .4)), 1.0)


def line(m, pts, width, color=INK, normal=(0, 0, 1), lift=.006, mat="zone_solid"):
    pts = [Vector(p) for p in pts]
    v, c, f = [], [], []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        n = Vector(normal(p) if callable(normal) else normal).normalized()
        s = d.cross(n).normalized() * width * (.5 if 0 < i < len(pts) - 1 else .18)
        v += [p + s + n * lift, p - s + n * lift]
        c += [tuple(color), tuple(color)]
    f = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(len(pts) - 1)]
    m.add(v, f, [Vector(normal(p) if callable(normal) else normal) for p in pts for _ in (0, 1)], c, None, mat)


def grass(m, at, count, seed, tall=.42, low=GRASS_LOW, high=GRASS_HIGH, spread=.3):
    r = random.Random(seed)
    for _ in range(count):
        a, d = r.random() * TAU, r.random() * spread
        way = Vector((math.cos(a) * .5, math.sin(a) * .5, 1))
        leaf(m, Vector(at) + Vector((math.cos(a) * d, math.sin(a) * d, -.03)), way, (-math.sin(a), math.cos(a), 0), tall * r.uniform(.7, 1.25), .035, low, mix(low, high, r.random()), .28, .8)


def flower(m, at, seed, tall=.36):
    r = random.Random(seed)
    at = Vector(at)
    top = at + Vector((r.uniform(-.06, .06), r.uniform(-.06, .06), tall))
    leaf(m, at, top - at, (1, 0, 0), tall, .012, GRASS_LOW, GRASS_HIGH, 0, .5)
    for i in range(5):
        a = TAU * i / 5 + r.random()
        leaf(m, top, (math.cos(a), math.sin(a), .35), (-math.sin(a), math.cos(a), 0), .085, .032, PETAL, PETAL, .1, .5)


def vine(m, pts, seed, size=.17, every=.17, low=GRASS_LOW, high=GRASS_HIGH, out=None):
    r = random.Random(seed)
    pts = [Vector(p) for p in pts]
    for a, b in zip(pts, pts[1:]):
        k = max(1, int((b - a).length / every))
        for i in range(k):
            p = a.lerp(b, (i + r.random() * .6) / k)
            side = Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-.7, .3))) + (Vector(out) * 1.3 if out else Vector())
            side.normalize()
            across = side.cross(Vector((r.uniform(-.4, .4), .2, 1))).normalized()
            leaf(m, p, side, across, size * r.uniform(.7, 1.25), size * .36, mix(low, high, r.random() * .5), mix(low, high, .4 + r.random() * .6), .45, .35)


def fallen(m, at, seed, color=None):
    r = random.Random(seed)
    a = r.random() * TAU
    tone = color or (lin("#C48A55"), lin("#D9A860"), lin("#B87650"))[seed % 3]
    leaf(m, Vector(at) + Vector((0, 0, .03)), (math.cos(a), math.sin(a), .12), (-math.sin(a), math.cos(a), 0), .2, .062, tone * .9, tone * 1.05, .1)


def pot(m, at, rows, color, seed=0, sides=14, wave=.0, inner=None):
    at = Vector(at)
    path = [(r, z) for r, z in rows]
    wall = path[-1][0] * .84
    path += [(path[-1][0] * .94, path[-1][1] + .012), (wall, path[-1][1] - .015), (wall * .92, path[0][1] + (path[-1][1] - path[0][1]) * .45), (0.001, path[0][1] + (path[-1][1] - path[0][1]) * .4)]
    v, c, uv = [], [], []
    top = rows[-1][1]
    for j, (r, z) in enumerate(path):
        for i in range(sides):
            a = TAU * i / sides
            k = 1 + wave * noise.noise(Vector((math.cos(a) * 1.4, math.sin(a) * 1.4, seed + z * 2)))
            p = at + Vector((math.cos(a) * r * k, math.sin(a) * r * k, z + (wave * .5 * math.sin(a * 3 + seed) * top * .16 if z > top * .8 else 0)))
            v.append(p)
            shade = .80 + .24 * z / top if j < len(rows) else .60
            c.append(tuple(color * shade))
            uv.append(skin(p, 1.0))
    f = [(j * sides + i, j * sides + (i + 1) % sides, (j + 1) * sides + (i + 1) % sides, (j + 1) * sides + i) for j in range(len(path) - 1) for i in range(sides)]
    f.append(tuple(reversed(range(sides))))
    m.add(v, f, None, c, uv, "zone_stone")
