import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "objects"))
from paintkit import *
import plants
from plants import BUSH, GREEN, RIME, ROSE, SNOWY, SPRUCE, WILLOW, blade, conifer, crown, flower, limb, shrub, tone

DEEP = (lin("#3F7440"), lin("#6FA04A"), lin("#C2D572"))
LINDEN = (lin("#4C7F3A"), lin("#8DB24A"), lin("#DDE07A"))
MARSH = (lin("#4F8558"), lin("#8DB86A"), lin("#D6E293"))
PINE = (lin("#4A7747"), lin("#7DA356"), lin("#CBD583"))
GOLDEN = (lin("#8C9A3E"), lin("#CDC052"), lin("#F5E393"))
CAVE = (lin("#3F7A63"), lin("#73AC7C"), lin("#C5DDA0"))
SNOW = (lin("#8FB0B4"), lin("#D3E1DE"), lin("#FBFAF2"))
MOSS, MOSS_HIGH = lin("#6C9A45"), lin("#A9C763")


def bark(m, tint, gain=1.0):
    low = lin("#6A482C")
    for q, k in zip(m.f, m.m):
        if m.mats[k] == "zone_bark":
            for i in q:
                if m.c[i][3] <= 1.0 and i not in m.__dict__.setdefault("done", set()):
                    m.done.add(i)
                    c = Vector(m.c[i][:3])
                    v = (c.x / max(low.x, 1e-6)) ** .5
                    m.c[i] = (*[min(1.0, tint[j] * (.55 + .28 * v) * gain) for j in range(3)], m.c[i][3])
    return m


def mossy(m, top=2.2, amount=.8):
    for q, k in zip(m.f, m.m):
        if m.mats[k] == "zone_bark":
            for i in q:
                p, n = m.v[i], m.n[i]
                if i in m.__dict__.setdefault("wet", set()):
                    continue
                m.wet.add(i)
                w = max(0, 1 - p[2] / top) * max(0, min(1, .35 + n[2] * .9 + .5 * noise.noise(Vector(p) * 1.7)))
                m.c[i] = (*mix(Vector(m.c[i][:3]), MOSS, w * amount), m.c[i][3])
    return m


def clustered_crown(mesh, lobes, seed, leaves, shades, mat, sway=.45, flat=.66, leaf_size=1.0):
    clusters = []
    for k, (p, size, rows, cols) in enumerate(lobes):
        clusters.append((p, size, rows, cols))
        if k % 2 == 0:
            a = seed + k * 2.4
            offset = (.76 * math.cos(a), .76 * math.sin(a), .28 if k % 4 else -.23)
            center = tuple(p[j] + size * offset[j] for j in range(3))
            clusters.append((center, size * .56, 4, 7))
    crown(mesh, clusters, seed, leaves, shades, mat, sway, flat, leaf_size)


def ancient(shades=DEEP, seed=61, leaves=110):
    m = Mesh("ancient", 3200)
    limb(m, [((0, 0, -.6), 2.10), ((.02, 0, .12), 1.45), ((.25, .02, 1.1), 1.02), ((.12, .05, 2.3), .88), ((-.22, 0, 3.5), .80), ((-.10, 0, 4.7), .58), ((.10, 0, 6.2), .34)], 13, 6)
    limb(m, [((-.25, 0, 2.9), .52), ((-1.5, .2, 3.9), .40), ((-3.0, .3, 4.7), .26), ((-4.3, .4, 5.7), .12)], 7, 0, .12)
    limb(m, [((0, 0, 2.7), .50), ((1.6, -.4, 3.5), .37), ((3.1, -.7, 4.1), .24), ((4.4, -.8, 5.2), .11)], 7, 0, .12)
    limb(m, [((0, .1, 3.3), .36), ((.4, 1.7, 4.4), .25), ((.3, 3.0, 5.6), .12)], 6, 0, .16)
    limb(m, [((0, -.1, 3.5), .34), ((-.5, -1.6, 4.6), .23), ((-.6, -2.9, 5.6), .12)], 6, 0, .16)
    clustered_crown(m, [((.1, .1, 8.7), 2.75, 8, 14), ((-2.6, .5, 7.7), 2.15, 7, 12), ((2.7, -.3, 7.6), 2.10, 7, 12), ((-4.7, .4, 6.2), 1.70, 6, 10), ((4.8, -.9, 5.7), 1.60, 6, 10), ((.4, 3.1, 6.7), 1.90, 6, 11), ((-.7, -3.1, 6.6), 1.85, 6, 11),
              ((-3.1, -2.2, 5.8), 1.35, 6, 9), ((3.0, 2.2, 6.0), 1.45, 6, 9)], seed, leaves, shades, "zone_leaf", flat=.60)
    return mossy(m, 3.0)


def elder(leaves=90):
    m = Mesh("elder", 3000)
    limb(m, [((0, 0, -.6), 1.9), ((0, 0, .1), 1.30), ((-.45, .1, 1.2), .95), ((-.5, .1, 2.4), .80), ((.2, 0, 3.8), .66), ((.9, 0, 5.4), .48), ((1.0, 0, 7.0), .28)], 12, 6)
    limb(m, [((-.45, .1, 2.2), .48), ((-1.9, .5, 3.0), .36), ((-3.5, .7, 3.5), .22), ((-4.6, .7, 4.4), .1)], 7, 0, .12)
    limb(m, [((.5, 0, 4.4), .38), ((2.0, -.6, 5.1), .27), ((3.5, -.9, 6.1), .12)], 6, 0, .14)
    limb(m, [((0, 0, 3.4), .34), ((-.4, -1.5, 4.5), .22), ((-.5, -2.6, 5.7), .1)], 6, 0, .16)
    clustered_crown(m, [((1.0, 0, 9.4), 2.45, 8, 13), ((-.9, .8, 8.1), 1.95, 7, 11), ((2.7, -.8, 7.7), 1.90, 7, 11), ((3.9, -1.0, 6.3), 1.45, 6, 9), ((-.6, -2.5, 6.6), 1.75, 6, 10), ((1.0, 2.4, 7.2), 1.75, 6, 10),
              ((-4.7, .7, 5.0), 1.75, 6, 10), ((-3.5, -.4, 4.5), 1.15, 6, 8)], 44, leaves, DEEP, "zone_leaf", flat=.56)
    return mossy(m, 4.0, .95)


def leaning(shades=LINDEN, seed=17, leaves=46, name="leaning"):
    m = Mesh(name, 1500)
    limb(m, [((0, 0, -.4), .78), ((-.05, 0, .12), .55), ((-.18, 0, .9), .40), ((.05, 0, 1.9), .34), ((.75, 0, 2.9), .28), ((1.55, .05, 3.9), .20), ((2.0, .05, 4.9), .11)], 9, 5)
    limb(m, [((-.02, 0, 1.6), .20), ((.9, -.3, 2.1), .15), ((2.0, -.5, 2.3), .10), ((2.9, -.6, 2.7), .05)], 5, 0, .12)
    limb(m, [((.35, 0, 2.4), .17), ((-.4, .3, 3.1), .11), ((-1.0, .4, 3.8), .05)], 5, 0, .12)
    clustered_crown(m, [((2.2, 0, 5.9), 1.75, 7, 12), ((.85, .4, 5.4), 1.25, 6, 10), ((3.6, -.2, 5.2), 1.20, 6, 9), ((2.2, -1.3, 5.2), 1.05, 6, 8), ((-1.3, .4, 4.3), .95, 6, 9), ((3.0, -.6, 3.05), 1.0, 6, 9), ((2.2, -.7, 3.2), .72, 5, 7)], seed, leaves, shades, "zone_leaf", flat=.5)
    return mossy(m, 1.2)


def poplar(shades=GREEN, seed=23, leaves=40, name="poplar", trunk="#CDBFA6"):
    m = Mesh(name, 1200)
    limb(m, [((0, 0, -.3), .44), ((0, 0, .12), .30), ((.06, 0, 1.4), .22), ((-.05, 0, 3.0), .18), ((.03, 0, 5.0), .11)], 8, 4)
    limb(m, [((.02, 0, 2.2), .10), ((.5, .2, 3.0), .06), ((.7, .3, 3.7), .03)], 4, 0, .1)
    n = len(m.v)
    clustered_crown(m, [((0, 0, 2.55), 1.12, 7, 11), ((.10, .06, 3.20), 1.00, 6, 10), ((-.12, .05, 3.80), .80, 6, 9), ((.02, 0, 4.35), .56, 5, 8), ((-.62, .28, 2.35), .62, 5, 8), ((.62, -.34, 2.75), .60, 5, 8), ((.15, .62, 2.15), .55, 5, 7)], seed, leaves, shades, "zone_leaf", flat=.72, leaf_size=.8)
    m.v[n:] = [(x, y, 1.45 + (z - 1.45) * 1.95) for x, y, z in m.v[n:]]
    return bark(m, lin(trunk))


def sapling(shades=LINDEN, seed=9, leaves=22, name="sapling"):
    m = Mesh(name, 700)
    limb(m, [((0, 0, -.2), .22), ((0, 0, .1), .13), ((.10, 0, .9), .09), ((.02, 0, 1.8), .06)], 6, 3)
    limb(m, [((.07, 0, .9), .055), ((-.35, .1, 1.35), .03)], 4, 0, .1)
    clustered_crown(m, [((.05, 0, 2.35), .82, 6, 10), ((-.52, .15, 1.85), .52, 5, 8), ((.55, -.2, 1.95), .50, 5, 8)], seed, leaves, shades, "zone_leaf", flat=.65)
    return m


def cherry(leaves=60):
    m = Mesh("cherry", 1400)
    limb(m, [((0, 0, -.3), .60), ((0, 0, .12), .42), ((.22, 0, .9), .31), ((-.05, 0, 1.8), .26), ((-.5, 0, 2.8), .19), ((-.55, 0, 3.9), .10)], 9, 5)
    limb(m, [((0, 0, 1.6), .19), ((.9, .2, 2.4), .13), ((1.7, .3, 3.2), .06)], 5, 0, .1)
    clustered_crown(m, [((-.55, 0, 4.9), 1.35, 7, 11), ((.55, .35, 4.35), 1.05, 6, 10), ((1.75, .3, 3.75), .95, 6, 9), ((-1.6, .2, 4.15), .95, 6, 9), ((-.4, -1.15, 4.1), .92, 6, 8)], 33, leaves, ROSE, "zone_blossom", flat=.55)
    return m


def alder(shades=MARSH, seed=52, leaves=38, name="alder"):
    m = Mesh(name, 1500)
    limb(m, [((-.12, 0, -.3), .42), ((-.2, 0, .1), .27), ((-.55, .05, 1.2), .19), ((-.75, .05, 2.4), .14), ((-1.15, .1, 3.6), .07)], 7, 4)
    limb(m, [((.15, .1, -.3), .40), ((.22, .1, .1), .25), ((.45, .2, 1.4), .18), ((.40, .25, 2.8), .13), ((.7, .3, 4.3), .07)], 7, 4)
    limb(m, [((.05, -.2, -.3), .30), ((.10, -.28, .1), .20), ((.35, -.8, 1.1), .13), ((.8, -1.25, 2.1), .06)], 6, 3)
    clustered_crown(m, [((.75, .3, 4.85), 1.20, 6, 11), ((-1.2, .1, 4.1), 1.10, 6, 10), ((-.15, .5, 4.2), .85, 6, 8), ((1.0, -1.35, 2.75), .90, 6, 9), ((-.2, -.5, 3.5), .75, 5, 8)], seed, leaves, shades, "zone_leaf", flat=.6)
    return bark(m, lin("#A89378"))


def swept(shades=PINE, seed=71, leaves=44, name="swept"):
    m = Mesh(name, 1400)
    limb(m, [((0, 0, -.35), .62), ((0, 0, .1), .44), ((.32, 0, .8), .34), ((.95, 0, 1.6), .28), ((1.75, 0, 2.1), .22), ((2.7, 0, 2.5), .15), ((3.5, 0, 2.75), .07)], 9, 5)
    limb(m, [((.6, 0, 1.2), .17), ((.5, .2, 2.0), .12), ((.9, .3, 2.9), .06)], 5, 0, .1)
    clustered_crown(m, [((.95, .2, 3.35), 1.05, 6, 10), ((2.15, .1, 3.15), 1.20, 6, 11), ((3.45, 0, 3.05), 1.05, 6, 10), ((4.45, -.05, 2.95), .65, 5, 7), ((2.6, .95, 2.85), .75, 5, 8), ((2.5, -1.0, 2.8), .72, 5, 8)], seed, leaves, shades, "zone_leaf", flat=.32)
    return m


def cushion(leaves=30):
    m = Mesh("cushion", 1000)
    limb(m, [((0, 0, -.3), .46), ((0, 0, .1), .31), ((-.18, 0, .6), .24), ((.12, 0, 1.2), .19), ((.0, 0, 1.8), .10)], 8, 5)
    limb(m, [((.02, 0, .9), .13), ((.7, .1, 1.3), .08), ((1.2, .1, 1.5), .04)], 5, 0, .1)
    clustered_crown(m, [((0, 0, 2.25), 1.0, 6, 11), ((-.8, .3, 1.95), .65, 5, 8), ((1.2, .1, 1.7), .72, 5, 9), ((.3, -.8, 1.9), .62, 5, 8)], 88, leaves, PINE, "zone_leaf", flat=.36)
    return m


def gnarl(leaves=40):
    m = Mesh("gnarl", 1700)
    limb(m, [((0, 0, -.4), 1.0), ((0, 0, .1), .68), ((.5, .1, .8), .48), ((.25, .1, 1.7), .42), ((-.55, 0, 2.4), .36), ((-.75, 0, 3.3), .27), ((-.1, 0, 4.2), .15)], 10, 6)
    limb(m, [((.2, .1, 1.7), .27), ((1.2, .3, 2.1), .20), ((1.9, .2, 2.9), .13), ((2.7, .2, 3.3), .06)], 6, 0, .12)
    limb(m, [((-.7, 0, 2.7), .20), ((-1.7, -.2, 3.0), .14), ((-2.3, -.2, 3.7), .06)], 5, 0, .12)
    clustered_crown(m, [((-.05, 0, 5.0), 1.45, 7, 11), ((2.7, .2, 4.0), 1.25, 6, 10), ((1.4, .5, 4.7), .95, 6, 8), ((-2.3, -.2, 4.4), 1.15, 6, 10), ((-.6, -1.3, 4.4), .95, 6, 8)], 66, leaves, CAVE, "zone_leaf", flat=.5)
    if not plants.LITE[0]:
        strands(m, [((2.9, .6, 3.5), 1.6), ((2.4, -.5, 3.5), 1.1), ((-2.6, .3, 4.0), 1.7), ((-2.0, -.8, 4.0), 1.2), ((.5, -1.2, 4.0), 1.3), ((3.4, -.1, 3.6), .9)], CAVE, 13)
    return mossy(m, 3.2, .9)


def strands(m, drops, shades, seed, leaf=.17):
    r = random.Random(seed)
    for (x, y, z), long in drops:
        side = Vector((math.cos(r.random() * TAU), math.sin(r.random() * TAU), 0)).normalized()
        out = Vector((-side.y, side.x, 0))
        count = max(3, round(long / .30))
        path = [Vector((x, y, z)) + out * .10 * math.sin(k * 1.3) - UP * long * k / count for k in range(count + 1)]
        v = [p + side * s * .018 for p in path for s in (-1, 1)]
        f = [(k * 2, k * 2 + 1, k * 2 + 3, k * 2 + 2) for k in range(count)]
        m.add(v, f, [out] * len(v), [(*tone(shades, .35), 1 - .6 * (k // 2) / count) for k in range(len(v))], None, "zone_herb")
        for k in range(1, count + 1):
            for s in (-1, 1):
                a = path[k] + UP * r.uniform(0, .1)
                size = leaf * r.uniform(.8, 1.25) * (1 - .35 * k / count)
                tip = a + side * s * size + out * r.uniform(-.4, .6) * size - UP * size * .75
                mid = a.lerp(tip, .5)
                w = (tip - a).cross(out).normalized() * size * .42
                c = (*tone(shades, r.uniform(.4, .85)), 1 - .6 * k / count)
                m.add([a, mid - w, tip, mid + w], [(0, 1, 2, 3)], [out + UP * .4] * 4, [c] * 4, None, "zone_herb")


def willowy(leaves=10):
    keep = plants.TAU
    m = plants.willow(leaves)
    return m


def fir(tiers, seed, shades, name, snow=False):
    near = not plants.LITE[0]
    m = conifer(name, seed, shades, tiers, snow, near)
    width, rows = (21, 6) if near else (11, 3)
    stride = width * rows
    first = len(m.v) - tiers * stride
    if first < 0 or any(m.mats[mat] != "zone_needle" for face, mat in zip(m.f, m.m) if max(face) >= first):
        raise ValueError(name)
    for k in range(tiers):
        start = first + k * stride
        for row in range(1 if k else 0, rows - 1):
            for i in range(width):
                idx = start + row * width + i
                x, y, z = m.v[idx]
                a = TAU * i / (width - 1)
                wave = math.sin(a * 3 + seed + k * 2.4) + .42 * math.cos(a * 5)
                weight = (1 - row / (rows - 1)) * .11 * wave
                m.v[idx] = (x * (1 + weight), y * (1 + weight), z - weight * 1.12)
    for k in range(tiers - 1):
        above = first + (k + 1) * stride
        floor = max(p[2] for p in m.v[above:above + width])
        lift = max(0, floor + (1.0 if tiers == 3 else .57) - m.v[above - 1][2])
        for row, weight in enumerate((0, 0, 0, .18, .62, 1) if near else (0, 0, 1)):
            for i in range(width):
                idx = above - stride + row * width + i
                x, y, z = m.v[idx]
                m.v[idx] = (x, y, z + lift * weight)
    return m


def tallfir():
    m = fir(5, 13, SPRUCE, "tallfir")
    m.v = [(x * .80, y * .80, z * 1.22 if z > 0 else z) for x, y, z in m.v]
    return m


def firlet():
    m = fir(3, 29, (lin("#5C8F46"), lin("#97B958"), lin("#DDE08A")), "firlet")
    m.v = [(x * .52, y * .52, z * .50) for x, y, z in m.v]
    return m


def tallsnow():
    m = fir(5, 41, RIME, "tallsnow", True)
    m.v = [(x * .74, y * .74, z * 1.25 if z > 0 else z) for x, y, z in m.v]
    return m


def snowlet():
    m = fir(3, 47, RIME, "snowlet", True)
    m.v = [(x * .50, y * .50, z * .48) for x, y, z in m.v]
    return m


def birch(leaves=26):
    m = Mesh("birch", 1400)
    limb(m, [((0, 0, -.3), .46), ((0, 0, .12), .31), ((.16, 0, 1.2), .23), ((-.08, 0, 2.6), .18), ((.15, 0, 4.0), .12), ((.1, 0, 5.2), .05)], 8, 4)
    limb(m, [((.05, 0, 1.9), .12), ((.85, .2, 2.8), .08), ((1.45, .3, 3.7), .04)], 5, 0, .05)
    limb(m, [((-.05, 0, 2.5), .11), ((-.85, -.2, 3.3), .07), ((-1.3, -.3, 4.2), .04)], 5, 0, .05)
    limb(m, [((0, 0, 3.0), .09), ((.1, -.8, 3.9), .05), ((.1, -1.1, 4.6), .03)], 4, 0, .05)
    clustered_crown(m, [((.1, 0, 5.4), 1.0, 6, 10), ((1.5, .3, 4.05), .85, 6, 9), ((-1.35, -.3, 4.5), .88, 6, 9), ((.1, -1.15, 4.8), .66, 5, 7)], 27, leaves, SNOW, "zone_leaf", flat=.42)
    return bark(m, lin("#C9C2B8"))


def hydrangea(petal="#A9B9EE", light="#EEF0FF", name="hydrangea"):
    m = shrub(12, BUSH, name)
    r = random.Random(6)
    low, high = lin(petal), lin(light)
    for i in range(9 if not plants.LITE[0] else 6):
        a, up = TAU * i / 9 * 2.4, .15 + .8 * ((i * .37) % 1)
        d = Vector((math.cos(a) * math.cos(up), math.sin(a) * math.cos(up), math.sin(up)))
        at = Vector((.05, .02, .38)) + Vector((d.x * .86, d.y * .74, d.z * .66))
        dirs, f = plants.ball(3, 6)
        size = r.uniform(.15, .21)
        m.add([at + q * size * (1, .8)[k % 2] for k, q in enumerate(dirs)], f, dirs, [(*mix(low, high, .5 + .5 * q.z), .86) for q in dirs], None, "zone_herb")
    return m


def stonebody(m, at, size, seed, base, light, moss, cols=9, rows=6):
    dirs, f = plants.ball(rows, cols)
    v, c = [], []
    for d in dirs:
        k = 1 + .22 * noise.noise(d * 1.4 + Vector((seed, 2, 5))) + .08 * noise.noise(d * 3.1 + Vector((seed, 7, 1)))
        p = Vector(at) + Vector((d.x * size[0], d.y * size[1], d.z * size[2])) * k
        v.append(p)
    n = smooth(v, f)
    for q in n:
        q.normalize()
    if sum(a.dot(b) for a, b in zip(n, dirs)) < 0:
        n = [-q for q in n]
    for p, q in zip(v, n):
        t = max(0, min(1, .5 + .5 * q.z))
        tint = mix(base * .72, light, t)
        w = step(.45, .8, q.z + .25 * noise.noise(p * 2.2))
        c.append((*mix(tint, mix(MOSS, MOSS_HIGH, t), w * moss), 1))
    m.add(v, f, n, c, None, "zone_herb")


def mossrock(moss=.9, name="mossrock"):
    m = Mesh(name, 500)
    base, light = lin("#8E8A86"), lin("#C9C2B6")
    big = plants.LITE[0]
    stonebody(m, (0, 0, .25), (.85, .66, .62), 1, base, light, moss, 7 if big else 11, 4 if big else 7)
    stonebody(m, (.85, .35, .10), (.45, .40, .32), 2, base, light, moss, 6 if big else 8, 3 if big else 5)
    stonebody(m, (-.70, -.50, .06), (.34, .38, .24), 3, base, light, moss * .7, 5 if big else 8, 3 if big else 5)
    return m


def log(snow=False, name="log"):
    m = Mesh(name, 700)
    sides = 6 if plants.LITE[0] else 9
    path = [((-1.75, .06, .26), .36), ((-1.0, 0, .27), .31), ((0, .05, .25), .29), ((1.0, -.03, .24), .27), ((1.7, 0, .22), .25)]
    limb(m, path, sides * 2 if plants.LITE[0] else sides, 0, 0)
    limb(m, [((.5, 0, .40), .11), ((.75, .25, .75), .08), ((.8, .32, 1.0), .05)], 5, 0, .1)
    pale, ring = lin("#E3C998"), lin("#B98F5E")
    for x, rad, s in ((-1.76, .35, -1), (1.71, .24, 1)):
        v = [Vector((x, 0 if s > 0 else .06, .26 if s < 0 else .22))] + [Vector((x, (0 if s > 0 else .06) + math.cos(TAU * i / 9) * rad, (.26 if s < 0 else .22) + math.sin(TAU * i / 9) * rad)) for i in range(9)]
        m.add(v, [(0, 1 + i, 1 + (i + 1) % 9) for i in range(9)], [Vector((s, 0, .2))] * 10, [(*pale, 1)] + [(*ring, 1)] * 9, None, "zone_herb")
    tint, top = (SNOW[1], SNOW[2]) if snow else (MOSS, MOSS_HIGH)
    r = random.Random(3)
    for x, long in ((-.9, .85), (.45, .55), (1.25, .35)):
        dirs, f = plants.ball(4, 7)
        v = [Vector((x + d.x * long, .02 + d.y * .27, .47 + d.z * .13)) for d in dirs]
        m.add(v, f, dirs, [(*mix(tint, top, .5 + .5 * d.z), 1) for d in dirs], None, "zone_herb")
    if not snow and not plants.LITE[0]:
        for x, y, z in ((-.35, -.32, .30), (-.02, -.33, .38), (-1.35, -.36, .34)):
            mushroom(m, Vector((x, y, z)), .13, .11, Vector((0, -.75, .7)))
    return mossy(m, .8, .35) if not snow else m


def mushroom(m, at, tall, size, way=UP, cap="#D98F55", light="#F6DDB0"):
    way = Vector(way).normalized()
    u = way.orthogonal().normalized()
    w = way.cross(u)
    ivory, warm, pale = lin("#F3E6CB"), lin(cap), lin(light)
    rows = [(size * .30, 0, ivory * .8), (size * .24, tall, ivory), (size, tall * .92, pale * .9), (size * .82, tall + size * .42, warm), (size * .38, tall + size * .66, mix(warm, pale, .5))]
    v, c, f = [], [], []
    for rad, h, tint in rows:
        for i in range(5):
            a = TAU * i / 5
            v.append(at + (u * math.cos(a) + w * math.sin(a)) * rad + way * h)
            c.append((*tint, 1))
    for j in range(4):
        f += [(j * 5 + i, j * 5 + (i + 1) % 5, j * 5 + 5 + (i + 1) % 5, j * 5 + 5 + i) for i in range(5)]
    f.append(tuple(range(20, 25)))
    m.add(v, f, None, c, None, "zone_herb")


def caps():
    m = Mesh("caps", 420)
    for x, y, tall, size in ((0, 0, .20, .15), (.22, .10, .13, .10), (-.17, .16, .10, .085), (.06, -.22, .08, .07)):
        mushroom(m, Vector((x, y, -.02)), tall, size, Vector((x * .5, y * .5, 1)))
    return m


def litter():
    r = random.Random(14)
    m = Mesh("litter", 120)
    tones = [lin(q) for q in ("#C9A25A", "#D9BE6C", "#A9A658", "#B98552")]
    for i in range(22):
        a, d = r.random() * TAU, 1.15 * math.sqrt(r.random())
        at = Vector((math.cos(a) * d, math.sin(a) * d, r.uniform(.035, .06)))
        turn = r.random() * TAU
        way, side = Vector((math.cos(turn), math.sin(turn), r.uniform(-.15, .25))), Vector((-math.sin(turn), math.cos(turn), r.uniform(-.2, .2)))
        s = r.uniform(.07, .12)
        c = (*tones[i % 4], 1)
        m.add([at - way * s, at + side * s * .55, at + way * s, at - side * s * .55], [(0, 1, 2, 3)], [UP] * 4, [c] * 4, None, "zone_herb")
    return m


def tussock(shades, name, blades=26, tall=(.38, .72), spread=.34):
    r = random.Random(len(name) * 7)
    m = Mesh(name, 260)
    for k in range(blades):
        a, d = r.random() * TAU, spread * math.sqrt(r.random())
        blade(m, r, (math.cos(a) * d, math.sin(a) * d, -.03), a + r.uniform(-.7, .7), r.uniform(.14, .38), r.uniform(*tall), r.uniform(.034, .052), shades)
    return m


def posy(petals, name, blades=9, tall=(.22, .46), size=(.075, .11), count=8, spread=.42):
    r = random.Random(len(name) * 11 + 3)
    m = Mesh(name, 300)
    grass = (lin("#5F8F40"), lin("#94B652"), lin("#D9DD88"))
    for k in range(blades):
        a, d = r.random() * TAU, spread * math.sqrt(r.random())
        blade(m, r, (math.cos(a) * d, math.sin(a) * d, -.03), a, r.uniform(.10, .26), r.uniform(.20, .38), r.uniform(.030, .044), grass)
    for k in range(count):
        a, d = TAU * k / count * 1.6 + r.uniform(-.3, .3), spread * math.sqrt((k + .6) / count)
        flower(m, r, (math.cos(a) * d, math.sin(a) * d, 0), r.uniform(*tall), lin(petals[k % len(petals)]), lin("#F2BE55"), r.uniform(*size))
    return m


def vine(shades=GREEN):
    m = Mesh("vine", 420)
    r = random.Random(5)
    strands(m, [((x, .10 + .06 * math.sin(k * 2), .06), r.uniform(1.3, 3.1)) for k, x in enumerate((-1.0, -.62, -.25, .12, .5, .92))], shades, 8, .23)
    return m


def nested(make):
    def run():
        plants.LITE[0] = True
        m = make()
        plants.LITE[0] = False
        return m
    return run


GRASSY, STRAW, REEDY, FROST = (lin("#6B9A40"), lin("#A2C052"), lin("#E3DF8C")), (lin("#8A8F45"), lin("#CDBB5C"), lin("#F6E2A0")), (lin("#5B8A55"), lin("#9ABB66"), lin("#DEDD95")), (lin("#8BA9A6"), lin("#C3D6D2"), lin("#F4F6EE"))
TREES = {
    "ancient": (ancient, lambda: ancient(leaves=20)), "elder": (elder, lambda: elder(20)), "leaning": (leaning, lambda: leaning(leaves=0)), "poplar": (poplar, lambda: poplar(leaves=0)),
    "linden": (lambda: named(plants.oak(34, "linden"), DEEP), lambda: named(plants.oak(0, "linden"), DEEP)), "sapling": (sapling, lambda: sapling(leaves=0)), "cherry": (cherry, lambda: cherry(0)),
    "tallfir": (tallfir, tallfir), "firlet": (firlet, firlet), "alder": (alder, lambda: alder(leaves=0)), "marsh": (lambda: poplar(MARSH, 37, 30, "marsh", "#B7AF96"), lambda: poplar(MARSH, 37, 0, "marsh", "#B7AF96")),
    "willow": (lambda: plants.willow(12), lambda: weep()), "swept": (swept, lambda: swept(leaves=0)), "cushion": (cushion, lambda: cushion(0)), "golden": (lambda: sapling(GOLDEN, 12, 18, "golden"), lambda: sapling(GOLDEN, 12, 0, "golden")),
    "gnarl": (gnarl, lambda: gnarl(0)), "tallsnow": (tallsnow, tallsnow), "snowlet": (snowlet, snowlet), "birch": (birch, lambda: birch(0)),
}
BUSHES = {
    "bramble": (lambda: shrub(18, LINDEN, "bramble"), lambda: shrub(0, LINDEN, "bramble")), "hydrangea": (hydrangea, hydrangea), "azalea": (lambda: hydrangea("#EE9DB4", "#FFE3E4", "azalea"), lambda: hydrangea("#EE9DB4", "#FFE3E4", "azalea")),
    "drift": (lambda: shrub(12, SNOWY, "drift"), lambda: shrub(0, SNOWY, "drift")), "log": (log, log), "snowlog": (lambda: log(True, "snowlog"), lambda: log(True, "snowlog")), "mossrock": (mossrock, mossrock),
    "coldrock": (lambda: mossrock(0, "coldrock"), lambda: mossrock(0, "coldrock")),
}
COVER = {
    "tussock": lambda: tussock(GRASSY, "tussock"), "straw": lambda: tussock(STRAW, "straw", 28, (.30, .62), .30), "sedge": lambda: tussock(REEDY, "sedge", 26, (.55, 1.05), .30), "rimegrass": lambda: tussock(FROST, "rimegrass", 22, (.24, .46), .28),
    "caps": caps, "litter": litter, "cosmos": lambda: posy(("#F7C6D3", "#FFF3EE", "#F2A9BF"), "cosmos"), "bluebell": lambda: posy(("#A9B8F0", "#CFC9F5", "#8FA6E6"), "bluebell"), "iris": lambda: posy(("#F7DC7A", "#FFF2C0", "#B9A6E8"), "iris", 11, (.40, .72), (.09, .12), 7),
    "buttercup": lambda: posy(("#F9D768", "#FFF1B8", "#FFFFFF"), "buttercup", 8, (.14, .28)), "duskbell": lambda: posy(("#BFA8EA", "#E3D4FA", "#9FD8D2"), "duskbell"), "snowdrop": lambda: posy(("#FFFFFF", "#DCEBFA", "#C6DCF5"), "snowdrop", 6, (.14, .26), (.06, .085), 8), "vine": vine,
}


def named(m, shades):
    low = [plants.GREEN[k] for k in range(3)]
    for q, k in zip(m.f, m.m):
        if "leaf" in m.mats[k]:
            for i in q:
                if i in m.__dict__.setdefault("dyed", set()):
                    continue
                m.dyed.add(i)
                c = Vector(m.c[i][:3])
                t = max(0, min(1, (c.y - low[0].y) / (low[2].y - low[0].y)))
                m.c[i] = (*tone(shades, t), m.c[i][3])
    return m


def weep():
    m = Mesh("willow", 400)
    limb(m, [((0, 0, -.3), .66), ((0, 0, .15), .50), ((.18, 0, .9), .37), ((-.05, .04, 1.9), .31), ((0, 0, 3.6), .15)], 8, 5)
    clustered_crown(m, [((0, 0, 4.35), 1.6, 6, 12), ((-1.3, .2, 3.85), 1.15, 6, 9), ((1.35, -.1, 3.8), 1.12, 6, 9)], 14, 0, WILLOW, "zone_leaf", flat=.5)
    r = random.Random(4)
    for i in range(14):
        a = TAU * i / 14 + r.uniform(-.1, .1)
        out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        d, long = r.uniform(1.9, 2.4), r.uniform(1.6, 2.6)
        v = [out * d * .85 + side * s * .42 + UP * 4.1 for s in (-1, 1)] + [out * (d + .25) + side * s * .34 + UP * (4.0 - long * .55) for s in (-1, 1)] + [out * (d + .15) + UP * (4.0 - long)]
        c = [(*tone(WILLOW, q), w) for q, w in ((.75, .75), (.75, .75), (.45, .5), (.45, .5), (.25, .2))]
        m.add(v, [(0, 1, 3, 2), (2, 3, 4)], [out + UP * .5] * 5, c, None, "zone_tuft_needle")
    return m


def glowcap(out):
    import importlib.util
    spec = importlib.util.spec_from_file_location("wild", os.path.join(HERE, "..", "flora", "plants.py"))
    wild = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(wild)
    counts = []
    ivory, shade, amber, honey, light, under = (lin(q) for q in ("#F3E6CB", "#CDB999", "#D9A068", "#E8C48E", "#FFE9B4", "#FFDDA0"))
    for title, ring in (("glowcap", 14), ("glowcap_far", 8)):
        p = wild.Plant(title, .012, .6)
        for a, out_at, h, size in ((0, 0, 2.35, 1.15), (2.2, .85, 1.35, .66), (4.6, .72, .85, .46)):
            root, top = around(a, out_at * .75), around(a, out_at) + UP * h
            way = (top - root).normalized()
            long = (top - root).length
            p.lathe(root - UP * .15, [(size * .30, 0, shade, 0), (size * .19, long * .28, ivory * .92, .02), (size * .15, long * .7, ivory, .06), (size * .24, long * .84, ivory, .14), (size * .13, long * 1.05, ivory, .3)], max(6, ring // 2 + 1), way)
            p.lathe(top, [(size * .16, .02, light, .8), (size * .72, -size * .10, under, .75), (size * 1.0, -size * .16, light, .55), (size * 1.02, size * .06, amber, .10), (size * .84, size * .36, amber, .08), (size * .52, size * .58, honey, .12), (size * .18, size * .68, honey, .14)], ring, way)
            if title == "glowcap":
                for k in range(7):
                    b, up = TAU * k / 7 + a, (.42, .72)[k % 2]
                    d = Vector((math.cos(b) * math.cos(up), math.sin(b) * math.cos(up), math.sin(up)))
                    at = top + Vector((d.x * size * .98, d.y * size * .98, d.z * size * .69 + .01))
                    s, u, n = wild.frame(Vector((d.x * .7, d.y * .7, d.z * 1.3)))
                    p.add([at + n * .03] + [at + (s * math.cos(TAU * j / 6) + u * math.sin(TAU * j / 6)) * size * .10 for j in range(6)], [(0, 1 + j, 1 + (j + 1) % 6) for j in range(6)], light, .7)
        tris, tall, wide = p.ship(out)
        counts.append(tris)
    print("GROVE glowcap", counts, flush=True)
    return {"group": "tree", "tris": counts[0], "far_tris": counts[1], "height": round(tall, 3), "radius": round(wide, 3)}


def around(a, d):
    return Vector((math.cos(a) * d, math.sin(a) * d, 0))


def leaf_silhouette(m):
    indices = {i for face, material in zip(m.f, m.m)
               if m.mats[material] in ("zone_leaf", "zone_blossom", "zone_tuft_leaf", "zone_tuft_blossom")
               for i in face}
    if not indices:
        return
    low, high = min(m.v[i][2] for i in indices), max(m.v[i][2] for i in indices)
    size = max(.35, (high - low) * .28)
    for i in indices:
        x, y, z = m.v[i]
        a, b, c = x / size, y / size, (z - low) / size
        fold = math.sin(3.3 * a + c) * math.cos(2.7 * b - c)
        reach = 1 + .07 * fold + .035 * math.sin(4 * b + a)
        m.v[i] = (x * reach, y * (reach - .04 * math.sin(3 * a)), z + size * (.16 * fold - .12 * c + .14))


def ship_all(out):
    book = {"glowcap": glowcap(out)}
    for group, table in (("tree", TREES), ("bush", BUSHES)):
        for name, (near, far) in table.items():
            a, b = near(), nested(far)()
            for m, title in ((a, name), (b, name + "_far")):
                if group == "tree" or name in ("bramble", "drift", "azalea", "hydrangea"):
                    leaf_silhouette(m)
                ship(title, [build(title, [m.rows()])], out)
            book[name] = info(a, group, a.tris(), b.tris())
    for name, make in COVER.items():
        m = make()
        ship(name, [build(name, [m.rows()])], out)
        book[name] = info(m, "cover", m.tris(), 0)
    return book


def info(m, group, near, far):
    row = {"group": group, "tris": near, "far_tris": far, "height": round(max(p[2] for p in m.v), 3), "radius": round(max(math.hypot(p[0], p[1]) for p in m.v), 3)}
    print("GROVE", m.name, row, flush=True)
    return row
