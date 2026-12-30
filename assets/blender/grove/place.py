import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "flora"))
import numpy as np
import spots as base
from mathutils import Vector

TAU = math.tau


class Plain(base.Glb):
    def parts(self):
        for node in self.meta["nodes"]:
            if "mesh" in node:
                shift = np.array(node.get("translation", (0, 0, 0)), dtype=float)
                for q in self.meta["meshes"][node["mesh"]]["primitives"]:
                    a = q["attributes"]
                    v = self.read(a["POSITION"]) + shift
                    yield v, self.read(q["indices"]).ravel().astype(np.int64), self.read(a["COLOR_0"]) if "COLOR_0" in a else np.full((len(v), 4), 65535.0)


base.Glb = Plain
WIND = -math.atan2(.5, .86)
SIZES = {"ancient": (1.0, 1.1), "elder": (.8, 1.0), "leaning": (.70, 1.05), "poplar": (.72, 1.10), "linden": (.58, .92), "sapling": (.85, 1.55), "cherry": (.80, 1.15), "tallfir": (.72, 1.12), "firlet": (.8, 1.5),
         "alder": (.80, 1.20), "marsh": (.68, 1.05), "willow": (.85, 1.25), "swept": (.85, 1.45), "cushion": (.8, 1.5), "golden": (.8, 1.35), "gnarl": (.68, 1.05), "tallsnow": (.72, 1.15), "snowlet": (.8, 1.6), "birch": (.72, 1.12),
         "bramble": (.8, 1.5), "hydrangea": (.8, 1.35), "azalea": (.8, 1.35), "drift": (.8, 1.4), "log": (.75, 1.1), "snowlog": (.75, 1.1), "mossrock": (.7, 1.5), "coldrock": (.7, 1.5)}
CROWN = {"ancient": 3.4, "elder": 3.2, "leaning": 1.7, "poplar": 1.15, "linden": 1.9, "sapling": .95, "cherry": 1.6, "tallfir": 1.5, "firlet": .85, "alder": 1.4, "marsh": 1.15, "willow": 1.9, "swept": 1.6, "cushion": 1.2, "golden": .95, "gnarl": 1.8, "tallsnow": 1.5, "snowlet": .85, "birch": 1.3}
SMALL = ("sapling", "firlet", "golden", "snowlet", "cushion")
REACH = {"litter": 30, "caps": 26, "vine": 85, "sedge": 44, "log": 80, "snowlog": 80}

PLAN = {
    "home": {
        "clear": [(34.2, 13.2, 14, "spawn"), (12, 35, 11, "build"), (52.6, 89.2, 9, "core"), (-41.5, -19, 8, "court"), (68, -34, 9, "terrace"), (-15.4, -7.9, 4, "fishing"), (-11.35, 19.5, 4, "fishing"), (60, 8, 6, "ruin"), (-70, 46, 6, "ruin")],
        "sight": [((34, 13), (-3, -46), 7), ((-42, -4), (-46.5, -32), 5), ((-24, 4), (-46.5, -32), 5), ((-21, 38), (-21, 46), 4)],
        "hero": [("ancient", -1, 57, 1.05, .6), ("leaning", 12, -2, 1.05, 2.6), ("cherry", 49, 23, 1.15, .4), ("leaning", -9.5, 27, .95, 3.0), ("cherry", -58, -20, 1.2, 1.0), ("leaning", -70, 30, 1.0, 1.0), ("poplar", 22, 30, 1.0, 0), ("poplar", 25, 33, .8, 1)],
        "woods": [(-72, 14, 16, 20, "linden linden poplar leaning sapling sapling"), (-52, 62, 14, 16, "tallfir linden firlet firlet sapling"), (6, 74, 14, 15, "linden poplar poplar sapling firlet"), (38, 64, 14, 14, "linden leaning sapling poplar"),
                  (66, 48, 14, 13, "tallfir firlet firlet linden sapling"), (80, 6, 12, 8, "leaning poplar sapling linden"), (-14, -80, 18, 9, "tallfir tallfir firlet poplar"), (26, -80, 16, 8, "tallfir firlet linden"), (-60, -10, 12, 6, "cherry sapling poplar"),
                  (52, -14, 14, 6, "cherry leaning sapling"), (-46, 34, 10, 5, "poplar sapling leaning"), (32, 92, 12, 6, "leaning sapling firlet"), (84, -16, 12, 5, "poplar sapling")],
        "bush": "bramble bramble hydrangea azalea mossrock log", "cover": "tussock tussock tussock cosmos cosmos litter caps", "drifts": 170, "drift": "tussock tussock cosmos", "vines": 44, "stones": 14},
    "forest": {
        "clear": [(32.2, -2.9, 6, "landing"), (15, 30, 9, "build"), (-17.5, 16.4, 4.5, "fishing"), (-9, 23, 6, "ruin"), (-14, -16, 6, "ruin")],
        "sight": [((32, -3), (12, -12), 4), ((32, -3), (-13, 11), 3.5)],
        "hero": [("elder", -2, 33, 1.05, .8), ("elder", 25, -22, .95, 2.4), ("leaning", 20, 3.5, .95, 2.9), ("elder", -34, -14, .9, 4.0)],
        "woods": [(-33, -20, 15, 24, "linden linden tallfir sapling leaning"), (-42, 2, 10, 11, "tallfir firlet linden"), (-12, -45, 12, 15, "tallfir tallfir firlet linden"), (20, -38, 13, 17, "linden tallfir sapling"), (37, -18, 10, 10, "linden leaning sapling"),
                  (-4, 42, 14, 19, "linden linden tallfir sapling firlet"), (-24, 36, 13, 16, "tallfir firlet linden"), (30, 28, 12, 16, "linden tallfir sapling leaning"), (10, 14, 8, 4, "sapling leaning"), (4, -8, 10, 4, "sapling firlet")],
        "bush": "bramble bramble hydrangea mossrock mossrock log log", "cover": "tussock tussock bluebell bluebell fern fern litter caps", "drifts": 90, "drift": "tussock fern bluebell", "vines": 26, "stones": 10},
    "wetland": {
        "clear": [(-21.3, -14.8, 6, "landing"), (-34, -26, 8, "build"), (-13.2, -9.1, 4, "fishing"), (6, -23, 5, "ruin"), (28, -14, 5, "ruin"), (-24, 14, 5, "ruin")],
        "sight": [((-21, -15), (4, 4), 9)],
        "hero": [("willow", -12, 20.5, 1.55, .5), ("willow", 20, -8, 1.35, 2.0), ("alder", 24, 9, 1.2, 1.2)],
        "woods": [(-39, 6, 10, 10, "alder alder marsh willow"), (-22, 36, 12, 14, "marsh marsh alder willow"), (6, 42, 11, 11, "alder marsh"), (36, 34, 9, 4, "alder willow"), (42, -8, 9, 7, "marsh alder"), (2, -41, 11, 12, "marsh marsh marsh alder"), (30, -32, 10, 6, "alder marsh"), (-24, -40, 8, 5, "marsh alder")],
        "bush": "bramble hydrangea mossrock log", "cover": "sedge sedge iris iris fern caps", "drifts": 80, "drift": "sedge iris tussock", "vines": 14, "stones": 8, "bank": 46},
    "windland": {
        "clear": [(8, 27, 6, "landing"), (16, 6, 6, "build"), (-4, -12, 6, "ruin"), (-22, -14, 5, "ruin")],
        "sight": [((8, 27), (0, 2), 6)],
        "hero": [("swept", 3, 3, 1.7, None), ("swept", -13, 25, 1.35, None), ("swept", 27, 20, 1.4, None)],
        "woods": [(-22, 12, 10, 11, "swept cushion cushion golden"), (23, 27, 9, 10, "cushion golden swept"), (26, -14, 9, 7, "swept cushion golden"), (-8, -30, 10, 8, "cushion swept golden golden"), (-10, 36, 8, 5, "cushion golden"), (10, -24, 9, 5, "swept cushion"), (36, 4, 7, 4, "cushion golden"), (-34, -4, 7, 4, "cushion swept")],
        "bush": "bramble mossrock", "cover": "straw straw straw plume buttercup buttercup", "drifts": 90, "drift": "straw straw buttercup plume", "vines": 12, "stones": 6},
    "caveland": {
        "clear": [(0, 30, 6, "landing"), (26, 16, 7, "build"), (-22, 4, 5, "ruin"), (20, -22, 5, "ruin")],
        "sight": [((0, 34), (0, 0), 6)],
        "hero": [("gnarl", -13, 29, 1.25, .3), ("gnarl", 16, 34, 1.0, 2.2), ("glowcap", -8, 24.5, 1.25, 0), ("glowcap", 9.5, 24, 1.5, 1), ("glowcap", 12, 26.5, .9, 2), ("glowcap", -10.5, 22, .8, 3), ("glowcap", -8.5, -23, 1.3, 1), ("glowcap", 9, -23.5, 1.0, 1)],
        "woods": [(-32, 20, 11, 9, "gnarl alder sapling glowcap"), (30, 30, 10, 8, "gnarl alder glowcap glowcap"), (-28, -26, 11, 9, "gnarl sapling glowcap"), (26, -32, 10, 8, "alder gnarl glowcap"), (38, 2, 9, 6, "gnarl sapling"), (-38, -4, 8, 6, "alder glowcap gnarl"), (-10, 40, 7, 4, "sapling glowcap"), (8, -40, 8, 5, "alder glowcap")],
        "bush": "bramble hydrangea mossrock mossrock log", "cover": "tussock duskbell duskbell fern shroom shroom caps", "drifts": 70, "drift": "tussock tussock duskbell fern", "vines": 26, "stones": 8},
    "coldland": {
        "clear": [(-8, 22, 6, "landing"), (8, 20, 7, "build"), (8, -4, 14, "pond"), (-14, -20, 6, "ruin"), (26, -16, 5, "ruin")],
        "sight": [((-8, 22), (6, -4), 6)],
        "hero": [("tallsnow", -22, 8, 1.35, 0), ("birch", -9.5, 3, 1.2, .6), ("birch", 24, 5, 1.1, 2.0), ("birch", 21, 9, .8, 1.0)],
        "woods": [(-11, -6, 7, 7, "birch snowlet"), (25, 14, 9, 9, "birch birch snowlet"), (-26, 26, 10, 10, "tallsnow snowlet birch"), (4, 38, 10, 7, "snowlet snowlet tallsnow"), (34, -22, 9, 6, "tallsnow snowlet"), (4, -34, 10, 7, "tallsnow snowlet birch"), (-34, -6, 9, 5, "snowlet tallsnow")],
        "bush": "drift drift coldrock snowlog", "cover": "rimegrass rimegrass snowdrop snowdrop frost", "drifts": 70, "drift": "rimegrass snowdrop frost", "vines": 0, "stones": 8},
}
MIDDLE = {"home": (0, 0), "forest": (-365, -110)}


def near_line(x, z, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz)))
    return math.hypot(x - a[0] - dx * t, z - a[1] - dz * t)


class Bed:
    def __init__(self, key, land, r):
        self.key, self.land, self.r, self.plan = key, land, r, PLAN[key]
        self.mid = MIDDLE.get(key, (land.shift.x, land.shift.z))
        self.rows, self.trunks, self.taken = {}, [], []

    def clear(self, x, z, pad):
        x, z = x - self.mid[0], z - self.mid[1]
        return all(math.hypot(x - a, z - b) > d + pad for a, b, d, _ in self.plan["clear"]) and all(near_line(x, z, a, b) > w + pad for a, b, w in self.plan["sight"])

    def put(self, kind, info, size, yaw=None, sink=.05, reach=None):
        r, at = self.r, info["at"]
        warm, light = r.uniform(-.06, .06), r.uniform(.92, 1.06)
        tint = [light * (1 + warm), light, light * (1 - warm)]
        yaw = r.random() * TAU if yaw is None else yaw
        reach = reach or REACH.get(kind, 34) * r.uniform(.8, 1.2)
        self.rows.setdefault(kind, []).append([round(float(q), 3) for q in (at.x, at.y - sink * size, at.z, yaw, size, *tint, reach, *info["tint"])])

    def tree(self, kind, x, z, size, yaw=None, strict=True):
        info = self.land.probe(x, z)
        if info is None:
            return False
        reach = CROWN.get(kind, .8) * size
        rule = {"soft": min(1.5, .55 + reach * .4) if strict else .7, "hard": 3.0, "pad": 1.1, "flat": .84 if strict else .8, "where": lambda i: i["shore"] > 1.8}
        if not self.land.good(info, rule) or strict and not self.clear(x, z, reach * .55):
            return False
        if any((x - a) ** 2 + (z - b) ** 2 < max(2.1, (reach + c) * .78) ** 2 for a, b, c, *_ in self.trunks):
            return False
        if yaw is None and kind == "swept":
            yaw = WIND + self.r.uniform(-.3, .3)
        self.trunks.append((x, z, reach, kind, info))
        self.put(kind, info, size, yaw, .12)
        return True

    def grow(self):
        r = self.r
        for kind, x, z, size, yaw in self.plan["hero"]:
            for k in range(60):
                d = .25 * k ** .8
                a = k * 2.4
                if self.tree(kind, x + self.mid[0] + math.cos(a) * d, z + self.mid[1] + math.sin(a) * d, size, yaw, False):
                    break
            else:
                print("LOST", self.key, kind, x, z)
        for x, z, wide, count, kinds in self.plan["woods"]:
            kinds, got = kinds.split(), 0
            heart = [(x + r.gauss(0, wide * .42), z + r.gauss(0, wide * .42)) for _ in range(max(1, count // 5))]
            for _ in range(count * 40):
                if got >= count:
                    break
                cx, cz = r.choice(heart)
                a, d = r.random() * TAU, wide * .62 * math.sqrt(r.random())
                px, pz = cx + math.cos(a) * d, cz + math.sin(a) * d
                rim = min(1, d / (wide * .62))
                pick = [k for k in kinds if (k in SMALL) == (rim > .72)] or kinds
                kind = r.choice(pick)
                low, high = SIZES.get(kind, (.6, 1.3))
                got += self.tree(kind, px + self.mid[0], pz + self.mid[1], high - (high - low) * (.55 * rim + .45 * r.random()))

    def low(self, kind, x, z, size, rule, gap, yaw=None, pad=0.0, **more):
        info = self.land.probe(x, z)
        if info is None or not self.land.good(info, rule) or not self.clear(x, z, pad):
            return False
        if any((x - a) ** 2 + (z - b) ** 2 < (gap + c) ** 2 for a, b, c in self.taken):
            return False
        self.taken.append((x, z, gap))
        self.put(kind, info, size, yaw, **more)
        return True

    def dress(self):
        r, plan = self.r, self.plan
        bush = plan["bush"].split()
        solid = {"soft": .75, "hard": 2.4, "pad": .7, "flat": .86, "where": lambda i: i["shore"] > 1.2}
        for x, z, reach, kind, _ in list(self.trunks):
            for _ in range(2 if kind in SMALL else 3):
                if r.random() > (.55 if kind in SMALL else .8):
                    continue
                name = r.choice(bush)
                low, high = SIZES[name]
                for _ in range(8):
                    a, d = r.random() * TAU, reach * r.uniform(.55, 1.25) + .9
                    px, pz = x + math.cos(a) * d, z + math.sin(a) * d
                    if all((px - q[0]) ** 2 + (pz - q[1]) ** 2 > 1.9 for q in self.trunks) and self.low(name, px, pz, r.uniform(low, high), solid, 1.15, None, .6):
                        break
        cover = plan["cover"].split()
        soft = {"soft": .22, "pad": -.4, "hard": 1.2, "flat": .82, "where": lambda i: i["shore"] > .8}
        for x, z, reach, kind, _ in list(self.trunks):
            for _ in range(round((3 if kind in SMALL else 6) * (1 + reach * .22))):
                name = r.choice(cover)
                a = r.random() * TAU
                d = r.uniform(.6, 1.6) if name in ("caps", "shroom") else r.uniform(.7, reach * (1.0 if name in ("litter", "fern") else 1.45) + .6)
                self.low(name, x + math.cos(a) * d, z + math.sin(a) * d, r.uniform(.8, 1.35), soft, .32)
        kinds, box = plan["drift"].split(), {"home": 95, "forest": 50}.get(self.key, 48)
        done = 0
        for _ in range(plan["drifts"] * 30):
            if done >= plan["drifts"]:
                break
            x, z = r.uniform(-box, box) + self.mid[0], r.uniform(-box, box) + self.mid[1]
            info = self.land.probe(x, z)
            if info is None or not self.land.good(info, soft) or base.noise_at(x, z, 11) < -.12:
                continue
            done += 1
            name = r.choice(kinds)
            for _ in range(r.randint(6, 13)):
                px, pz = x + r.gauss(0, 1.8), z + r.gauss(0, 1.8)
                self.low(name if r.random() < .8 else r.choice(kinds), px, pz, r.uniform(.95, 1.7), soft, .30)
        rock = "coldrock" if self.key == "coldland" else "mossrock"
        done = 0
        for _ in range(4000):
            if done >= plan["stones"]:
                break
            x, z = r.uniform(-box, box) + self.mid[0], r.uniform(-box, box) + self.mid[1]
            if self.low(rock, x, z, r.uniform(.8, 1.6), solid, 1.3, None, 1.0):
                done += 1
                for _ in range(5):
                    a, d = r.random() * TAU, r.uniform(1.0, 1.7)
                    self.low(r.choice(cover), x + math.cos(a) * d, z + math.sin(a) * d, r.uniform(.8, 1.2), soft, .3)
        if "bank" in plan:
            shore = {"soft": .25, "flat": .7, "wade": True, "pad": .1, "where": lambda i: -.35 < i["local"].y < .6 and i["shore"] < 2.4}
            for a, count in ((.6, 9), (1.5, 8), (2.4, 7), (3.0, 6), (4.9, 8), (5.7, 8)):
                for _ in range(count * 12):
                    if count <= 0:
                        break
                    b, d = a + r.gauss(0, .16), r.uniform(16.4, 18.6)
                    count -= self.low("reed", math.cos(b) * d + self.mid[0], math.sin(b) * d + self.mid[1], r.uniform(.85, 1.35), shore, .34)
            for _ in range(500):
                a, d = r.choice((.9, 2.6, 4.4, 5.5)) + r.gauss(0, .2), r.gauss(12.4, 1.5)
                x, z = math.cos(a) * d, math.sin(a) * d
                if d > 15 or len(self.rows.get("lily", [])) >= 26:
                    continue
                at = Vector((x + self.mid[0], self.land.shift.y + .03, z + self.mid[1]))
                if self.clear(at.x, at.z, 0) or a < 4:
                    if self.land.soft.gap(at) > .3 and all((at.x - p) ** 2 + (at.z - q) ** 2 > (.8 + g) ** 2 for p, q, g in self.taken):
                        self.taken.append((at.x, at.z, .8))
                        self.put("lily", {"at": at, "tint": (.10, .22, .27)}, r.uniform(.85, 1.35), None, 0, 42)

    def drape(self):
        r, want, found = self.r, self.plan["vines"], []
        box = {"home": 100, "forest": 52}.get(self.key, 54)
        for _ in range(want * 900):
            if len(found) >= want:
                break
            x, z = r.uniform(-box, box) + self.mid[0], r.uniform(-box, box) + self.mid[1]
            hit = self.land.ground.under(x, z, self.land.shift.y + self.land.top, 90)
            if not hit or hit[1].y < .8 or not self.clear(x, z, -2) or any((x - a) ** 2 + (z - b) ** 2 < 16 for a, b in found):
                continue
            a = r.random() * TAU
            d, last = 0, hit[0]
            while d < 1.6:
                d += .12
                ahead = self.land.ground.under(x + math.cos(a) * d, z + math.sin(a) * d, last.y + .6, 40)
                if ahead is None or last.y - ahead[0].y > .8:
                    break
                last = ahead[0]
            else:
                continue
            beyond = self.land.ground.under(last.x + math.cos(a) * .6, last.z + math.sin(a) * .6, last.y + .3, 40)
            if beyond is not None and last.y - beyond[0].y < 2.4 or self.land.water and self.land.water.gap(last) < 4:
                continue
            if self.land.hard and self.land.hard.gap(last) < 2.5:
                continue
            found.append((x, z))
            lip = Vector((last.x + math.cos(a) * .10, last.y, last.z + math.sin(a) * .10))
            self.put("vine", {"at": lip, "tint": (.2, .3, .1)}, r.uniform(.75, 1.25), math.atan2(-math.cos(a), -math.sin(a)), 0, 95)


def run():
    out = []
    lands = base.lands()
    for i, key in enumerate(PLAN):
        bed = Bed(key, lands[key], random.Random(90 + i))
        bed.grow()
        bed.dress()
        bed.drape()
        print("BED", key, "trees", len(bed.trunks), {k: len(v) for k, v in bed.rows.items()}, flush=True)
        clear = [[round(a + bed.mid[0], 2), round(b + bed.mid[1], 2), d, use] for a, b, d, use in bed.plan["clear"]]
        out.append({"id": key, "rows": bed.rows, "clear": clear})
    return out
