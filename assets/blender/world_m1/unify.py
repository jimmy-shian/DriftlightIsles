from build_zone import *
from mathutils.kdtree import KDTree
import numpy as np

CONES = ("fir", "pine")
BLOBS = {"cherry": 3, "tree": 3, "giant": 3, "oak": 3, "sakura": 3, "bush": 2, "shrub": 2}


class Hull:
    def __init__(self, v, f, n):
        self.v, self.f, self.n = [Vector(p) for p in v], [tuple(q) for q in f], [Vector(p) for p in n]
        self.tree = BVHTree.FromPolygons(self.v, self.f)

    def normal(self, at, i):
        w = poly_3d_calc([self.v[k] for k in self.f[i]], at)
        return sum((self.n[k] * q for k, q in zip(self.f[i], w)), Vector((0, 0, 0))).normalized()

    def reach(self, p):
        p = Vector(p)
        at, _, i, gap = self.tree.find_nearest(p)
        n = self.normal(at, i)
        push = (at - p).dot(n)
        best = None
        for s in (1, -1):
            hit, _, _, d = self.tree.ray_cast(p, n * s)
            if hit is not None and d < gap * 2.5 + .05 and (best is None or d < abs(best)):
                best = d * s
        return n, push if best is None else best, i


def smooth_normals(v, f):
    n = np.zeros((len(v), 3))
    v = np.array(v, dtype=float)
    for q in f:
        a = v[list(q)]
        k = np.cross(a[1] - a[0], a[2] - a[0]) if len(q) == 3 else np.cross(a[2] - a[0], a[3] - a[1])
        for i in q:
            n[i] += k
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def split(me, kind):
    cols = averaged(me)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.index_update()
    crown = [False] * len(me.vertices)
    for part in components(bm):
        mean = sum((cols[v.index] for v in part), Vector((0, 0, 0))) / len(part)
        wood = mean.x > mean.y and mean.x < .30
        for v in part:
            crown[v.index] = not wood
    bm.free()
    return crown, cols


def cone(points, tint):
    z0, z1 = min(p.z for p in points), max(p.z for p in points)
    axis = Vector((0, 0))
    rim = max((p.xy - axis).length for p in points) * .92
    z0 += .12 * (z1 - z0) * .5
    n = 12
    v, f, t = [], [], []
    rows = [(.84, 0), (1, .055), (.94, .19), (.69, .51), (.39, .86), (.24, .964), (.11, .993)]
    for k, h in rows:
        for i in range(n):
            a = TAU * i / n
            v.append((math.cos(a) * rim * k, math.sin(a) * rim * k, z0 + (z1 - z0) * h))
            t.append(h)
    for j in range(len(rows) - 1):
        for i in range(n):
            m = (i + 1) % n
            f += [(j * n + i, j * n + m, (j + 1) * n + m), (j * n + i, (j + 1) * n + m, (j + 1) * n + i)]
    v.append((0, 0, z1))
    t.append(1)
    f += [((len(rows) - 1) * n + i, (len(rows) - 1) * n + (i + 1) % n, len(v) - 1) for i in range(n)]
    normals = smooth_normals(v, f)
    b = len(v)
    for i in range(n):
        v.append(v[i])
        t.append(0)
    v.append((0, 0, z0 + .15))
    t.append(0)
    f += [(b + (i + 1) % n, b + i, b + n) for i in range(n)]
    normals = np.concatenate([normals, np.tile((0, 0, -1.0), (n + 1, 1))])
    return Hull(v, f, normals), [tint * (.80 + .34 * k) for k in t]


def blob(me, crown, points, tint, level):
    faces = [tuple(p.vertices) for p in me.polygons if all(crown[i] for i in p.vertices)]
    tree = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], faces)
    low = Vector([min(p[k] for p in points) for k in range(3)])
    high = Vector([max(p[k] for p in points) for k in range(3)])
    c, half = (low + high) / 2, (high - low) / 2
    c.z += half.z * .10
    half = Vector((half.x * .97, half.y * .97, half.z * 1.18))
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1)
    bm.verts.index_update()
    ds = [v.co.normalized() for v in bm.verts]
    near = [[e.other_vert(v).index for e in v.link_edges] for v in bm.verts]
    f = [tuple(v.index for v in q.verts) for q in bm.faces]
    bm.free()
    rays = [Vector((d.x * half.x, d.y * half.y, d.z * half.z)) for d in ds]
    size = []
    for r in rays:
        hit, _, _, _ = tree.ray_cast(c + r * 3, -r, r.length * 3)
        size.append((hit - c).length / r.length if hit is not None else .7)
    for _ in range(6 if level == 4 else 3 if level > 2 else 1):
        size = [size[i] * .4 + .6 * sum(size[k] for k in near[i]) / len(near[i]) for i in range(len(size))]
    size = [k * .78 + .96 * .22 if level == 4 else k * .45 + .95 * .55 for k in size]
    v = [c + r * k for r, k in zip(rays, size)]
    round_n = np.array([Vector((d.x / half.x, d.y / half.y, d.z / half.z)).normalized() for d in ds])
    n = smooth_normals(v, f) * .4 + round_n * .6
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return Hull(v, f, n), [tint * (.86 + .22 * max(0, min(1, (p.z - low.z) / max(.01, high.z - low.z)))) for p in v]


def wood_mesh(me, crown):
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.index_update()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if crown[v.index]], context="VERTS")
    out = bpy.data.meshes.new(me.name + "_wood")
    bm.to_mesh(out)
    bm.free()
    return out


def join(rows):
    vs, ns, ts, cs, b = [], [], [], [], 0
    for v, n, t, c in rows:
        vs.append(v); ns.append(n); ts.append(t + b); cs.append(c)
        b += len(v)
    return tuple(np.concatenate(k) for k in (vs, ns, ts, cs))


def model(source, near, kind, arrays, lower):
    base = arrays(near)
    v, n, t, c = base
    if kind == "stone":
        n = smooth_normals(v, t)
        base = v, n, t, c
    if kind not in CONES and kind not in BLOBS:
        return None, base + (n.copy(), np.zeros(len(v)), c.copy())
    crown, cols = split(source, kind)
    points = [p.co.copy() for p, k in zip(source.vertices, crown) if k]
    leaf = sorted((k for k, q in zip(cols, crown) if q), key=lambda k: k.x + k.y + k.z)
    leaf = leaf[len(leaf) // 2:]
    tint = sum(leaf, Vector((0, 0, 0))) / len(leaf)
    hull, paint = cone(points, tint) if kind in CONES else blob(source, crown, points, tint, BLOBS[kind])
    rows = [(np.array(hull.v), np.array(hull.n), np.array(hull.f, dtype=np.int64), np.array(paint))]
    if not all(crown):
        wood = wood_mesh(source, crown)
        rows.append(arrays(lower(wood, "stone", 260 if kind == "giant" else 36 if kind in BLOBS else 14)))
    if kind in ("tree", "cherry", "oak", "sakura"):
        close, colors = blob(source, crown, points, tint, 4)
        detail = [(np.array(close.v), np.array(close.n), np.array(close.f), np.array(colors))]
        if not all(crown):
            detail.append(arrays(wood))
        v, n, t, c = join(detail)
        base = v, n, t, c
    kd = KDTree(len(source.vertices))
    for i, p in enumerate(source.vertices):
        kd.insert(p.co, i)
    kd.balance()
    un, push, uc = n.copy(), np.zeros(len(v)), c.copy()
    for i, p in enumerate(v):
        if crown[kd.find(p)[1]]:
            k, d, face = hull.reach(p)
            w = poly_3d_calc([hull.v[q] for q in hull.f[face]], Vector(p) + k * d)
            un[i], push[i] = k, d
            uc[i] = sum((paint[q] * max(0, min(1, e)) for q, e in zip(hull.f[face], w)), Vector((0, 0, 0))) / max(1e-6, sum(max(0, min(1, e)) for e in w))
    return join(rows), base + (un, push, uc)


def layers(me, table):
    at = np.empty(len(me.loops), dtype=np.int64)
    me.loops.foreach_get("vertex_index", at)
    for name, u, w in table:
        uv = np.stack([np.asarray(u, dtype=float), 1 - np.asarray(w, dtype=float)], axis=1)[at]
        me.uv_layers.new(name=name).data.foreach_set("uv", uv.astype(np.float32).ravel())


def packed(normals):
    q = np.array([octant(Vector(n)) for n in normals])
    return q[:, 0], q[:, 1]


def bake(name, parts, plain):
    me, normal = plain(name, [(p[:4], m) for p, m in parts])
    un, push, uc = [], [], []
    for p, m in parts:
        a = np.array(m)[:3, :3]
        k = p[4] @ np.linalg.inv(a)
        un.append(k / np.maximum(np.linalg.norm(k, axis=1, keepdims=True), 1e-9))
        push.append(p[5] * abs(np.linalg.det(a)) ** (1 / 3))
        uc.append(p[6])
    un, push, uc = (np.concatenate(k) for k in (un, push, uc))
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    layers(me, [("ink", *packed(normal)), ("uni", *packed(un)), ("ext", push, uc[:, 0]), ("tint", uc[:, 1], uc[:, 2])])
    return me
