import glob
import json
import math
import os
import struct

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.abspath(os.path.join(HERE, "..", "..", "..", "game", "assets", "models"))
KIND = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}
SIZE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


class Glb:
    def __init__(self, path):
        self.path = path
        self.data = bytearray(open(path, "rb").read())
        n = struct.unpack("<I", self.data[12:16])[0]
        self.meta = json.loads(self.data[20:20 + n])
        self.base = 20 + n + 8

    def read(self, i):
        a = self.meta["accessors"][i]
        view = self.meta["bufferViews"][a["bufferView"]]
        assert "byteStride" not in view or view["byteStride"] == SIZE[a["type"]] * KIND[a["componentType"]]().nbytes
        at = self.base + view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(self.data, KIND[a["componentType"]], a["count"] * SIZE[a["type"]], at).reshape(a["count"], -1)

    def parts(self):
        for node in self.meta["nodes"]:
            if "mesh" in node:
                shift = np.array(node.get("translation", (0, 0, 0)), dtype=float)
                for q in self.meta["meshes"][node["mesh"]]["primitives"]:
                    a = q["attributes"]
                    yield self.read(a["POSITION"]) + shift, self.read(q["indices"]).ravel().astype(np.int64), self.read(a["COLOR_0"])

    def save(self):
        with open(self.path, "wb") as fh:
            fh.write(self.data)


def groups(v, t):
    _, weld = np.unique(np.round(v, 3), axis=0, return_inverse=True)
    weld = weld.ravel()
    root = np.arange(weld.max() + 1)
    e = weld[t.reshape(-1, 3)]
    pairs = np.concatenate([e[:, :2], e[:, 1:]])
    while True:
        low = np.minimum(root[pairs[:, 0]], root[pairs[:, 1]])
        before = root.copy()
        np.minimum.at(root, pairs[:, 0], low)
        np.minimum.at(root, pairs[:, 1], low)
        root = root[root]
        if np.array_equal(root, before):
            break
    label = root[weld]
    order = np.argsort(label, kind="stable")
    cut = np.flatnonzero(np.diff(label[order])) + 1
    return np.split(order, cut)


def ground(*paths):
    v, f, b = [], [], 0
    for path in paths:
        for p, t, _ in Glb(path).parts():
            v += [Vector(q) for q in p.tolist()]
            f += (t.reshape(-1, 3) + b).tolist()
            b = len(v)
    return BVHTree.FromPolygons(v, f)


def base_under(tree, p):
    hit = tree.ray_cast(Vector((p[0], p[1] + .3, p[2])), Vector((0, -1, 0)), 40)[0]
    return hit.y if hit else None


def plants(path, tree, spots):
    g = Glb(path)
    moved = 0
    for v, t, c in g.parts():
        alpha = np.full(len(v), 65535.0)
        rgb = c[:, :3] / 65535.0
        for ids in groups(v, t):
            p, tint = v[ids], rgb[ids].mean(axis=0)
            low, high = p.min(axis=0), p.max(axis=0)
            mid = (low + high) / 2
            y = base_under(tree, mid)
            if y is None:
                continue
            gray = tint.max() - tint.min() < .10 * max(tint.max(), .2)
            green, pink = tint[1] > tint[0] * 1.02, tint[0] > .45 and tint[0] > tint[1] * 1.12
            wood = tint[0] > tint[1] and tint[0] < .32
            if gray and high[1] - y < 3.5 or not (green or pink or wood):
                continue
            h = np.maximum(0, p[:, 1] - y)
            loose = np.minimum(1, h / 7.5) ** 1.25
            if high[1] - y < 2.4 and not wood:
                loose = np.minimum(.4, h * .16)
            alpha[ids] = 65535 * (1 - loose)
            moved += 1
            size = max(high[0] - low[0], high[2] - low[2])
            if spots is not None and (green or pink) and mid[1] - y > 1.9 and size > 1.0:
                taper = p[p[:, 1] > low[1] + .75 * (high[1] - low[1])]
                cone = np.ptp(taper[:, 0]) < .45 * size
                if not cone:
                    spots.append((mid[0], mid[1], mid[2], size / 2, y, bool(pink)))
        c[:, 3] = alpha.astype(np.uint16)
    g.save()
    return moved


def grass(path):
    g = Glb(path)
    for v, t, c in g.parts():
        alpha = np.full(len(v), 65535.0)
        for ids in groups(v, t):
            y = v[ids, 1]
            alpha[ids] = 65535 * (1 - np.clip((y - y.min()) * .9, 0, .5))
        c[:, 3] = alpha.astype(np.uint16)
    g.save()


def thin(spots, shift):
    kept = []
    for s in sorted(spots, key=lambda q: -q[3]):
        p = [s[0] + shift[0], s[1] + shift[1], s[2] + shift[2], s[3], s[4] + shift[1], s[5]]
        if all(math.hypot(p[0] - k[0], p[2] - k[2]) > 2.6 for k in kept):
            kept.append([round(q, 2) if not isinstance(q, bool) else q for q in map(lambda e: e if isinstance(e, bool) else float(e), p)])
    return kept


if __name__ == "__main__":
    home = os.path.join(MODELS, "world_m1")
    out = []
    tree = ground(os.path.join(home, "home_ground.glb"), os.path.join(home, "isle_ground.glb"))
    spots = []
    print("WIND clutter_near", plants(os.path.join(home, "clutter_near.glb"), tree, spots))
    print("WIND clutter_far", plants(os.path.join(home, "clutter_far.glb"), tree, None))
    grass(os.path.join(home, "turf.glb"))
    out += thin(spots, (0, 0, 0))
    isles = os.path.join(MODELS, "islands")
    for row in json.load(open(os.path.join(isles, "isles.json"), encoding="utf-8"))["isles"]:
        key, spots = row["id"], []
        tree = ground(os.path.join(isles, key + "_ground.glb"))
        for name in ("green", "far_green"):
            path = os.path.join(isles, f"{key}_{name}.glb")
            if os.path.exists(path):
                print("WIND", key, name, plants(path, tree, spots if name == "green" else None))
        for path in sorted(glob.glob(os.path.join(isles, key + "_turf_*.glb"))):
            grass(path)
        found = [] if key == "coldland" else thin(spots, row["center"])
        print("WIND", key, "leaf spots", len(found))
        out += found
    os.makedirs(os.path.join(MODELS, "motion"), exist_ok=True)
    with open(os.path.join(MODELS, "motion", "leaf_spots.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump({"spots": out}, fh)
    print("WIND leaf spots", len(out))
