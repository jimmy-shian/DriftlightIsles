import json
import math
import os
import random
import sys

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
for folder in ("wind", "arch_zone_v01", "world_m1"):
    sys.path.insert(0, os.path.join(HERE, "..", folder))
from bake_wind import Glb, MODELS
import home_v2

TAU = math.tau
DOWN = Vector((0, -1, 0))
WORLD = os.path.join(MODELS, "world_m1")
ISLES = os.path.join(MODELS, "islands")


class Shape:
    def __init__(self, paths, shift=(0, 0, 0)):
        v, f, c = [], [], []
        for path in paths:
            for p, t, tint in Glb(path).parts():
                b = len(v)
                v += (p + np.array(shift)).tolist()
                f += (t.reshape(-1, 3) + b).tolist()
                c.append(tint[:, :3] / 65535.0)
        self.f, self.c, self.p = f, np.concatenate(c), v
        self.tree = BVHTree.FromPolygons([Vector(p) for p in v], f)

    def under(self, x, z, top, drop):
        at, n, i, _ = self.tree.ray_cast(Vector((x, top, z)), DOWN, drop)
        return (at, n if n.y > 0 else -n, i) if at else None

    def gap(self, p, reach=30.0):
        hit = self.tree.find_nearest(p, reach)
        return hit[3] if hit[0] else reach

    def tint(self, i):
        return self.c[self.f[i]].mean(axis=0)


class Land:
    def __init__(self, key, ground, soft, hard, water, solid, shift, top, allow, level):
        self.key, self.shift, self.top, self.allow, self.level = key, Vector(shift), top, allow, level
        self.ground, self.soft = Shape(ground, shift), Shape(soft, shift)
        self.hard = Shape(hard, shift) if hard else None
        self.water = Shape(water, shift) if water else None
        self.solid = Shape(solid, shift)
        self.taken = []

    def probe(self, x, z):
        hit = self.ground.under(x, z, self.shift.y + self.top, 90)
        if not hit:
            return None
        at, n, i = hit
        info = {"at": at, "n": n, "tint": self.ground.tint(i), "local": at - self.shift, "wet": False, "shore": 30.0}
        push = self.solid.under(x, z, at.y + 1.6, 3.2)
        info["buried"] = push is None or abs(push[0].y - at.y) > .3
        info["soft"] = self.soft.gap(at + Vector((0, .1, 0)))
        info["hard"] = self.hard.gap(at + Vector((0, .1, 0))) if self.hard else 30.0
        if self.water:
            info["wet"] = self.water.under(x, z, at.y + 6, 5.98) is not None
            info["shore"] = self.water.gap(at)
        if self.level is not None:
            info["wet"] = info["wet"] or at.y < self.level + .02 and math.hypot(info["local"].x, info["local"].z) < 18.4
            info["shore"] = min(info["shore"], abs(math.hypot(info["local"].x, info["local"].z) - 17.0))
        return info

    def good(self, info, rule):
        p = info["local"]
        if info["n"].y < rule.get("flat", .9) or info["soft"] < rule.get("soft", .4) or info["hard"] < rule.get("hard", 1.3):
            return False
        if info["buried"] or info["wet"] and not rule.get("wade"):
            return False
        if not self.allow(p.x, p.z, rule.get("pad", .3)):
            return False
        return rule["where"](info) if "where" in rule else True

    def room(self, at, gap):
        return all((at.x - q.x) ** 2 + (at.z - q.z) ** 2 > (gap + g) ** 2 for q, g in self.taken)


def noise_at(x, z, k):
    from mathutils import noise
    return noise.noise(Vector((x * .07, z * .07, k)))


def row(info, r, size, reach, lift=0.0, spread=.35):
    a = info["at"]
    far = reach * (1 + spread * (r.random() ** 3) * 2.2 - .12 * r.random())
    return [round(float(q), 3) for q in (a.x, a.y - .02 + lift, a.z, r.random() * TAU, size, far, *info["tint"], info["n"].x, info["n"].z)]


def drift(land, out, r, rule, centers, members, spread, gap, size, reach):
    for x, z in centers:
        got = 0
        for _ in range(members * 9):
            if got >= members:
                break
            px, pz = x + r.gauss(0, spread), z + r.gauss(0, spread)
            info = land.probe(px, pz)
            if not info or not land.good(info, rule) or not land.room(info["at"], gap):
                continue
            land.taken.append((info["at"], gap))
            edge = min(1, math.hypot(px - x, pz - z) / (spread * 1.7))
            out.append(row(info, r, size[1] - (size[1] - size[0]) * (edge * .75 + r.random() * .25), reach))
            got += 1


def seek(land, r, rule, count, box, apart):
    found = []
    for _ in range(count * 160):
        if len(found) >= count:
            break
        x, z = r.uniform(box[0], box[1]) + land.shift.x, r.uniform(box[2], box[3]) + land.shift.z
        if any(math.hypot(x - a, z - b) < apart for a, b in found):
            continue
        info = land.probe(x, z)
        if info and land.good(info, rule):
            found.append((x, z))
    return found


HOME_STOPS = [(52.6, 89.2, 7.0), (34.2, 13.2, 4.0), (-15.4, -7.9, 3.2), (-11.35, 19.5, 3.2)]


def home_allow(x, z, pad):
    return home_v2.free(x, -z, pad) and all(math.hypot(x - a, z - b) > d + pad for a, b, d in HOME_STOPS)


def forest_allow(x, z, pad):
    return math.hypot(x - 32.18, z + 2.9) > 5.0 + pad and math.hypot(x + 17.5, z - 16.4) > 3.0 + pad and (pad < 2 or math.hypot(x + 12.4, z - 11.8) > 15)


def isle_allow(row, extra=None):
    lx, _, lz = row["landing"]

    def allow(x, z, pad):
        return math.hypot(x - lx, z - lz) > 4.2 + pad and math.hypot(x, z) < row["radius"] * 1.1 and (extra is None or extra(x, z, pad))

    return allow


def lands():
    w = lambda *names: [os.path.join(WORLD, n + ".glb") for n in names]
    meta = {q["id"]: q for q in json.load(open(os.path.join(ISLES, "isles.json"), encoding="utf-8"))["isles"]}
    core = os.path.join(MODELS, "core_room", "core_solid.glb")
    hard = w("arch", "altar", "bridge", "terrace_stairs", "isle_stairs", "lanterns")
    out = {"home": Land("home", w("home_ground"), w("clutter_near", "boulders", "home_rocks", "pillars_warm", "pillars_cool"), hard + [core], w("water", "foam"), w("solid_home"), (0, 0, 0), 60, home_allow, None),
           "forest": Land("forest", w("isle_ground"), w("clutter_near", "boulders", "pillars_warm", "pillars_cool"), hard, w("water", "foam"), w("solid_isle"), (0, 0, 0), 60, lambda x, z, pad: forest_allow(x + 365, z + 110, pad), None)}
    extra = {"caveland": lambda x, z, pad: abs(x) > 4.6 + pad, "windland": None, "coldland": None, "wetland": None}
    for key, q in meta.items():
        p = lambda part: os.path.join(ISLES, f"{key}_{part}.glb")
        out[key] = Land(key, [p("ground")], [p("rocks"), p("green")] + ([p("glow")] if key == "caveland" else []), None, [p("water")] if key == "wetland" else None, [p("solid")], q["center"], 40, isle_allow(q, extra[key]), 0.0 if key == "wetland" else None)
    return out


HOME = (-95, 95, -100, 100)
FOREST = (-415, -315, -163, -58)


def ring(count, low, high, r, start=0.0, sweep=TAU):
    return [(math.cos(a) * d, math.sin(a) * d) for a, d in ((start + sweep * (i + r.random() * .6) / count, r.uniform(low, high)) for i in range(count))]


def edge(shape, step, r):
    count, keep = {}, []
    for q in shape.f:
        for a, b in zip(q, q[1:] + q[:1]):
            pa, pb = tuple(round(k, 2) for k in shape.p[a]), tuple(round(k, 2) for k in shape.p[b])
            key = (min(pa, pb), max(pa, pb))
            count[key] = count.get(key, 0) + 1
    for (a, b), n in count.items():
        if n == 1:
            for k in range(max(1, int((Vector(a) - Vector(b)).length / .5))):
                keep.append(Vector(a).lerp(Vector(b), r.random()))
    r.shuffle(keep)
    out = []
    for q in keep:
        if all((q - k).length > step for k in out):
            out.append(q)
    return out


def ripples(land, r):
    out = []

    def put(x, y, z, low, high):
        out.append([round(float(q), 3) for q in (x, y, z, r.uniform(low, high), r.random())])

    for key in ("home", "forest", "wetland"):
        for q in edge(land[key].water, 3.6, r):
            if key == "home" and q.x < -300 or key == "forest" and q.x > -300 or q.y > 8 and key == "home" or q.y < -30:
                continue
            put(q.x, q.y + .05, q.z, .7, 1.25)
    c = land["wetland"].shift
    for x, z in ring(26, 15.4, 16.6, r):
        put(c.x + x, c.y + .05, c.z + z, .8, 1.4)
    return out


def scatter(names):
    r = random.Random(2512)
    land = lands()
    out = {n: [] for n in names}
    home, forest, wet, wind, cave, cold = (land[k] for k in ("home", "forest", "wetland", "windland", "caveland", "coldland"))

    def add(kind, where, rule, centers, members, spread, gap, size, reach):
        drift(where, out[kind], r, rule, centers, members, spread, gap, size, reach)

    def at(where, rows):
        return [(x + where.shift.x, z + where.shift.z) for x, z in rows]

    grove = {"soft": 1.5, "hard": 4.5, "pad": 2.2, "flat": .95, "where": lambda i: i["shore"] > 6.0}
    add("bamboo", home, grove, [(-60, 32), (-56, 38), (-13, 32), (8, 62)] + seek(home, r, grove, 6, HOME, 22), 1, .8, 1.5, (.85, 1.2), 340)
    add("bamboo", forest, grove, [(-349, -98), (-352, -120)] + seek(forest, r, grove, 4, FOREST, 16), 1, .8, 1.5, (.85, 1.15), 340)

    star = {"soft": .5, "pad": .1, "where": lambda i: i["shore"] > 1.5}
    add("starbloom", home, star, [(14, 15), (15, 22), (9, 8), (-39, -21), (-52, -17), (26, 27), (-34, 40), (47, -2)] + seek(home, r, star, 9, HOME, 14), 6, 1.6, .38, (.85, 1.3), 31)
    add("starbloom", forest, star, seek(forest, r, star, 8, FOREST, 11), 5, 1.5, .38, (.85, 1.3), 31)

    damp = {"soft": .35, "pad": .1, "flat": .86, "where": lambda i: i["soft"] < 1.7 or i["shore"] < 5}
    add("fern", home, damp, [(-50, -24), (-38, -25), (-8, 36), (-34, 46)] + seek(home, r, damp, 30, HOME, 9), 3, 1.3, .55, (.8, 1.35), 28)
    add("fern", forest, damp, seek(forest, r, damp, 21, FOREST, 7), 3, 1.4, .55, (.85, 1.45), 28)

    field = {"soft": .35, "pad": .1, "where": lambda i: i["shore"] > 1.2 and noise_at(i["at"].x, i["at"].z, 3) > -.18}
    add("meadow", home, field, [(22, 20), (15, 30), (18, 46), (12, 44), (-32, 36), (-44, -18), (-10, 38), (4, 14)] + seek(home, r, field, 40, HOME, 8), 6, 1.8, .42, (.85, 1.35), 27)
    add("meadow", forest, field, [(-341, -104), (-345, -112)] + seek(forest, r, field, 16, FOREST, 8), 4, 1.7, .42, (.85, 1.3), 27)

    bank = {"soft": .3, "flat": .7, "wade": True, "pad": .3, "where": lambda i: -.38 < i["local"].y < .5 and (i["shore"] < 2.6) and math.hypot(i["local"].x + 13.2, i["local"].z + 9.1) > 2.4}
    lx, lz = -21.32, -14.82
    shore = [(-16.9, -4.2), (-13.5, -11.5), (-17.4, 1.5), (-15.6, -7.6), (-7, -16)] + [q for q in ring(20, 16.6, 18.3, r) if math.hypot(q[0] - lx * .62, q[1] - lz * .62) > 4.2]
    creek = [(20, 17), (24, 14.5), (28, 22), (31, 25), (35, 20), (39, 25), (23, 9), (33, 15)]
    add("reed", wet, bank, at(wet, shore + creek), 3, .8, .5, (.75, 1.2), 34)
    add("fern", wet, {"soft": .35, "flat": .86, "where": lambda i: 1.5 < i["shore"] < 9}, at(wet, ring(9, 20, 27, r)), 2, 1.4, .6, (.8, 1.2), 30)
    wetfield = {"soft": .35, "where": lambda i: i["shore"] > 3}
    add("meadow", wet, wetfield, at(wet, [(-20, -3), (-26, -8), (-14, -22), (17, 25), (13, 23)] + ring(9, 22, 42, r)), 3, 1.6, .45, (.85, 1.25), 25)
    if "lily" in out:
        beds = [(-9, -9.5), (-3, -12.5), (-12, 3), (5, 11), (-4, 10.5), (11, -6)]
        c = wet.shift
        for x, z in beds:
            for _ in range(7):
                px, pz = x + r.gauss(0, 1.5), z + r.gauss(0, 1.5)
                p = Vector((c.x + px, c.y + .03, c.z + pz))
                if not 5 < math.hypot(px, pz) < 15.2 or not wet.room(p, .75) or wet.soft.gap(p) < .25:
                    continue
                wet.taken.append((p, .75))
                out["lily"].append(row({"at": p, "n": Vector((0, 1, 0)), "tint": [.10, .22, .27]}, r, r.uniform(.85, 1.35), 40, .02))

    gale = {"soft": .5, "flat": .87, "where": lambda i: noise_at(i["at"].x, i["at"].z, 7) > -.25 and not (-6.5 < i["local"].x < -1.5 and i["local"].z > -7)}
    add("plume", wind, gale, at(wind, [(3, 17), (-1, 13), (7, 14), (10, 19), (-13, 14), (2, 4), (-16, -14)] + ring(11, 8, 36, r)), 4, 1.5, .55, (.85, 1.4), 24)
    add("meadow", wind, gale, at(wind, ring(8, 10, 34, r)), 3, 1.4, .45, (.8, 1.15), 22)

    dim = {"soft": .16, "pad": -1.0, "flat": .8}
    add("shroom", cave, dim, at(cave, [(s * r.uniform(3.9, 4.6), z) for s in (-1, 1) for z in range(-13, 14, 4)]), 2, .45, .4, (.8, 1.5), 28)
    add("shroom", cave, {"soft": .2, "pad": 0, "where": lambda i: i["soft"] < 2.2}, at(cave, [(-8, 20), (9, 21), (-9, -21), (8, -20), (-15, 22), (16, 20), (13, -24), (-20, 16), (20, 14)]), 3, 1.4, .5, (.9, 1.6), 30)
    gem = {"soft": .75, "pad": 1.0, "flat": .85}
    add("crystal", cave, gem, at(cave, [(-7.5, 20), (7.5, 19.5), (-8, -20.5), (9, -21), (-18, 20), (19, 19), (24, 22), (-24, -20), (18, -17), (-33, 14), (34, -10), (-14, 29), (12, 33)]), 1, .8, 1.0, (.75, 1.35), 120)
    add("fern", cave, {"soft": .35, "flat": .85, "where": lambda i: i["soft"] < 2}, at(cave, [(-7, 23), (8, 24), (-12, 24), (-8, -23), (14, 25)] + ring(8, 22, 40, r)), 2, 1.4, .6, (.8, 1.3), 30)

    snow = {"soft": .4, "flat": .86, "where": lambda i: math.hypot(i["local"].x - 8, (i["local"].z + 4) * 1.2) > 13.6}
    add("frost", cold, snow, at(cold, [(-7, 15), (-2, 13), (-12, 15), (2, 16), (6, 14), (-15, 8), (20, 8)] + ring(20, 14, 40, r)), 4, 1.5, .5, (.65, 1.45), 30)
    return out, ripples(land, r)
