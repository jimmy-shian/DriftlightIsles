import json
import math
import os
import struct
import sys
import zlib

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(HERE, "..", "..", "..", "game", "assets", "models", "creatures"))
BODY, HEAD, FL, FR, BL, BR, TAIL, WL, WR, EAR, EYE, GLOW, BEAD, ML, MR, MARK = range(16)
TAU = math.tau
book = {}


def lin(h):
    h = h.lstrip("#")
    return np.array([(lambda c: c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4)(int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)])


def step(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def rounded(path, steps=3):
    if len(path) < 3:
        return path
    full = [(Vector(p), q) for p, q in path]
    out = []
    for i in range(len(full) - 1):
        a, b, c, d = full[max(0, i - 1)], full[i], full[i + 1], full[min(len(full) - 1, i + 2)]
        for k in range(steps):
            t = k / steps
            w = (-.5 * t + t * t - .5 * t ** 3, 1 - 2.5 * t * t + 1.5 * t ** 3, .5 * t + 2 * t * t - 1.5 * t ** 3, -.5 * t * t + .5 * t ** 3)
            out.append((sum((q[0] * k2 for q, k2 in zip((a, b, c, d), w)), Vector()), max(.001, sum(q[1] * k2 for q, k2 in zip((a, b, c, d), w)))))
    return out + [full[-1]]


def write_png(path, rgb):
    h, w, _ = rgb.shape
    raw = b"".join(b"\0" + rgb[y].tobytes() for y in range(h))
    chunk = lambda tag, data: struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    with open(path, "wb") as fh:
        fh.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


class Creature:
    def __init__(self, name, budget, voxel, smooth):
        self.name, self.budget, self.voxel, self.smooth = name, budget, voxel, smooth
        self.blobs, self.extra, self.pivot, self.marks, self.sight = [], [], {}, [], []

    def ball(self, at, size, part=BODY, tilt=0.0):
        size = size if isinstance(size, tuple) else (size,) * 3
        self.blobs.append((Matrix.Translation(at) @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Diagonal((*size, 1)), part))

    def tube(self, path, part=BODY):
        for (p, a), (q, b) in zip(path, path[1:]):
            p, q = Vector(p), Vector(q)
            n = max(1, int((q - p).length / (min(a, b) * .45)))
            for k in range(n + 1):
                t = k / n
                self.ball(p.lerp(q, t), a + (b - a) * t, part)

    def both(self, call):
        for s in (1, -1):
            call(s)

    def piece(self, v, f, color, part, weight=1.0):
        self.extra.append((v, f, color, part, weight))

    def orb(self, at, size, color, part, level=2, tilt=0.0):
        size = size if isinstance(size, tuple) else (size,) * 3
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=max(level, 2), radius=1)
        m = Matrix.Translation(at) @ Matrix.Rotation(tilt, 4, "X") @ Matrix.Diagonal((*size, 1))
        bm.verts.index_update()
        v, f = [tuple(m @ p.co) for p in bm.verts], [tuple(p.index for p in q.verts) for q in bm.faces]
        bm.free()
        self.piece(v, f, color, part)

    def pipe(self, path, color, part, n=6, weight=1.0):
        v, f = [], []
        n = max(n, 8)
        path = rounded(path)
        for end, near in ((0, 1), (-1, -2)):
            tip, r = Vector(path[end][0]), path[end][1]
            way = (tip - Vector(path[near][0])).normalized()
            extra = [(tip + way * r * .45, r * .82), (tip + way * r * .75, r * .42)]
            path = [*reversed(extra), *path] if end == 0 else [*path, *extra]
        for j, (p, r) in enumerate(path):
            a, b = Vector(path[max(0, j - 1)][0]), Vector(path[min(len(path) - 1, j + 1)][0])
            d = (b - a).normalized()
            if j == 0:
                u = d.cross(Vector((.31, .17, .93)) if abs(d.z) < .9 else Vector((1, 0, 0)))
            u = (u - d * u.dot(d)).normalized()
            w = d.cross(u)
            v += [tuple(Vector(p) + (u * math.cos(TAU * i / n) + w * math.sin(TAU * i / n)) * r) for i in range(n)]
        for j in range(len(path) - 1):
            f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
        f += [tuple(reversed(range(n))), tuple(range(len(v) - n, len(v)))]
        self.piece(v, f, color, part, weight)

    def dome(self, at, out, r, deep, color, part, n=10):
        out = Vector(out).normalized()
        u = out.cross(Vector((0, 0, 1)) if abs(out.z) < .9 else Vector((0, 1, 0))).normalized()
        w = out.cross(u)
        v = [tuple(Vector(at) + out * deep)]
        for wide, high in ((.62, .78), (1.0, 0)):
            v += [tuple(Vector(at) + (u * math.cos(TAU * i / n) + w * math.sin(TAU * i / n)) * r * wide + out * deep * high) for i in range(n)]
        f = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
        f += [(1 + i, 1 + n + i, 1 + n + (i + 1) % n, 1 + (i + 1) % n) for i in range(n)]
        self.piece(v, f, color, part)

    def eyes(self, x, y, z, r, glow, out=.45):
        self.pivot[EYE] = Vector((0, y, z))
        for s in (1, -1):
            self.sight.append((Vector((s * x, y, z)), Vector((s * out, math.sqrt(1 - out * out), .04)), r, lin(glow)))

    def see(self, tree=None):
        for at, way, r, glow in self.sight:
            hit = tree.ray_cast(at + way * .3, -way)[0] if tree else None
            self.dome((hit or at) - way * r * .1, way, r, r * .42, glow, EYE)

    def skin(self):
        bm = bmesh.new()
        for m, _ in self.blobs:
            bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1, matrix=m)
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        r = o.modifiers.new("r", "REMESH")
        r.mode, r.voxel_size = "VOXEL", self.voxel
        s = o.modifiers.new("s", "CORRECTIVE_SMOOTH")
        s.iterations, s.smooth_type, s.use_only_smooth, s.factor = self.smooth, "SIMPLE", True, .5
        dg = bpy.context.evaluated_depsgraph_get()
        full = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
        o.modifiers.clear()
        o.data = full
        d = o.modifiers.new("d", "DECIMATE")
        full.calc_loop_triangles()
        d.ratio = min(1, self.budget / max(1, len(full.loop_triangles)))
        d.use_collapse_triangulate = True
        dg = bpy.context.evaluated_depsgraph_get()
        low = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg)
        bpy.data.objects.remove(o)
        return low

    def weigh(self, p, wing_span):
        best, part = 1e9, BODY
        for m, k in self.inverse:
            d = (m @ p).length
            if d < best:
                best, part = d, k
        if part in (FL, FR, BL, BR):
            top = self.pivot[part].z
            return part, step(top + .02 * top, top * .55, p.z)
        if part in (WL, WR):
            return part, min(1, max(0, (abs(p.x) - abs(self.pivot[part].x)) / wing_span))
        if part in (HEAD, TAIL, EAR):
            return part, step(0, self.reach.get(part, .1), (p - self.pivot[part]).length)
        return BODY, 0

    def shade(self, v, f):
        tree = BVHTree.FromPolygons(v, f)
        me = bpy.data.meshes.new("ao")
        me.from_pydata(v, [], f)
        rays = []
        for k in range(40):
            z = 1 - (k + .5) / 40
            a = k * 2.399963
            rays.append(Vector((math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)))
        reach = max(p[2] for p in v) * .32
        out = []
        for p in me.vertices:
            turn = p.normal.to_track_quat("Z", "Y")
            hits = 0
            for ray in rays:
                hit = tree.ray_cast(p.co + p.normal * .006, turn @ ray, reach)
                hits += 1 - hit[3] / reach if hit[0] else 0
            out.append(1 - hits / len(rays))
        return np.array(out), np.array([tuple(p.normal) for p in me.vertices])

    def parts_near(self, points):
        rows = np.array([[list(q) for q in m] for m, _ in self.inverse])
        kinds = np.array([k for _, k in self.inverse])
        first, second, gap = [], [], []
        for k in range(0, len(points), 4096):
            p = np.c_[points[k:k + 4096], np.ones(len(points[k:k + 4096]))]
            d = np.linalg.norm(np.einsum("bij,nj->nbi", rows, p)[:, :, :3], axis=2)
            i = d.argmin(1)
            one = kinds[i]
            other = np.where(kinds[None] == one[:, None], 1e9, d)
            j = other.argmin(1)
            first.append(one)
            second.append(kinds[j])
            gap.append(other[np.arange(len(p)), j] - d[np.arange(len(p)), i])
        return np.concatenate(first), np.concatenate(second), np.concatenate(gap)

    def coat(self, me, paint, owners, tints, dark, normals, size):
        uv = np.array([tuple(q.uv) for q in me.uv_layers["coat"].data]) * size
        points = np.array([tuple(p.co) for p in me.vertices])
        spots, at, facing, soft, owner = [], [], [], [], []
        for poly in me.polygons:
            loops = list(poly.loop_indices)
            for k in range(1, len(loops) - 1):
                tri = [loops[0], loops[k], loops[k + 1]]
                q = uv[tri]
                low, high = np.maximum(np.floor(q.min(0) - 1), 0).astype(int), np.minimum(np.ceil(q.max(0) + 1), size - 1).astype(int)
                det = (q[1, 1] - q[2, 1]) * (q[0, 0] - q[2, 0]) + (q[2, 0] - q[1, 0]) * (q[0, 1] - q[2, 1])
                if abs(det) < 1e-9:
                    continue
                y, x = np.mgrid[low[1]:high[1] + 1, low[0]:high[0] + 1]
                cx, cy = x + .5 - q[2, 0], y + .5 - q[2, 1]
                a = ((q[1, 1] - q[2, 1]) * cx + (q[2, 0] - q[1, 0]) * cy) / det
                b = ((q[2, 1] - q[0, 1]) * cx + (q[0, 0] - q[2, 0]) * cy) / det
                w = np.stack([a, b, 1 - a - b], -1)
                edge = np.array([np.linalg.norm(q[1] - q[2]), np.linalg.norm(q[2] - q[0]), np.linalg.norm(q[0] - q[1])])
                keep = (w > -.55 * edge / abs(det)).all(-1)
                w = w[keep]
                ids = [me.loops[t].vertex_index for t in tri]
                spots.append(np.stack([y[keep], x[keep]], -1))
                at.append(w @ points[ids])
                facing.append(w @ normals[ids])
                soft.append(w @ dark[ids])
                owner.append(np.full(len(w), owners[poly.index]))
        spots, at, facing, soft, owner = (np.concatenate(q) for q in (spots, at, facing, soft, owner))
        facing /= np.maximum(np.linalg.norm(facing, axis=1, keepdims=True), 1e-9)
        color = np.zeros((len(at), 3))
        skin = np.flatnonzero(owner < 0)
        if len(skin):
            one, two, gap = self.parts_near(at[skin])
            for i, k1, k2, g in zip(skin, one, two, gap):
                p, n = Vector(at[i]), Vector(facing[i])
                c = paint(p, n, k1)
                if g < .22:
                    c = mix(paint(p, n, k2), c, .5 + .5 * step(0, .22, g))
                color[i] = c
        for i in np.flatnonzero(owner >= 0):
            tint = tints[owner[i]]
            color[i] = tint(Vector(at[i])) if callable(tint) else tint
        flow = np.sin(at[:, 0] * 23 + np.sin(at[:, 1] * 17)) * np.sin(at[:, 1] * 19 + at[:, 2] * 11) * np.sin(at[:, 2] * 21 + at[:, 0] * 7)
        color *= (1 + flow * .035)[:, None]
        color *= 1 - (1 - np.array([.62, .50, .52])) * (np.clip(1 - soft, 0, 1) ** 1.2)[:, None]
        color = np.where(color <= .0031308, color * 12.92, 1.055 * np.maximum(color, 1e-6) ** (1 / 2.4) - .055)
        page, seen = np.zeros((size, size, 3)), np.zeros((size, size))
        np.add.at(page, (spots[:, 0], spots[:, 1]), color)
        np.add.at(seen, (spots[:, 0], spots[:, 1]), 1)
        page /= np.maximum(seen, 1)[:, :, None]
        filled = seen > 0
        for _ in range(12):
            total, count = np.zeros_like(page), np.zeros((size, size))
            for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                near = np.roll(filled, (dy, dx), (0, 1))
                total += np.roll(page, (dy, dx), (0, 1)) * near[:, :, None]
                count += near
            grow = ~filled & (count > 0)
            page[grow] = total[grow] / count[grow][:, None]
            filled |= grow
        page[~filled] = color.mean(0)
        write_png(os.path.join(OUT, self.name + "_coat.png"), (np.clip(page[::-1], 0, 1) * 255 + .5).astype(np.uint8))

    def save(self, paint, info, reach=None, wing_span=1.0, size=512):
        self.reach = reach or {}
        self.inverse = [(m.inverted(), k) for m, k in self.blobs]
        v, f, c, rig, owners, tints = [], [], [], [], [], []
        if self.blobs:
            me = self.skin()
            v += [tuple(p.co) for p in me.vertices]
            f += [tuple(p.vertices) for p in me.polygons]
            owners += [-1] * len(f)
            for p in me.vertices:
                part, w = self.weigh(p.co, wing_span)
                c.append(paint(p.co, p.normal, part))
                rig.append((part, w))
            tree = BVHTree.FromPolygons(v, f)
            for at, wide, color in self.marks:
                spot, normal, _, _ = tree.find_nearest(Vector(at))
                self.dome(spot - normal * .004, normal, wide, .009, color, MARK, 8)
            self.see(tree)
        else:
            self.see()
        for pv, pf, color, part, weight in self.extra:
            b = len(v)
            v += pv
            f += [tuple(i + b for i in q) for q in pf]
            owners += [len(tints)] * len(pf)
            tints.append(color)
            for p in pv:
                c.append(color(Vector(p)) if callable(color) else color)
                rig.append((part, weight(Vector(p)) if callable(weight) else weight))
        dark, normals = self.shade(v, f)
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(v, [], f)
        me.uv_layers.new(name="rig")
        me.uv_layers.new(name="coat")
        me.uv_layers.active = me.uv_layers["coat"]
        me.shade_smooth()
        me.materials.append(bpy.data.materials.get("zone_creature") or bpy.data.materials.new("zone_creature"))
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        for q in bpy.context.selected_objects:
            q.select_set(False)
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=.012)
        bpy.ops.object.mode_set(mode="OBJECT")
        me = o.data
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
        uv = me.uv_layers["rig"].data
        for lp in me.loops:
            i = lp.vertex_index
            col[lp.index].color = (*c[i], 1)
            uv[lp.index].uv = (rig[i][0], 1 - rig[i][1])
        me.color_attributes.active_color = me.color_attributes["Col"]
        self.coat(me, paint, owners, tints, dark, normals, size)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, self.name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                                  export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT")
        zero = Vector((0, 0, 0))
        info["pivots"] = [[round(q, 4) for q in (p.x, p.z, -p.y)] for p in (self.pivot.get(k, zero) for k in range(16))]
        info["tris"] = sum(len(p.vertices) - 2 for p in me.polygons)
        info["height"] = round(max(p[2] for p in v), 3)
        book[self.name] = info
        print("CREATURE", self.name, info["tris"], info["height"], flush=True)


def quad_legs(c, x, front, back, hip, r, foot, bend=.0, paw=1.25):
    for part, s, y in ((FL, -1, front), (FR, 1, front), (BL, -1, back), (BR, 1, back)):
        k = bend * (1 if y == back else .35)
        c.tube([((s * x, y, hip), r * 1.35), ((s * x, y - k, hip * .5), r), ((s * x, y, foot), r * .92)], part)
        c.ball((s * x, y + r * .5, foot * .85), (r * paw, r * paw * 1.35, foot), part)
        c.pivot[part] = Vector((s * x, y, hip))


def sheep():
    c = Creature("sheep", 3000, .018, 6)
    c.ball((0, -.04, .47), (.27, .38, .25))
    for k in range(40):
        a, h = k * 2.399963, 1 - 2 * (k + .5) / 40
        q = math.sqrt(1 - h * h)
        d = Vector((math.cos(a) * q, h, math.sin(a) * q))
        if d.z > -.75:
            c.ball((d.x * .26, -.04 + d.y * .36, .48 + d.z * .22), .125)
    quad_legs(c, .14, .20, -.26, .28, .060, .038, paw=1.1)
    c.pivot[HEAD] = Vector((0, .27, .61))
    c.tube([((0, .24, .59), .17), ((0, .36, .75), .17)], HEAD)
    for x, y, z, r in ((0, .34, .905, .140), (.105, .35, .890, .125), (-.105, .35, .890, .125), (.180, .33, .79, .115), (-.180, .33, .79, .115), (0, .24, .85, .165), (.075, .45, .905, .078), (-.075, .45, .905, .078), (0, .465, .925, .070)):
        c.ball((x, y, z), r, HEAD)
    c.ball((0, .48, .745), (.162, .112, .140), HEAD, -.15)
    c.ball((0, .548, .705), (.108, .066, .080), HEAD)
    c.pivot[TAIL] = Vector((0, -.38, .55))
    c.ball((0, -.44, .57), .085, TAIL)
    wool, warm, face, leg, hoof, blush = (lin(h) for h in ("#FFF5E3", "#E6D9C6", "#F6DCC2", "#A98C78", "#84695A", "#F0B8A4"))

    def paint(p, n, part):
        if part in (FL, FR, BL, BR) and p.z < .24:
            return mix(hoof, leg, step(.045, .07, p.z))
        fleece = mix(warm, wool, step(-.5, .35, n.z + (p.z - .46) * .8))
        if part == HEAD:
            k = step(.07, .01, (Vector((abs(p.x), p.y, p.z)) - Vector((.118, .54, .695))).length)
            lobe = math.hypot(p.x / .168, (p.z - .728) / .130)
            return mix(fleece, mix(face, blush, k * .7), step(.44, .49, p.y) * step(1.08, .88, lobe))
        return fleece

    c.pivot[EAR] = Vector((0, .33, .83))
    c.both(lambda s: c.pipe([((s * .16, .36, .83), .03), ((s * .235, .36, .81), .052), ((s * .315, .35, .77), .045), ((s * .365, .34, .735), .024)], lin("#EBC7AE"), EAR, 7))
    c.eyes(.078, .575, .765, .021, "#E3AE58")
    c.save(paint, {"stride": .42, "swing": .5, "speed": .5, "graze": .62, "radius": .45, "drop": .175, "doze": .42, "stretch": .0, "dip": .22}, {HEAD: .34, TAIL: .06, EAR: .02})


def deer():
    c = Creature("deer", 2800, .018, 8)
    c.tube([((0, .32, 1.0), .215), ((0, .05, .98), .205), ((0, -.30, 1.01), .22)])
    c.ball((0, .42, .98), (.146, .135, .174))
    c.ball((0, .46, .93), (.102, .085, .120))
    for part, s, y, k in ((FL, -1, .31, .012), (FR, 1, .31, .012), (BL, -1, -.34, -.055), (BR, 1, -.34, -.055)):
        c.pivot[part] = Vector((s * .12, y, .84))
        c.tube([((s * .12, y, .84), .092), ((s * .12, y + k * .4, .60), .056), ((s * .12, y + k, .44), .050), ((s * .12, y + k * .5, .30), .037), ((s * .12, y, .13), .036), ((s * .12, y + .012, .075), .043)], part)
        c.ball((s * .12, y + .025, .042), (.045, .058, .042), part)
    c.both(lambda s: c.ball((s * .10, -.34, .86), (.10, .15, .20), BL if s < 0 else BR))
    c.pivot[HEAD] = Vector((0, .44, 1.12))
    c.tube([((0, .42, 1.08), .14), ((0, .54, 1.32), .095), ((0, .60, 1.50), .10)], HEAD)
    c.ball((0, .65, 1.56), (.150, .165, .148), HEAD)
    c.tube([((0, .70, 1.54), .115), ((0, .850, 1.475), .072)], HEAD)
    c.pivot[TAIL] = Vector((0, -.50, 1.10))
    c.tube([((0, -.50, 1.10), .05), ((0, -.60, 1.16), .055), ((0, -.65, 1.24), .03)], TAIL)
    coat, deep, cream, hoof, spot = (lin(h) for h in ("#E8BE8E", "#CFA070", "#F6E7CC", "#8A6A56", "#FBEFD6"))
    spots = [((s * x, y, z), .028 - .006 * (k % 2)) for s in (1, -1) for k, (x, y, z) in enumerate(((.10, .20, 1.17), (.14, .06, 1.12), (.09, -.04, 1.18), (.15, -.15, 1.13), (.10, -.26, 1.21), (.17, -.33, 1.12), (.12, -.42, 1.17), (.17, .16, 1.06), (.18, -.05, 1.03), (.13, .26, 1.10), (.19, -.22, 1.05), (.06, .10, 1.20), (.05, -.15, 1.20)))]

    def paint(p, n, part):
        if part in (FL, FR, BL, BR) and p.z < .7:
            return mix(hoof, mix(deep, coat, step(.2, .7, p.z)), step(.075, .095, p.z))
        base = mix(deep, coat, step(-.4, .5, n.z))
        base = mix(base, cream, step(-.35, -.8, n.z))
        if part == BODY and n.z > .05 and p.y > -.48 and p.y < .30:
            dab = 0.0
            for sp, rad in spots:
                dist = (p - Vector(sp)).length
                dab = max(dab, step(rad * 1.45, rad * 0.42, dist))
            base = mix(base, spot, dab * 0.86)
        if part == HEAD or p.y > .38:
            base = mix(base, cream, step(.35, .75, n.y - n.z * .6) * step(1.5, 1.35, p.z))
            base = mix(base, cream, .55 * step(.70, .84, p.y))
            base = mix(base, cream, .6 * step(.065, .03, (Vector((abs(p.x), p.y, p.z)) - Vector((.125, .735, 1.585))).length))
        if part == HEAD and p.y > .76:
            smile = abs(p.z - (1.462 + .008 * (p.x / .044) ** 2))
            base = mix(base, lin("#3F2A1F"), step(.010, .003, smile) * step(.054, .038, abs(p.x)) * .88)
        if part == TAIL:
            base = mix(base, cream, step(1.12, 1.2, p.z))
        return base

    c.pivot[EAR] = Vector((0, .60, 1.62))
    c.both(lambda s: c.pipe([((s * .08, .59, 1.62), .030), ((s * .15, .57, 1.67), .058), ((s * .22, .55, 1.70), .046), ((s * .27, .54, 1.72), .022)], lin("#DCB084"), EAR, 7))
    tip, root = lin("#FFE6A0"), lin("#9EDBCB")
    horn = lambda p: mix(root, tip, step(1.70, 2.0, p.z))

    def antler(s):
        c.pipe([((s * .055, .60, 1.65), .027), ((s * .11, .57, 1.78), .024), ((s * .20, .56, 1.90), .020), ((s * .22, .60, 2.06), .008)], horn, GLOW, 6)
        c.pipe([((s * .11, .57, 1.78), .017), ((s * .10, .66, 1.86), .013), ((s * .12, .70, 1.95), .006)], horn, GLOW, 5)
        c.pipe([((s * .20, .56, 1.90), .015), ((s * .28, .54, 1.96), .011), ((s * .31, .55, 2.04), .005)], horn, GLOW, 5)

    c.both(antler)
    c.orb((0, .908, 1.495), (.028, .021, .021), lin("#5C463B"), HEAD, 1)
    c.eyes(.115, .745, 1.58, .0215, "#CF8B36", .75)
    c.save(paint, {"stride": .95, "swing": .42, "speed": .9, "graze": 1.18, "radius": .6, "drop": .58, "doze": .78, "stretch": .18, "dip": .28}, {HEAD: .46, TAIL: .08, EAR: .02})


def fox():
    c = Creature("fox", 2600, .013, 8)
    c.tube([((0, .19, .46), .150), ((0, -.02, .45), .130), ((0, -.23, .47), .145)])
    c.ball((0, .27, .47), (.105, .095, .125))
    quad_legs(c, .082, .18, -.22, .38, .043, .03, .05, 1.15)
    c.pivot[HEAD] = Vector((0, .25, .55))
    c.tube([((0, .24, .52), .115), ((0, .32, .64), .095)], HEAD)
    c.ball((0, .37, .72), (.190, .132, .132), HEAD)
    c.both(lambda s: c.ball((s * .148, .355, .690), (.068, .062, .056), HEAD))
    c.tube([((0, .42, .695), .085), ((0, .535, .660), .036)], HEAD)
    c.pivot[TAIL] = Vector((0, -.32, .50))
    c.tube([((0, -.32, .50), .054), ((0, -.46, .48), .098), ((0, -.61, .58), .154), ((0, -.68, .76), .158), ((0, -.62, .95), .110), ((0, -.52, 1.11), .030)], TAIL)
    snow, blue, gray, mist = (lin(h) for h in ("#F1F5FF", "#E2EAF6", "#A3ADBC", "#CDF2F7"))

    def paint(p, n, part):
        if part in (FL, FR, BL, BR):
            return mix(gray, mix(blue, snow, .6), step(.06, .22, p.z))
        if part == TAIL:
            return mix(mix(blue, snow, step(-.4, .5, n.z)), mist, step(.76, 1.0, p.z))
        if part == HEAD and p.y > .48 and p.z > .62:
            smile = abs(p.z - (.650 + .009 * (p.x / .044) ** 2))
            return mix(mix(blue, snow, step(-.6, .4, n.z)), lin("#2E3544"), step(.0115, .0035, smile) * step(.054, .036, abs(p.x)) * .95)
        return mix(blue, snow, step(-.6, .4, n.z))

    c.pivot[EAR] = Vector((0, .34, .79))
    ear = lambda p: mix(snow, gray, step(.84, .93, p.z))
    c.both(lambda s: c.pipe([((s * .085, .34, .790), .058), ((s * .105, .335, .87), .046), ((s * .120, .33, .955), .020)], ear, EAR, 7))
    c.orb((0, .570, .666), (.020, .015, .015), lin("#5A6475"), HEAD, 1)
    c.eyes(.094, .474, .740, .0175, "#E3AD50", .55)
    c.save(paint, {"stride": .5, "swing": .55, "speed": .95, "graze": .8, "radius": .35, "drop": .27, "doze": .62, "curl": 1.0}, {HEAD: .14, TAIL: .25, EAR: .02})


def bear():
    c = Creature("bear", 2800, .027, 9)
    c.tube([((0, .38, .86), .40), ((0, 0, .82), .42), ((0, -.42, .84), .43)])
    c.ball((0, .34, .98), (.40, .30, .30))
    quad_legs(c, .262, .40, -.46, .60, .148, .072, .04, 1.05)
    c.pivot[HEAD] = Vector((0, .62, 1.02))
    c.tube([((0, .52, .98), .35), ((0, .74, 1.08), .30)], HEAD)
    c.ball((0, .85, 1.13), (.335, .265, .268), HEAD)
    c.tube([((0, .98, 1.07), .180), ((0, 1.115, 1.03), .132)], HEAD)
    c.pivot[TAIL] = Vector((0, -.80, .98))
    c.ball((0, -.87, .97), .09, TAIL)
    snow, warm, shade, inner = (lin(h) for h in ("#FFF3DC", "#EBDDC8", "#CFC3C4", "#D9BFB4"))

    def paint(p, n, part):
        base = mix(shade, warm, step(-.8, -.1, n.z))
        base = mix(base, snow, step(-.15, .5, n.z))
        if part == HEAD and p.y > 1.00:
            smile = abs(p.z - (1.015 + .015 * (p.x / .075) ** 2))
            base = mix(base, lin("#352218"), step(.014, .005, smile) * step(.095, .068, abs(p.x)) * .92)
        return mix(warm, base, step(.02, .16, p.z))

    c.pivot[EAR] = Vector((0, .77, 1.32))
    c.both(lambda s: c.orb((s * .215, .77, 1.365), (.104, .055, .104), snow, EAR, 2))
    c.both(lambda s: c.orb((s * .215, .807, 1.370), (.064, .032, .066), inner, EAR, 1))
    c.orb((0, 1.242, 1.062), (.042, .030, .032), lin("#6B5A50"), HEAD, 2)
    c.eyes(.135, 1.10, 1.190, .029, "#C87A14", .5)
    c.save(paint, {"stride": .85, "swing": .36, "speed": .6, "graze": .72, "radius": .85, "drop": .34, "doze": .55, "dip": .12}, {HEAD: .42, TAIL: .06, EAR: .3})


def penguin():
    c = Creature("penguin", 2600, .012, 10)
    c.tube([((0, 0, .21), .185), ((0, -.01, .35), .178), ((0, 0, .50), .142)])
    c.ball((0, .015, .245), (.212, .180, .200))
    c.pivot[HEAD] = Vector((0, 0, .50))
    c.ball((0, .010, .635), (.166, .150, .132), HEAD)
    c.pivot[WL], c.pivot[WR] = Vector((-.145, 0, .48)), Vector((.145, 0, .48))
    for part, s in ((WL, -1), (WR, 1)):
        c.tube([((s * .155, 0, .47), .042), ((s * .222, -.01, .36), .040), ((s * .255, -.02, .24), .022)], part)
    for part, s in ((FL, -1), (FR, 1)):
        c.ball((s * .080, .075, .03), (.062, .100, .028), part)
        c.pivot[part] = Vector((s * .080, 0, .09))
    c.pivot[TAIL] = Vector((0, -.15, .12))
    c.tube([((0, -.14, .13), .06), ((0, -.24, .09), .02)], TAIL)
    navy, sky, cream, foot, blush = (lin(h) for h in ("#8295A8", "#A0B2C2", "#FFF1D8", "#EDB48A", "#F3BFAA"))

    def paint(p, n, part):
        back = mix(navy, sky, step(-.2, .8, n.z))
        if part in (FL, FR):
            inside_foot = (p.z < .060) and (p.y > -.012) and (abs(p.x) > .024)
            rad = math.hypot((abs(p.x) - .080) / .068, (p.y - .066) / .112)
            return mix(foot, cream, max(step(.050, .062, p.z), step(.94, 1.06, rad))) if inside_foot else cream
        if part in (WL, WR, TAIL):
            return back
        if part == HEAD:
            lobe = math.hypot((abs(p.x) - .066) / .088, (p.z - .632) / .092)
            chin = step(.07, .10, p.y) if p.z < .625 else 0
            face = max(step(1.12, .92, lobe), chin) * step(.03, .055, p.y)
            col = mix(back, cream, face)
            return mix(col, blush, step(.045, .02, (Vector((abs(p.x), p.y, p.z)) - Vector((.112, .115, .595))).length) * .8)
        return mix(back, cream, step(.02, .06, p.y - abs(p.x) * .30))

    c.pipe([((0, .140, .615), .032), ((0, .178, .611), .021), ((0, .212, .604), .005)], lin("#E79A62"), HEAD, 7)
    c.eyes(.064, .142, .652, .0160, "#D89630")
    c.save(paint, {"stride": .16, "swing": .55, "speed": .32, "graze": .25, "radius": .3, "waddle": .13, "doze": .32}, {HEAD: .08, TAIL: .05}, .12)


def feather_wing(c, s, part, root, span, chord, colors, rows=7, bow=.10, sweep=.25, thick=.018, notch=.0, tip=.45):
    v, f = [], []
    cols = 7
    rows = rows + rows // 2
    for face in (1, -1):
        for j in range(rows + 1):
            t = 1 - (1 - j / rows) ** 1.45
            wide = chord * (1 - .55 * t ** 1.8) * max(.07, math.sqrt(max(0, 1 - t ** (4 + 10 * tip))))
            for i in range(cols):
                u = i / (cols - 1)
                y = root[1] + chord * .35 - u * wide - sweep * span * t * t
                y += notch * math.sin(t * 9) * u
                z = root[2] + bow * math.sin(t * math.pi * .8) * span * .5 + face * thick * math.sin(math.pi * min(1, .12 + u * .88)) * (1 - .6 * t)
                v.append((s * (root[0] + span * t), y, z))
    n = (rows + 1) * cols
    for k, face in ((0, 1), (n, -1)):
        for j in range(rows):
            for i in range(cols - 1):
                a, b, d, e = k + j * cols + i, k + (j + 1) * cols + i, k + (j + 1) * cols + i + 1, k + j * cols + i + 1
                f.append((a, e, d, b) if (face > 0) == (s > 0) else (a, b, d, e))
    c.piece(v, f, lambda p: colors((abs(p.x) - root[0]) / span, (root[1] + chord * .35 - p.y) / chord), part, lambda p: max(0, min(1, (abs(p.x) - root[0]) / span)))
    c.pivot[part] = Vector((s * root[0], root[1], root[2]))


def plume_blade(c, root, tip, up, width, c_root, c_tip, part, weight, curl=0.0, thick=0.008):
    root_v, tip_v = Vector(root), Vector(tip)
    span_vec = tip_v - root_v
    length = max(span_vec.length, 1e-4)
    fwd = span_vec / length
    side = fwd.cross(Vector(up))
    if side.length < 1e-4:
        side = fwd.cross(Vector((0, 0, 1)))
    side.normalize()
    nrm = side.cross(fwd).normalized()
    profile = ((0.0, 0.56), (0.30, 0.94), (0.64, 1.0), (0.88, 0.66), (1.0, 0.14))
    v, f = [], []
    for face in (0, 1):
        base = len(v)
        sign = 1.0 if face == 0 else -1.0
        for t, w in profile:
            p = root_v + fwd * (length * t) + nrm * (curl * length * t * t)
            off = nrm * (thick * 0.5 * sign * (1.0 - 0.55 * t))
            v.append(tuple(p - side * (width * w) + off))
            v.append(tuple(p + nrm * (width * 0.16 * w * sign) + off))
            v.append(tuple(p + side * (width * w) + off))
        for j in range(len(profile) - 1):
            a = base + j * 3
            q1 = (a, a + 1, a + 4, a + 3)
            q2 = (a + 1, a + 2, a + 5, a + 4)
            f.extend((q1, q2) if face == 0 else (tuple(reversed(q1)), tuple(reversed(q2))))
    end_row = (len(profile) - 1) * 3
    back = len(profile) * 3
    f.append((end_row, end_row + 1, back + end_row + 1, back + end_row))
    f.append((end_row + 1, end_row + 2, back + end_row + 2, back + end_row + 1))

    def tint(p):
        t = max(0.0, min(1.0, (p - root_v).dot(fwd) / length))
        return mix(c_root, c_tip, step(0.18, 0.98, t))

    c.piece(v, f, tint, part, weight)


def layered_wing(c, s, part, root, span, chord, colors, primaries=6, coverts=5, bow=0.14, sweep=0.22, thick=0.022):
    r0 = Vector((root[0] * 0.45, root[1], root[2]))
    full_span = span + root[0] * 0.55
    weight = lambda p: max(0.0, min(1.0, (abs(p.x) - r0.x) / max(span * 0.95, 1e-4)))

    def lead(t):
        return Vector((r0.x + full_span * t, r0.y + chord * 0.34 - sweep * span * t * t, r0.z + bow * math.sin(t * math.pi * 0.85) * span * 0.48))

    v, f = [], []
    cols, rows = 4, 7
    for face in (1, -1):
        for j in range(rows + 1):
            t = j / rows * 0.82
            depth = chord * 0.62 * (1.0 - 0.48 * t ** 1.4) * math.sqrt(max(0.04, 1.0 - t ** 6))
            for i in range(cols):
                u = i / (cols - 1)
                p = lead(t) + Vector((0, -u * depth, face * thick * (0.55 if i in (0, cols - 1) else 1.05) * (1.0 - 0.45 * t)))
                v.append((s * p.x, p.y, p.z))
    n = (rows + 1) * cols
    for k, face in ((0, 1), (n, -1)):
        for j in range(rows):
            for i in range(cols - 1):
                a, b, d, e = k + j * cols + i, k + (j + 1) * cols + i, k + (j + 1) * cols + i + 1, k + j * cols + i + 1
                f.append((a, e, d, b) if (face > 0) == (s > 0) else (a, b, d, e))
    for j in range(rows):
        a0, b0 = j * cols, (j + 1) * cols
        q_lead = (a0, b0, n + b0, n + a0)
        f.append(q_lead if s > 0 else tuple(reversed(q_lead)))
        a1, b1 = j * cols + cols - 1, (j + 1) * cols + cols - 1
        q_trail = (a1, n + a1, n + b1, b1)
        f.append(q_trail if s > 0 else tuple(reversed(q_trail)))
    for i in range(cols - 1):
        a2, b2 = rows * cols + i, rows * cols + i + 1
        q_tip = (a2, b2, n + b2, n + a2)
        f.append(q_tip if s > 0 else tuple(reversed(q_tip)))
    c.piece(v, f, lambda p: colors(max(0.0, (abs(p.x) - r0.x) / full_span), 0.14), part, weight)
    for k in range(primaries):
        q = k / max(1, primaries - 1)
        t = 0.22 + 0.58 * q
        ang = q ** 1.25 * 1.18 + 0.08
        start = lead(t) + Vector((0, -chord * 0.26 * (1.0 - 0.36 * q), -0.004 + 0.0012 * k))
        flen = chord * 0.66 + span * (0.20 + 0.12 * q) * (q ** 0.9)
        stop = start + Vector((math.sin(ang), -math.cos(ang), 0.04 * q)) * flen
        w = max(span * 0.125, chord * 0.17) * (1.0 - 0.16 * q)
        plume_blade(c, (s * start.x, start.y, start.z), (s * stop.x, stop.y, stop.z), (0, 0, 1), w,
                    colors(t, 0.22), colors(min(1.0, t + 0.28), 0.98), part, weight, 0.04, max(0.006, thick * 0.48))
    for k in range(coverts):
        q = k / max(1, coverts - 1)
        t = 0.14 + 0.52 * q
        ang = q ** 1.15 * 0.92 + 0.06
        start = lead(t) + Vector((0, -chord * 0.14 * (1.0 - 0.28 * q), thick * 0.36 + 0.0008 * k))
        flen = chord * 0.46 * (1.0 - 0.20 * q)
        stop = start + Vector((math.sin(ang), -math.cos(ang), 0.012)) * flen
        w = max(span * 0.125, chord * 0.19) * (1.0 - 0.16 * q)
        plume_blade(c, (s * start.x, start.y, start.z), (s * stop.x, stop.y, stop.z), (0, 0, 1), w,
                    colors(t, 0.06), colors(min(1.0, t + 0.18), 0.46), part, weight, 0.015, max(0.004, thick * 0.34))
    c.pivot[part] = Vector((s * root[0], root[1], root[2]))


def fan(c, path, width, color, part, weight=None):
    v, f = [], []
    n = 9
    path = rounded(path)
    for j, (p, w) in enumerate(path):
        t = j / (len(path) - 1)
        for i in range(n):
            u = i / (n - 1) - .5
            v.append((p[0] + u * w * width, p[1] - math.cos(u * math.pi) * w * width * .42 * t * t, p[2] - abs(u) * w * width * .25))
    k = len(v)
    v += [(x, y, z - .008) for x, y, z in v]
    for j in range(len(path) - 1):
        for i in range(n - 1):
            a, b, d, e = j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i
            f += [(a, e, d, b), (a + k, b + k, d + k, e + k)]
    c.piece(v, f, color, part, weight or 1.0)


def crane(flying):
    c = Creature("crane_fly" if flying else "crane", 1800, .014, 8)
    white, cream, blue, gold, leg, bill = (lin(h) for h in ("#FCF8EE", "#EADFCF", "#A8BED6", "#F9DFA6", "#9A8274", "#E8A088"))
    z0 = .10 if flying else .80
    if flying:
        c.tube([((0, .26, z0 + .02), .105), ((0, 0, z0), .132), ((0, -.26, z0 + .01), .074)])
        c.ball((0, .18, z0 - .02), (.11, .14, .11))
        c.pivot[HEAD] = Vector((0, .30, z0 + .04))
        c.tube([((0, .28, z0 + .03), .078), ((0, .48, z0 + .07), .045), ((0, .70, z0 + .12), .040)], HEAD)
        c.ball((0, .78, z0 + .135), (.066, .082, .062), HEAD)
        c.ball((0, .74, z0 + .184), (.024, .034, .014), HEAD)
        head = Vector((0, .78, z0 + .135))
    else:
        c.tube([((0, .17, z0 + .05), .135), ((0, -.02, z0), .158), ((0, -.24, z0 - .05), .108)])
        c.pivot[HEAD] = Vector((0, .20, z0 + .12))
        c.tube([((0, .19, z0 + .08), .098), ((0, .285, z0 + .19), .054), ((0, .250, z0 + .33), .040), ((0, .235, z0 + .43), .038), ((0, .27, z0 + .52), .042)], HEAD)
        c.ball((0, .30, z0 + .54), (.063, .080, .060), HEAD)
        head = Vector((0, .30, z0 + .54))

    def paint(p, n, part):
        return mix(cream, white, step(-.6, .3, n.z))

    c.pipe([(tuple(head + Vector((0, .06, -.005))), .025), (tuple(head + Vector((0, .15, -.025))), .015), (tuple(head + Vector((0, .27, -.06))), .003)], bill, HEAD, 6)
    c.dome(tuple(head + Vector((0, .058, .036))), (0, .82, .57), .022, .010, lin("#E2A238"), HEAD, 6)
    c.eyes(.043, head.y + .034, head.z + .012, .0140, "#E3AE50", .75)
    plume = lambda p: mix(white, gold, step(-.18, -.42, p.y))
    if flying:
        shade = lambda t, u: mix(mix(white, gold, step(.40, .88, t) * .42), blue, step(.38, .88, u) * .78)
        for part, s in ((WL, -1), (WR, 1)):
            layered_wing(c, s, part, (.07, .06, z0 + .06), 1.08, .44, shade, primaries=7, coverts=5, bow=.16, sweep=.22, thick=.028)
        for x, dy, dz, w in ((0, -.98, -.03, .048), (.075, -.88, -.05, .042), (-.075, -.88, -.05, .042), (.145, -.72, -.06, .036), (-.145, -.72, -.06, .036), (.04, -.76, .01, .038), (-.04, -.76, .01, .038)):
            plume_blade(c, (x * .28, -.22, z0 + .015), (x, dy, z0 + dz), (0, 0, 1), w, white, gold, TAIL, 1.0, -.04, .009)
        for part, s in ((BL, -1), (BR, 1)):
            c.pivot[part] = Vector((s * .05, -.16, z0 - .05))
            c.pipe([((s * .05, -.16, z0 - .05), .020), ((s * .05, -.38, z0 - .095), .015), ((s * .05, -.64, z0 - .11), .012)], leg, part, 6)
            for a in (-.5, 0, .5):
                c.pipe([((s * .05, -.63, z0 - .11), .010), ((s * .05 + math.sin(a) * .065, -.72, z0 - .12 - math.cos(a) * .02), .005)], leg, part, 4)
        c.pivot[TAIL] = Vector((0, -.24, z0))
        info = {"stride": 1.0, "swing": 0, "speed": 7.0, "graze": 0, "radius": 1.0, "beat": 1.1, "flap": .62}
    else:
        side = lambda p: mix(white, blue, step(.02, -.26, p.y) * step(z0 + .03, z0 - .06, p.z))
        c.both(lambda s: c.orb((s * .125, -.05, z0 + .015), (.048, .23, .118), side, BODY, 2, .22))
        for y0, z1, long in ((-.10, .02, .30), (-.08, -.035, .27), (-.04, -.080, .22)):
            c.both(lambda s: c.pipe([((s * .135, y0, z0 + z1), .030), ((s * .120, y0 - long * .55, z0 + z1 - .035), .034), ((s * .085, y0 - long, z0 + z1 - .085), .010)], mix(white, blue, .75), BODY, 6))
        for x, y, z, r0 in ((0, -.76, -.56, .030), (.075, -.72, -.60, .026), (-.075, -.72, -.60, .026), (.138, -.65, -.54, .022), (-.138, -.65, -.54, .022), (.042, -.86, -.44, .023), (-.042, -.86, -.44, .023)):
            c.pipe([((x * .35, -.27, z0 - .05), r0 * 1.12), ((x * .72, -.40, z0 - .10), r0 * 1.20), ((x * 1.05, mix(-.41, y, .58), z0 + z * .56), r0), ((x * 1.32, y, z0 + z), .006)], plume, TAIL, 6)
        c.pivot[TAIL] = Vector((0, -.26, z0 - .04))
        for part, s in ((FL, -1), (FR, 1)):
            c.pivot[part] = Vector((s * .06, -.02, z0 - .10))
            top = z0 - .08
            bend = lambda p, top=top: step(top, top * .55, p.z)
            c.pipe([((s * .06, -.02, top), .026), ((s * .06, -.030, top * .62), .015), ((s * .06, -.045, top * .50), .021), ((s * .06, -.035, top * .38), .014), ((s * .06, -.02, .03), .014)], leg, part, 6, bend)
            for a in (-.55, 0, .55):
                c.pipe([((s * .06, -.02, .025), .012), ((s * .06 + math.sin(a) * .10, -.02 + math.cos(a) * .11, .010), .006)], leg, part, 4)
        info = {"stride": .62, "swing": .46, "speed": .5, "graze": 1.95, "radius": .5, "stretch": .1, "doze": 1.0, "perch_leg": 1.0, "tail_wag": 0.02}
    c.save(paint, info, {HEAD: .16 if flying else .34, TAIL: .1})


def bird():
    c = Creature("bird", 420, .012, 5)
    c.tube([((0, .10, .002), .058), ((0, .01, -.004), .082), ((0, -.12, .0), .040)])
    c.pivot[HEAD] = Vector((0, .10, .01))
    c.ball((0, .152, .032), (.056, .057, .052), HEAD)
    white, cream, gold = (lin(h) for h in ("#FCF8EE", "#E3D8CC", "#EBCB92"))
    shade = lambda t, u: mix(white, gold, step(.30, .92, t) * .72 + step(.52, .95, u) * .28)
    for part, s in ((WL, -1), (WR, 1)):
        layered_wing(c, s, part, (.015, .035, .015), .45, .19, shade, primaries=5, coverts=4, bow=.26, sweep=.26, thick=.016)
    for x, dy, w in ((0, -.29, .036), (.052, -.265, .030), (-.052, -.265, .030), (.092, -.230, .026), (-.092, -.230, .026)):
        plume_blade(c, (x * .22, -.11, .002), (x, dy, -.004), (0, 0, 1), w, white, gold, TAIL, 1.0, -.02, .006)
    c.pivot[TAIL] = Vector((0, -.12, 0))
    c.pipe([((0, .198, .026), .016), ((0, .232, .019), .004)], lin("#E7A078"), HEAD, 5)
    c.eyes(.036, .182, .043, .0125, "#C47C1A", .8)
    c.save(lambda p, n, part: mix(cream, white, step(-.6, .2, n.z)), {"stride": 1, "swing": 0, "speed": 6.0, "graze": 0, "radius": .4, "beat": 2.6, "flap": .75}, {HEAD: .05}, size=256)


def butterfly():
    c = Creature("butterfly", 100, .006, 2)
    c.pivot[WL] = c.pivot[WR] = Vector((0, 0, 0))
    amber, aqua, lilac, gold = (lin(h) for h in ("#FBE3A6", "#A5DAE0", "#C3AEDD", "#FFE89A"))

    def wing(s, part):
        for idx, (path, k) in enumerate((([(0, .012), (.048, .078), (.100, .084), (.118, .050), (.094, .006), (.038, -.006)], .004), ([(0, .0), (.048, -.004), (.084, -.022), (.078, -.056), (.042, -.072), (.012, -.034)], -.002))):
            path = [(p.x, p.y) for p, _ in rounded([(Vector((*path[i % 6], 0)), .014) for i in range(-1, 8)], 8)[8:56]]
            m = len(path)
            arch = lambda x, y, k=k: k + .016 * (x / .122) + .009 * math.sin(math.pi * max(0.0, min(1.0, (y + .075) / .165)))
            cx = sum(p[0] for p in path) / m
            cy = sum(p[1] for p in path) / m
            v = [(s * x, y, arch(x, y)) for x, y in path]
            v.append((s * cx, cy, arch(cx, cy)))
            vb = [(x, y, z - .012) for x, y, z in v]
            f = [(i, (i + 1) % m, m) if s < 0 else ((i + 1) % m, i, m) for i in range(m)]
            fb = [tuple(reversed(q)) for q in f]
            def tint(p, idx=idx):
                base = mix(mix(amber, aqua, step(.015, .06, Vector((p.x, p.y)).length)), lilac, step(.07, .128, Vector((p.x, p.y)).length))
                if idx == 0:
                    d1 = math.hypot(abs(p.x) - .098, p.y - .068)
                    d2 = math.hypot(abs(p.x) - .082, p.y - .056)
                    spot = max(step(.010, .004, d1), step(.0075, .003, d2))
                    base = mix(base, gold, spot)
                return base
            verts = v + vb
            off = len(v)
            faces = f + [tuple(q + off for q in tri) for tri in fb]
            for i in range(m):
                j = (i + 1) % m
                faces.append((i, j, off + j, off + i) if s > 0 else (j, i, off + i, off + j))
            c.piece(verts, faces, tint, part, 1.0)

    wing(1, WR)
    wing(-1, WL)
    body = lin("#F5E7CE")
    c.orb((0, .036, .008), (.020, .019, .019), body, BODY, 2)
    c.orb((0, .016, .006), (.021, .017, .017), lin("#FFF2DC"), BODY, 2)
    c.orb((0, -.004, .004), (.017, .017, .015), body, BODY, 2)
    c.orb((0, -.024, .001), (.016, .018, .014), lin("#ECD7B4"), BODY, 2)
    c.orb((0, -.042, -.002), (.011, .015, .010), lin("#DEC59D"), BODY, 2)
    c.both(lambda s: c.pipe([((s * .006, .048, .018), .0024), ((s * .015, .064, .030), .0020), ((s * .026, .074, .036), .0042)], lin("#C9A98A"), BODY, 6))
    c.eyes(.012, .049, .012, .0048, "#EBB452", .65)
    c.save(None, {"stride": 1, "swing": 0, "speed": .8, "graze": 0, "radius": .2, "beat": 3.4, "flap": 1.15}, size=128)


def owl_paint(head, forward, disc_y, disc_z, scale):
    back, deep, cream, face, fleck = (lin(h) for h in ("#E4CAAA", "#C8AA8C", "#FAEBCF", "#F9ECDA", "#F0DCB8"))

    def paint(p, n, part):
        coat = mix(deep, back, step(-.5, .5, n.z))
        if part == HEAD:
            lobe = math.hypot((abs(p.x) - .052 * scale) / (.070 * scale), (p.z - disc_z) / (.078 * scale))
            brow = step(.0, .05, abs(p.x) - (p.z - disc_z - .045 * scale) * .7)
            col = mix(coat, fleck, step(.6, .95, n.z) * .35)
            fill = 1 if abs(p.x) < .06 * scale and p.z < disc_z else step(1.15, .92, lobe)
            return mix(col, face, fill * step(disc_y - .02, disc_y + .012, p.y) * brow)
        return mix(coat, cream, step(.0, .05, forward(p)))

    return paint


def owl():
    c = Creature("owl", 2400, .011, 9)
    c.tube([((0, -.005, .138), .140), ((0, .0, .235), .154), ((0, .0, .30), .122)])
    c.pivot[HEAD] = Vector((0, 0, .325))
    c.ball((0, .010, .405), (.140, .125, .112), HEAD)
    c.ball((0, .040, .385), (.120, .105, .092), HEAD)
    wing, tip, orange = lin("#D8BA98"), lin("#B4967A"), lin("#EDBB84")
    bands = lambda p: mix(mix(tip, wing, step(.09, .26, p.z)), lin("#E9D2AE"), step(.35, .90, math.sin((p.z * 2.2 - abs(p.y + .05) * 1.1) * 52 + math.sin(p.y * 42) * 0.9)) * .52)
    c.both(lambda s: c.orb((s * .128, -.050, .205), (.040, .092, .158), bands, BODY, 3, -.60))
    c.both(lambda s: c.pipe([((s * .115, -.085, .190), .036), ((s * .085, -.150, .105), .030), ((s * .050, -.205, .040), .008)], tip, BODY, 6))
    c.pipe([((0, -.09, .13), .050), ((0, -.165, .055), .045), ((0, -.215, .005), .020)], tip, TAIL, 6)
    c.pivot[TAIL] = Vector((0, -.09, .13))
    for foot, s in ((MR, 1), (ML, -1)):
        c.pivot[foot] = Vector((s * .055, .03, .075))
        c.pipe([((s * .055, .03, .075), .034), ((s * .055, .045, .03), .021)], lin("#C8A882"), foot, 6)
        for a in (-.5, 0, .5):
            c.pipe([((s * .055, .045, .020), .016), ((s * .055 + math.sin(a) * .055, .045 + math.cos(a) * .060, .012), .012)], orange, foot, 5)
        c.pipe([((s * .074, .055, .484), .025), ((s * .100, .042, .504), .019), ((s * .122, .026, .522), .007)], lin("#D0B090"), HEAD, 6)
    c.orb((0, .148, .372), (.015, .016, .026), orange, HEAD, 1, .25)
    c.eyes(.052, .144, .402, .0170, "#E09A2E", .3)
    c.save(owl_paint(0, lambda p: p.y - .02 - abs(p.x) * .35, .075, .395, 1.0), {"stride": 1, "swing": 0, "speed": 5.0, "graze": .3, "radius": .4, "doze": .26, "drop": .03, "six": 1.0}, {HEAD: .05, TAIL: .05})


def owl_fly():
    c = Creature("owl_fly", 1800, .011, 8)
    c.tube([((0, .08, .085), .100), ((0, -.04, .080), .098), ((0, -.19, .078), .050)])
    c.pivot[HEAD] = Vector((0, .10, .09))
    c.ball((0, .175, .115), (.130, .105, .108), HEAD)
    wing, tip, bar, orange = (lin(h) for h in ("#E0C4A2", "#B99C80", "#EFDCBB", "#EDBB84"))
    shade = lambda t, u: mix(mix(wing, bar, .55 * (.5 + .5 * math.sin(t * 16))), tip, max(step(.55, .95, u), step(.72, 1.0, t)) * .75)
    for part, s in ((WL, -1), (WR, 1)):
        layered_wing(c, s, part, (.07, .03, .115), .56, .36, shade, primaries=6, coverts=5, bow=.16, sweep=.10, thick=.026)
    for x, dy, w in ((0, -.36, .048), (.072, -.34, .044), (-.072, -.34, .044), (.135, -.30, .038), (-.135, -.30, .038)):
        plume_blade(c, (x * .25, -.16, .085), (x, dy, .078), (0, 0, 1), w, wing, tip, TAIL, 1.0, -.02, .008)
    c.pivot[TAIL] = Vector((0, -.18, .085))
    for part, s in ((BL, -1), (BR, 1)):
        c.pivot[part] = Vector((s * .045, -.06, .02))
        c.pipe([((s * .045, -.06, .035), .022), ((s * .045, -.15, .018), .016)], orange, part, 6)
        for a in (-.5, 0, .5):
            c.pipe([((s * .045, -.14, .018), .012), ((s * .045 + math.sin(a) * .038, -.20, .010), .007)], orange, part, 5)
    for s in (1, -1):
        c.pipe([((s * .070, .175, .192), .026), ((s * .094, .160, .207), .019), ((s * .113, .142, .220), .007)], wing, HEAD, 6)
    c.orb((0, .285, .090), (.014, .015, .024), orange, HEAD, 1, .25)
    c.eyes(.050, .272, .120, .0150, "#EDB452", .3)
    c.save(owl_paint(0, lambda p: .055 - p.z, .20, .115, .95), {"stride": 1, "swing": 0, "speed": 5.0, "graze": 0, "radius": .4, "beat": 2.0, "flap": .8}, {HEAD: .06})


def beetle():
    c = Creature("beetle", 100, .02, 1)
    lime, moss, deep, tan, bark, gold = (lin(h) for h in ("#D0E6A0", "#B2CF90", "#88AE8A", "#C9B195", "#9C806A", "#FFDF9A"))
    v, f, around, up = [], [], 28, 10
    for j in range(up + 1):
        t = j / up * math.pi / 2
        for i in range(around):
            a = TAU * i / around
            wide = math.cos(t) ** .82
            v.append((math.cos(a) * .130 * wide, -.045 + math.sin(a) * .154 * wide, .066 + .168 * math.sin(t)))
    for j in range(up):
        f += [(j * around + i, j * around + (i + 1) % around, (j + 1) * around + (i + 1) % around, (j + 1) * around + i) for i in range(around)]
    f.append(tuple(reversed(range(around))))
    shell = lambda p: mix(mix(deep, moss, step(.065, .125, p.z)), lime, step(.14, .215, p.z + p.y * .12))
    c.piece(v, f, shell, BODY)
    c.pipe([((0, .075, .172), .004), ((0, .02, .220), .005), ((0, -.045, .234), .005), ((0, -.125, .208), .005), ((0, -.188, .100), .004)], deep, BODY, 5)
    c.orb((0, -.03, .070), (.112, .148, .054), tan, BODY, 2)
    c.orb((0, .092, .102), (.104, .062, .086), lambda p: mix(deep, moss, step(.05, .12, p.z)), BODY, 2)
    c.pivot[HEAD] = Vector((0, .12, .085))
    c.orb((0, .166, .084), (.077, .052, .056), lambda p: mix(moss, lin("#C6DE96"), step(.05, .10, p.z)), HEAD, 2)
    c.both(lambda s: c.pipe([((s * .026, .185, .128), .007), ((s * .038, .202, .154), .006), ((s * .054, .216, .168), .011)], lin("#A3AE78"), HEAD, 5))
    for y, z, q in ((.018, .226, .023), (-.045, .239, .021), (-.105, .224, .017)):
        c.dome((0, y, z - .006), (0, 0, 1), q, q * .95, gold, BEAD)
    c.eyes(.045, .209, .090, .0140, "#FFD46E", .45)
    for (left, right), y, lean in (((FL, FR), .085, .035), ((ML, MR), -.02, -.005), ((BL, BR), -.115, -.045)):
        for part, s in ((left, -1), (right, 1)):
            c.pivot[part] = Vector((s * .08, y, .07))
            c.pipe([((s * .080, y, .066), .015), ((s * .132, y + lean * .5, .064), .017), ((s * .147, y + lean * .85, .028), .015), ((s * .156, y + lean * 1.2, .010), .013)], bark, part, 5)
    c.save(None, {"stride": .16, "swing": .5, "speed": .16, "graze": .3, "radius": .2, "drop": .045, "doze": .12, "six": 1.0}, size=256)


def frog():
    c = Creature("frog", 1400, .009, 7)
    c.ball((0, -.01, .095), (.135, .155, .088))
    c.ball((0, .085, .130), (.125, .095, .072), HEAD)
    c.both(lambda s: c.ball((s * .078, .085, .178), (.042, .042, .040), HEAD))
    c.pivot[HEAD] = Vector((0, .05, .11))
    for part, s in ((FL, -1), (FR, 1)):
        c.pivot[part] = Vector((s * .098, .068, .068))
        c.tube([((s * .096, .066, .070), .028), ((s * .116, .114, .028), .024)], part)
        c.ball((s * .116, .138, .018), (.034, .042, .024), part)
    for part, s in ((BL, -1), (BR, 1)):
        c.pivot[part] = Vector((s * .118, -.058, .080))
        c.tube([((s * .118, -.058, .080), .050), ((s * .152, -.064, .058), .044), ((s * .140, -.092, .036), .032)], part)
        c.ball((s * .144, -.054, .024), (.036, .048, .026), part)
    moss, leaf, belly, spot, blush = (lin(h) for h in ("#6B935E", "#8FB573", "#F4ECC6", "#4F7349", "#E8A695"))

    def paint(p, n, part):
        base = mix(belly, mix(moss, leaf, step(-.1, .55, n.z)), step(-.12, .24, n.z + (p.z - .07) * 3.0))
        if n.z > .35 and p.y < .07:
            d1 = math.hypot((abs(p.x) - .052) / .034, (p.y + .045) / .036)
            d2 = math.hypot(p.x / .028, (p.y + .105) / .028)
            base = mix(base, spot, max(step(1.0, .65, d1), step(1.0, .65, d2)) * .72)
        if part == HEAD and p.y > .11:
            k = step(.045, .010, (Vector((abs(p.x), p.y, p.z)) - Vector((.095, .155, .125))).length)
            base = mix(base, blush, k * .48)
            smile = abs(p.z - (.116 + .010 * (p.x / .075) ** 2))
            taper = max(0.08, 1.0 - (abs(p.x) / .076) ** 2)
            mouth = step(.0065 * taper, .0018 * taper, smile) * step(.076, .064, abs(p.x)) * step(.135, .155, p.y)
            base = mix(base, lin("#3B5436"), mouth * .92)
        return base

    c.eyes(.080, .122, .195, .020, "#E5B04D", .42)
    c.save(paint, {"stride": .28, "swing": .35, "speed": .45, "graze": .15, "radius": .22, "drop": .02, "doze": .2, "hop": 1.0}, {HEAD: .08}, size=512)


def tadpole():
    c = Creature("tadpole", 360, .005, 5)
    c.ball((0, .048, .048), (.038, .048, .034))
    dark, olive, tail_c = (lin(h) for h in ("#6B8060", "#8DA37D", "#AFC29F"))
    plume_blade(c, (0, .015, .048), (0, -.165, .048), (1, 0, 0), .024, olive, tail_c, TAIL, lambda p: max(0.0, min(1.0, (.015 - p.y) / .18)), 0.0, .005)
    c.pivot[TAIL] = Vector((0, .015, .048))
    c.eyes(.024, .080, .058, .0085, "#080604", .55)

    def paint(p, n, part):
        return mix(olive, dark, step(-.2, .75, n.z))

    c.save(paint, {"stride": 1.0, "swing": 0, "speed": .55, "graze": 0, "radius": .1, "beat": 3.0}, {TAIL: .18}, size=128)


def portraits():
    scene = bpy.context.scene
    x = 0.0
    for o in list(scene.objects):
        if o.type != "MESH":
            continue
        width = max(.5, o.dimensions.y + .25)
        o.location = (0, x + width / 2, 0)
        x += width
    m = bpy.data.materials["zone_creature"]
    m.use_nodes = True
    a = m.node_tree.nodes.new("ShaderNodeVertexColor")
    a.layer_name = "Col"
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 1
    m.node_tree.links.new(a.outputs[0], b.inputs["Base Color"])
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.6
    sun.rotation_euler = (.7, .5, .4)
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("w")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.62, .72, .8, 1)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = x + .3
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "BLENDER_EEVEE_NEXT"
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1900, 620
    for name, at, aim in (("side", (14, x / 2, 1.0), (0, x / 2, .95)), ("front", (9, x / 2 + 9, 4.5), (0, x / 2, .8))):
        cam.location = at
        cam.rotation_euler = (Vector(aim) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(HERE, "renders", name + ".png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    makers = {"sheep": sheep, "deer": deer, "fox": fox, "bear": bear, "penguin": penguin, "crane": lambda: crane(False), "crane_fly": lambda: crane(True),
              "bird": bird, "butterfly": butterfly, "owl": owl, "owl_fly": owl_fly, "beetle": beetle, "frog": frog, "tadpole": tadpole}
    ledger = os.path.join(OUT, "creatures.json")
    if names and os.path.exists(ledger):
        with open(ledger, encoding="utf-8") as fh:
            book.update(json.load(fh))
    for name in names or makers:
        makers[name]()
    with open(ledger, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(book, fh, indent=1)
    if not names:
        portraits()
