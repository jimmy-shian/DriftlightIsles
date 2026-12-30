import json
import math
import os
import random
import re
import sys

import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
WANT = sys.argv[sys.argv.index("--") + 1]
MODELS = sys.argv[sys.argv.index("--") + 2]
sys.argv = [sys.argv[0], "--", "D"]
import paintkit as paint_kit
import plants as grove

TRASH = os.path.join(ROOT, "build", "objects", "trash")
os.makedirs(TRASH, exist_ok=True)


def load(folder, name, cut=None):
    path = os.path.join(HERE, "..", folder, name + ".py")
    sys.path.insert(0, os.path.dirname(path))
    text = open(path, encoding="utf-8").read()
    if cut:
        text = cut(text)
    space = {"__name__": name + "_try", "__file__": os.path.abspath(path)}
    exec(compile(text, path, "exec"), space)
    return space


def stretch(source, model):
    size = lambda rows: (max(p[2] for p in rows) - max(0, min(p[2] for p in rows)), (max(p[0] for p in rows) - min(p[0] for p in rows) + max(p[1] for p in rows) - min(p[1] for p in rows)) / 2)
    a, b = size(source), size(model.v)
    return (a[0] / b[0] * .55 + a[1] / b[1] * .45)


def pick(m):
    p = m.translation
    k = int(abs(math.sin(p.x * 12.9898 + p.y * 78.233)) * 43758.5453)
    return k % 4, Matrix.Diagonal((1 + (k % 7 - 3) * .025, 1 + (k % 5 - 2) * .035, 1 + (k % 9 - 4) * .022, 1))


def meadow(placed, share):
    out = []
    for cell, name, m in placed:
        p = m.translation
        rich = noise.noise(Vector((p.x * .10, p.y * .10, 4.2)))
        odd = abs(math.sin(p.x * 31.7 + p.y * 17.3))
        out.append((cell, "bloom" if rich > .02 and odd < share else name, m))
    return out


def scatter(r, spots, room, names, weights, low, high):
    out, taken = [], {}
    for x, y, z, *cell in spots:
        key = (round(x / room), round(y / room))
        if any((key[0] + i, key[1] + j) in taken and (Vector(taken[key[0] + i, key[1] + j]) - Vector((x, y))).length < room for i in (-1, 0, 1) for j in (-1, 0, 1)):
            continue
        taken[key] = (x, y)
        name = r.choices(names, weights)[0]
        out.append((cell[0], name, Matrix.Translation((x, y, z)) @ Matrix.Rotation(r.random() * paint_kit.TAU, 4, "Z") @ Matrix.Scale(r.uniform(low, high), 4)))
    return out


def home():
    kept = {}

    def cut(text):
        text = text.replace("def main():", "def main(hand):", 1).replace("\n\nmain()", "\n", 1)
        text = text.replace("if __name__ == \"__main__\":\n    main()", "")
        a = text.index('    near = {n: lower(source[n]')
        b = text.index("    turf = {}\n")
        text = text[:a] + "    hand['clutter'], hand['source'], hand['space'] = clutter, source, globals()\n" + text[b:]
        c = text.index('    ship("turf", [obj(')
        d = text.index("    cr = random.Random(12)")
        text = text[:c] + "    hand['turf'] = spots\n    return\n" + text[d:]
        text = text.replace("        g[0].extend(v); g[1].extend(c)", "        spots.append((at[0], at[1], min(p[2] for p in v), (math.floor(at[0] / GRASS_CELL), math.floor(at[1] / GRASS_CELL))))\n        g[0].extend(v); g[1].extend(c)", 1)
        return text.replace("    turf = {}\n", "    turf = {}\n    spots = []\n", 1)

    space = load("world_m1", "build_world", cut)
    space["OUT"] = TRASH
    space["ship"] = lambda *a, **k: None
    space["export"] = lambda *a, **k: None
    space["main"](kept)
    clutter, source = kept["clutter"], kept["source"]
    swap = {"oak": "oak", "tree": "oak", "sakura": "sakura", "cherry": "sakura", "fir": "fir", "pine": "fir", "shrub": "shrub", "bush": "shrub", "giant": "giant"}
    near, far, gain = {k: grove.BUILD[k]() for k in set(swap.values())}, {k: grove.FAR[k]() for k in set(swap.values())}, {}
    crowd = [{(k, i): grove.varied(book[k], i) for k in set(swap.values()) for i in range(4)} for book in (grove.BUILD, grove.FAR)]
    for n in {n for n, _ in clutter}:
        k = swap.get(n.split("_")[0])
        if k:
            gain[n] = stretch([tuple(v.co) for v in source[n].vertices], near[k])
            print("GAIN", n, k, round(gain[n], 3), "tris", near[k].tris(), far[k].tris())
    CELL, floor = space["CELL"], space["math"].floor
    cells = {}
    for n, m in clutter:
        cells.setdefault((floor(m.translation.x / CELL), floor(m.translation.y / CELL)), []).append((n, m))
    lower, arrays, unify, NEAR, FAR, obj = (space[k] for k in ("lower", "arrays", "unify", "NEAR", "FAR", "obj"))
    plain_near, plain_far = {}, {}
    for n in {n for n, _ in clutter if n not in gain}:
        kind = n.split("_")[0]
        me = lower(source[n], kind, NEAR[kind])
        detail = lower(source[n], "stone", 240) if kind == "stone" else me
        _, plain_near[n] = unify.model(source[n], detail, kind, arrays, lower)
        plain_far[n] = arrays(lower(me, "stone", FAR[kind]))
    count = {}
    for lod, plain, table, title, kind in (("near", plain_near, crowd[0], "clutter_near", "zone_morph"), ("far", plain_far, crowd[1], "clutter_far", "zone_plain")):
        ready = []
        for i, key in enumerate(sorted(cells)):
            rocks = [(plain[n], m) for n, m in cells[key] if n in plain]
            green = [table[swap[n.split("_")[0]], pick(m)[0]].rows(m @ pick(m)[1] @ Matrix.Scale(gain[n], 4)) for n, m in cells[key] if n in gain]
            pieces = []
            if rocks:
                me = unify.bake(f"{lod}_{i}", rocks, space["bake"]) if lod == "near" else space["bake"](f"{lod}_{i}", rocks)[0]
                o = obj(f"{lod}_{i}", me)
                bpy.context.scene.collection.objects.link(o)
                me.materials.append(bpy.data.materials.get(kind) or bpy.data.materials.new(kind))
                pieces.append(o)
            if green:
                pieces.append(paint_kit.build(f"{lod}_{i}_g", green))
            for q in bpy.context.selected_objects:
                q.select_set(False)
            for o in pieces:
                o.select_set(True)
                o.data.color_attributes.active_color = o.data.color_attributes["Col"]
            bpy.context.view_layer.objects.active = pieces[0]
            if len(pieces) > 1:
                bpy.ops.object.join()
            o = pieces[0]
            o.name = o.data.name = f"{lod}_{i}"
            ready.append(o)
        count[title] = sum(len(p.vertices) - 2 for o in ready for p in o.data.polygons)
        paint_kit.ship(title, ready, os.path.join(MODELS, "world_m1"))
    r = random.Random(77)
    spots = kept["turf"]
    blades = {k: grove.BUILD[k]() for k in ("grass_a", "grass_b", "grass_c", "tuft", "bloom")}
    placed = scatter(r, spots, .95, ["grass_a", "grass_b", "grass_c", "tuft"], [.36, .30, .28, .06], .85, 1.4)
    placed = meadow(placed, .55)
    tiles = {}
    for cell, name, m in placed:
        tiles.setdefault(cell, []).append(blades[name].rows(m))
    ready = [paint_kit.build(f"turf_{i}", tiles[k]) for i, k in enumerate(tiles)]
    count["turf"] = sum(len(p.vertices) - 2 for o in ready for p in o.data.polygons)
    paint_kit.ship("turf", ready, os.path.join(MODELS, "world_m1"))
    print("HOME", len(clutter), "turf spots", len(spots), "used", len(placed), count)


def isles():
    def cut(text):
        text = re.sub(r"\n\nmain\(\)\s*$", "\n", text)
        return text

    space = load("islands", "build_islands", cut)
    space["OUT"] = TRASH
    Soup, Isle = space["Soup"], space["Isle"]
    merge = Soup.merge
    here = {"isle": None}
    table = {"wetland": {"tree": "willow", "shrub": "shrub", "tuft": "tuft_b"}, "windland": {"tree": "windtree", "shrub": "shrub", "tuft": "tuft"}, "caveland": {"tree": "windtree", "shrub": "shrub", "tuft": "tuft_b"}, "coldland": {"fir": "snowfir", "shrub": "snowbush", "tuft": "tuft_snow"}}
    for name, tag in (("fir", "fir"), ("tree", "tree"), ("willow", "tree"), ("shrub", "shrub"), ("tuft", "tuft"), ("reeds", "reeds")):
        make = space[name]

        def tagged(*a, make=make, tag=tag, **k):
            soup = make(*a, **k)
            soup.tag = tag
            return soup
        space[name] = tagged

    def listen(self, other, m=None):
        tag = getattr(other, "tag", None)
        if tag and m is not None and hasattr(self, "log"):
            self.log.append((tag, other, m))
            return self
        return merge(self, other, m)

    Soup.merge = listen
    start = Isle.__init__

    def begin(self, *a, **k):
        start(self, *a, **k)
        self.green.log = []

    Isle.__init__ = begin
    grass = Isle.grass

    def sow(self, count, models, lo, hi, where):
        self.sown = []
        for _ in range(count):
            a, d = self.rnd.random() * paint_kit.TAU, space["math"].sqrt(self.rnd.random())
            x, y = space["math"].cos(a) * d * self.radius * 1.15, space["math"].sin(a) * d * self.radius * 1.15
            if space["math"].hypot(x, y) > self.rim(space["math"].atan2(y, x)) - 1.0 or not where(x, y):
                continue
            self.sown.append((x, y, self.height(x, y) - .02, (space["math"].floor(x / 24), space["math"].floor(y / 24))))
            self.rnd.choice(models), self.rnd.random(), self.rnd.uniform(lo, hi)

    Isle.grass = sow
    out = os.path.join(MODELS, "islands")
    book = json.load(open(os.path.join(ROOT, "game", "assets", "models", "islands", "isles.json"), encoding="utf-8"))

    def finish(self, extra):
        swap = table[self.key]
        near = {k: grove.BUILD[k]() for k in set(swap.values()) | {"cattail"}}
        parts, kinds = [], {}
        for tag, soup, m in self.green.log:
            name = "cattail" if tag == "reeds" else swap[tag]
            k = 1.0 if tag == "reeds" else stretch(soup.v, near[name])
            if (name, pick(m)[0]) not in kinds:
                kinds[name, pick(m)[0]] = near[name] if tag == "reeds" else grove.varied(grove.BUILD[name], pick(m)[0])
            parts.append(kinds[name, pick(m)[0]].rows(m @ pick(m)[1] @ Matrix.Scale(k, 4)))
        space["OUT"] = out
        objects = [paint_kit.build(self.key + "_plants", parts)]
        old = self.green
        if old.f:
            me = bpy.data.meshes.new(self.key + "_green")
            me.from_pydata(old.v, [], old.f)
            data = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
            for lp in me.loops:
                data[lp.index].color = (*old.c[lp.vertex_index], 1)
            me.shade_smooth()
            me.materials.append(bpy.data.materials.get("zone_plain") or bpy.data.materials.new("zone_plain"))
            o = bpy.data.objects.new(self.key + "_green", me)
            bpy.context.scene.collection.objects.link(o)
            me.color_attributes.active_color = me.color_attributes["Col"]
            objects.append(o)
        paint_kit.ship(self.key + "_green", objects, out)
        r = random.Random(self.seed * 5)
        clumps = [swap["tuft"]] + (["grass_b"] if self.key in ("wetland", "windland") else [])
        blades = {k: grove.BUILD[k]() for k in [*clumps, "bloom"]}
        placed = scatter(r, self.sown, 1.4 if self.key == "wetland" else 1.85 if self.key == "caveland" else 1.85, clumps, [.85, .15][:len(clumps)], .9, 1.5)
        placed = meadow(placed, 0 if self.key == "coldland" else .30)
        tiles = {}
        for cell, name, m in placed:
            tiles.setdefault(cell, []).append(blades[name].rows(m))
        row = next(q for q in book["isles"] if q["id"] == self.key)
        old_count = row["turf"]
        for i, key in enumerate(sorted(tiles)):
            paint_kit.ship(f"{self.key}_turf_{i}", [paint_kit.build(f"{self.key}_turf_{i}", tiles[key])], out)
        row["turf"] = len(tiles)
        print("ISLAND", self.key, "plants", len(parts), sum(len(p.vertices) - 2 for p in objects[0].data.polygons), "sown", len(self.sown), "clumps", len(placed), sum(blades[n].tris() for _, n, _ in placed), "files", old_count, len(tiles))
        return row

    Isle.finish = finish
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for make in ("wetland", "windland", "caveland", "coldland"):
        space[make]()
    with open(os.path.join(out, "isles.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(book, fh, indent=1)


{"home": home, "isles": isles}[WANT]()
