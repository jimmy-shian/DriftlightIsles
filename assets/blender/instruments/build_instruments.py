import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "models", "instruments")
TAU = math.tau
WOOD, WOOD_LIGHT, WOOD_DARK = "#E3B684", "#F7DDB2", "#9A7250"
ROPE, ROPE_DARK = "#F0E2C0", "#B79A72"
STONE, STONE_LIGHT, STONE_WARM = "#BCC6AE", "#F0EEDA", "#D6D3B8"
STONE_SIDE = "#9C9890"
BAMBOO, BAMBOO_LIGHT, BAMBOO_DARK = "#C3CB92", "#E2E0B4", "#95A46C"
CORAL, HOLLOW, CLOTH, CLOTH_DARK = "#D98A6C", "#5B4A3C", "#F4E9D2", "#D3C2A8"


def linear(text):
    out = []
    for i in (1, 3, 5):
        c = int(text[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return Vector(out)


def mix(a, b, k):
    k = max(0.0, min(1.0, k))
    return linear(a).lerp(linear(b), k)


def octant(n):
    x, y, z = n.x, n.z, -n.y
    s = abs(x) + abs(y) + abs(z) or 1
    x, y, z = x / s, y / s, z / s
    if z < 0:
        x, y = (1 - abs(y)) * (1 if x >= 0 else -1), (1 - abs(x)) * (1 if y >= 0 else -1)
    return x * .5 + .5, y * .5 + .5


class Part:
    def __init__(self):
        self.v, self.f, self.c, self.n = [], [], [], []

    def add(self, verts, faces, colors, normals):
        base = len(self.v)
        self.v += [tuple(p) for p in verts]
        self.f += [tuple(i + base for i in f) for f in faces]
        self.c += colors
        self.n += normals

    def solid(self, bm, paint, bevel=0.0, segments=2):
        bm.normal_update()
        if bevel:
            edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.4]
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=segments, profile=0.5, affect="EDGES", clamp_overlap=True)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.normal_update()
        weighted = []
        for v in bm.verts:
            total = Vector()
            for f in v.link_faces:
                total += f.normal * f.calc_area()
            weighted.append(total.normalized())
        bm.verts.index_update()
        verts = [v.co.copy() for v in bm.verts]
        faces = [tuple(v.index for v in f.verts) for f in bm.faces]
        colors = [[paint(v.co, f.normal, f.calc_area()) for v in f.verts] for f in bm.faces]
        normals = [[weighted[v.index] for v in f.verts] for f in bm.faces]
        self.add(verts, faces, colors, normals)
        bm.free()

    def tube(self, path, radii, sides, paint, squash=1.0, closed=True):
        path = [Vector(p) for p in path]
        side = None
        verts, normals, faces, colors = [], [], [], []
        for j, p in enumerate(path):
            d = (path[min(j + 1, len(path) - 1)] - path[max(j - 1, 0)]).normalized()
            if side is None:
                side = d.cross(Vector((0, 1, 0)) if abs(d.y) < .9 else Vector((1, 0, 0))).normalized()
            side = (side - d * side.dot(d)).normalized()
            other = d.cross(side)
            for i in range(sides):
                a = TAU * i / sides
                out = side * math.cos(a) + other * math.sin(a) * squash
                verts.append(p + out * radii[j])
                normals.append(out.normalized())
        for j in range(len(path) - 1):
            for i in range(sides):
                k = (i + 1) % sides
                quad = (j * sides + i, j * sides + k, (j + 1) * sides + k, (j + 1) * sides + i)
                faces.append(quad)
                colors.append([paint(j if q < 2 else j + 1, i, len(path)) for q in range(4)])
        corner = [[normals[i] for i in f] for f in faces]
        if closed:
            for start, flip, way in ((0, True, path[0] - path[1]), ((len(path) - 1) * sides, False, path[-1] - path[-2])):
                ring = tuple(range(start, start + sides))
                faces.append(tuple(reversed(ring)) if flip else ring)
                colors.append([paint(0 if flip else len(path) - 1, i, len(path)) for i in range(sides)])
                corner.append([way.normalized()] * sides)
        self.add(verts, faces, colors, corner)

    def ring(self, matrix, major, minor, paint, around=20, sides=6, squash=1.0):
        verts, normals, faces, colors = [], [], [], []
        for i in range(around):
            a = TAU * i / around
            for j in range(sides):
                b = TAU * j / sides
                n = Vector((math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)))
                p = Vector((math.cos(a) * (major + minor * math.cos(b)), math.sin(a) * (major + minor * math.cos(b)), minor * squash * math.sin(b)))
                verts.append(matrix @ p)
                normals.append((matrix.to_3x3() @ n).normalized())
        for i in range(around):
            for j in range(sides):
                k, m = (i + 1) % around, (j + 1) % sides
                f = (i * sides + j, k * sides + j, k * sides + m, i * sides + m)
                faces.append(f)
                colors.append([paint(q // sides, q % sides) for q in f])
        self.add(verts, faces, colors, [[normals[i] for i in f] for f in faces])

    def save(self, name, location=(0, 0, 0)):
        for k, f in enumerate(self.f):
            pts = [Vector(self.v[i]) for i in f]
            around = Vector()
            for i in range(len(pts)):
                around += pts[i].cross(pts[(i + 1) % len(pts)])
            if around.dot(sum(self.n[k], Vector())) < 0:
                self.f[k] = tuple(reversed(f))
                self.c[k] = list(reversed(self.c[k]))
                self.n[k] = list(reversed(self.n[k]))
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.v, [], self.f)
        data = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER").data
        custom = []
        for poly in me.polygons:
            poly.use_smooth = True
            for k, i in enumerate(poly.loop_indices):
                data[i].color = (*self.c[poly.index][k], 1.0)
                custom.append(self.n[poly.index][k])
        uv = me.uv_layers.new(name="ink")
        smooth = [Vector() for _ in me.vertices]
        for poly in me.polygons:
            for v in poly.vertices:
                smooth[v] += poly.normal * poly.area
        for loop in me.loops:
            n = smooth[loop.vertex_index]
            u, v = octant(n.normalized() if n.length > 0 else Vector((0, 0, 1)))
            uv.data[loop.index].uv = (u, 1 - v)
        me.normals_split_custom_set(custom)
        me.materials.append(bpy.data.materials.get("zone_surface") or bpy.data.materials.new("zone_surface"))
        me.color_attributes.active_color = me.color_attributes["Col"]
        o = bpy.data.objects.new(name, me)
        o.location = location
        bpy.context.scene.collection.objects.link(o)
        print("PART", name, sum(len(p.vertices) - 2 for p in me.polygons))
        return o


def wood_paint(co, n, area):
    low = 1 - max(0.0, min(1.0, co.z / 0.5))
    base = mix(WOOD, WOOD_DARK, 0.28 * low * low)
    if n.z > 0.5:
        base = base.lerp(linear(WOOD_LIGHT), 0.65)
    elif area < 0.0009:
        base = base.lerp(linear(WOOD_LIGHT), 0.5)
    if abs(n.x) > 0.8:
        base = base.lerp(linear("#A98A5C"), 0.4)
    if n.z < -0.5:
        base = base.lerp(linear(WOOD_DARK), 0.5)
    return base


def beam(part, size, at, turn=0.0, bevel=0.009):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    m = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Y") @ Matrix.Diagonal((*size, 1))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    part.solid(bm, wood_paint, bevel)


def grain(part, x0, z0, x1, z1, y, width=0.0032):
    a, b = Vector((x0, y, z0)), Vector((x1, y, z1))
    d = (b - a).normalized()
    s = Vector((-d.z, 0, d.x)) * width * .5
    m = (a + b) * .5
    verts = [a, m + s, b, m - s]
    normal = Vector((0, -1, 0))
    face = (0, 3, 2, 1)
    if (verts[3] - verts[0]).cross(verts[2] - verts[0]).y > 0:
        face = (0, 1, 2, 3)
    part.add(verts, [face], [[linear(WOOD_DARK)] * 4], [[normal] * 4])


def rope(dark=0.35):
    return lambda j, i, *rest: mix(ROPE, ROPE_DARK, dark if (i + j) % 3 == 0 else 0.0)


def flat(color):
    return lambda *rest: linear(color)


def build_chime():
    frame = Part()
    for s in (-1, 1):
        x = 0.37 * s
        beam(frame, (0.088, 0.075, 0.80), (x, 0, 0.47))
        beam(frame, (0.118, 0.32, 0.055), (x, 0, 0.058))
        for y in (-0.115, 0.115):
            beam(frame, (0.112, 0.09, 0.05), (x, y, 0.025))
        for k, (z0, z1, dx) in enumerate(((0.16, 0.34, -0.018), (0.30, 0.55, 0.014), (0.58, 0.68, -0.006), (0.12, 0.2, 0.02))):
            grain(frame, x + dx * s, z0, x + dx * s + 0.003, z1, -0.0382)
    beam(frame, (0.94, 0.062, 0.088), (0, 0.0, 0.742))
    for x0, x1, dz in ((-0.29, -0.12, 0.014), (-0.22, -0.09, -0.016), (0.10, 0.30, 0.004), (0.13, 0.22, -0.02), (-0.45, -0.42, 0.01), (0.425, 0.455, -0.008)):
        grain(frame, x0, 0.742 + dz, x1, 0.744 + dz, -0.0317)
    for k in range(4):
        m = Matrix.Translation(((k - 1.5) * 0.023, 0, 0.742)) @ Matrix.Rotation(0.05 * (k - 1.5), 4, "Y")
        loop = [(0, -0.041, -0.053), (0, -0.041, 0.053), (0, 0.041, 0.053), (0, 0.041, -0.053), (0, -0.041, -0.053)]
        path = []
        for i in range(4):
            a, b = Vector(loop[i]), Vector(loop[i + 1])
            path += [m @ a.lerp(b, t) for t in (0.12, 0.5, 0.88)]
        path.append(path[0])
        frame.tube(path, [0.0115] * len(path), 6, rope(), closed=False)
    a = frame.save("frame")

    pivot = Vector((0, 0, 0.70))
    stone = Part()
    left, right, top, bottom, arm, leg = -0.225, 0.225, 0.555, 0.175, 0.40, 0.062
    outline = [(left, top), (right, top), (right, bottom), (leg, bottom), (leg, arm - 0.035), (leg - 0.035, arm), (left, arm)]
    bm = bmesh.new()
    front = [bm.verts.new((x, -0.034, z)) for x, z in outline]
    back = [bm.verts.new((x, 0.034, z)) for x, z in outline]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(len(outline)):
        k = (i + 1) % len(outline)
        bm.faces.new((front[i], back[i], back[k], front[k]))
    bands = ((Vector((0.1, 0, 0.27)), Vector((0.55, 0, -1))), (Vector((0.0, 0, 0.45)), Vector((0.7, 0, -1))), (Vector((-0.06, 0, 0.5)), Vector((0.8, 0, -1))))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    edges = [e for e in bm.edges if e.calc_face_angle(0) > 0.4]
    bmesh.ops.bevel(bm, geom=edges, offset=0.016, segments=3, profile=0.5, affect="EDGES", clamp_overlap=True)
    for at, normal in bands:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=normal)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])

    def stone_paint(co, n, area):
        return linear(STONE)

    bm.normal_update()
    weights = {}
    for v in bm.verts:
        total = Vector()
        for f in v.link_faces:
            total += f.normal * f.calc_area()
        weights[v] = total.normalized()
    bm.verts.index_update()
    verts, faces, colors, normals = [v.co - pivot for v in bm.verts], [], [], []
    for f in bm.faces:
        c = f.calc_center_median()
        if abs(f.normal.y) > 0.9:
            level = sum((c - at).dot(normal) > 0 for at, normal in bands)
            tone = [mix(STONE, STONE_WARM, 0.75), linear(STONE), mix(STONE, STONE_LIGHT, 0.45), mix(STONE, "#A6B49C", 0.55)][level]
        elif f.normal.z > 0.35:
            tone = linear(STONE_LIGHT)
        elif f.normal.x > 0.5:
            tone = linear(STONE_SIDE)
        else:
            tone = mix(STONE, STONE_LIGHT, 0.35)
        faces.append(tuple(v.index for v in f.verts))
        colors.append([tone] * len(f.verts))
        normals.append([weights[v] for v in f.verts])
    stone.add(verts, faces, colors, normals)
    bm.free()
    for x in (-0.145, 0.145):
        for y, way in ((-0.0352, -1), (0.0352, 1)):
            center = Vector((x, y, 0.505)) - pivot
            ring = [center + Vector((math.cos(TAU * i / 14) * 0.021 * -way, 0, math.sin(TAU * i / 14) * 0.021)) for i in range(14)]
            stone.add(ring, [tuple(range(14))], [[linear("#5E6660")] * 14], [[Vector((0, way, 0))] * 14])
            if (ring[1] - ring[0]).cross(ring[2] - ring[1]).y * way < 0:
                stone.f[-1] = tuple(reversed(stone.f[-1]))
        s = -1 if x < 0 else 1
        for y in (-1, 1):
            path = [Vector((x, 0.030 * y, 0.503)), Vector((x + 0.003 * s, 0.046 * y, 0.520)), Vector((x, 0.030 * y, 0.566)), Vector((0.052 * s, 0.018 * y, 0.70))]
            stone.tube([p - pivot for p in path], [0.0085, 0.0095, 0.0085, 0.008], 6, rope())
        m = Matrix.Translation(Vector((x - 0.004 * s, 0, 0.578)) - pivot) @ Matrix.Rotation(0.62 * -s, 4, "Y")
        for k in (-0.5, 0.5):
            stone.ring(m @ Matrix.Translation((0, 0, k * 0.014)), 0.027, 0.0085, rope(), 12, 6)
    b = stone.save("stone", pivot)

    mallet = Part()
    shaft = [(0, 0, 0.0), (0, 0, 0.012), (0, 0, 0.09), (0, 0, 0.17), (0, 0, 0.27)]
    mallet.tube(shaft, [0.013, 0.017, 0.0185, 0.015, 0.012], 10, lambda j, i, n: mix(WOOD_LIGHT, WOOD, 0.35 + 0.65 * (i % 3 == 0)))
    for z, r in ((0.026, 0.018), (0.036, 0.0185), (0.046, 0.019)):
        mallet.ring(Matrix.Translation((0, 0, z)), r, 0.0055, flat(CORAL), 12, 5)
    mallet.tube([(0, 0, 0.232), (0, 0, 0.246), (0, 0, 0.262)], [0.034, 0.027, 0.019], 12, lambda j, i, n: mix(CLOTH, CLOTH_DARK, (i % 2) * 0.7), closed=False)
    for z, r in ((0.262, 0.021), (0.272, 0.023), (0.282, 0.026)):
        mallet.ring(Matrix.Translation((0, 0, z)), r, 0.0065, flat(CORAL), 14, 5)
    profile = [(0.024, 0.282), (0.047, 0.302), (0.060, 0.332), (0.058, 0.362), (0.040, 0.388), (0.018, 0.400), (0.002, 0.402)]
    mallet.tube([(0, 0, z) for r, z in profile], [r for r, z in profile], 14, lambda j, i, n: mix(CLOTH, CLOTH_DARK, (0.6 if i % 2 else 0.1) * max(0, 1 - j / 3)), closed=False)
    loop = [Vector((math.sin(t) * 0.022, 0, -0.033 - math.cos(t) * -0.034)) for t in [TAU * i / 12 for i in range(13)]]
    mallet.tube(loop, [0.005] * 13, 5, rope(), closed=False)
    c = mallet.save("mallet", (0, 0, 0))
    return [a, b, c]


def build_flute():
    body = Part()
    radius, start, end = 0.037, -0.20, 0.64
    sides = 24
    turn = math.radians(38)
    streak = [0.0, 0.5, 0.15, 0.75, 0.3, 0.0, 0.6, 0.2]

    def bamboo(j, i, n):
        base = mix(BAMBOO, BAMBOO_LIGHT, streak[(i * 5) % 8])
        return base.lerp(linear(BAMBOO_DARK), 0.32 if (i * 7) % 11 == 0 else 0.0)

    cuts = [start, start + 0.004, -0.10, 0.0, 0.106, 0.114, 0.12, 0.126, 0.134, 0.3, 0.45, end - 0.004, end]
    radii = [radius - 0.003] + [radius] * 4 + [radius + 0.003, radius + 0.0045, radius + 0.003] + [radius] * 4 + [radius - 0.003]
    body.tube([(x, 0, 0) for x in cuts], radii, sides, bamboo, closed=False)
    for x, way in ((start, -1), (end, 1)):
        spin = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.pi / 2 * way, 4, "Y")
        outer = [spin @ Vector((math.cos(TAU * i / sides) * (radius - 0.003), math.sin(TAU * i / sides) * (radius - 0.003), 0)) for i in range(sides)]
        inner = [spin @ Vector((math.cos(TAU * i / sides) * 0.024, math.sin(TAU * i / sides) * 0.024, 0)) for i in range(sides)]
        deep = [spin @ Vector((math.cos(TAU * i / sides) * 0.022, math.sin(TAU * i / sides) * 0.022, -0.05)) for i in range(sides)]
        normal = Vector((way, 0, 0))
        for i in range(sides):
            k = (i + 1) % sides
            body.add([outer[i], outer[k], inner[k], inner[i]], [(0, 1, 2, 3)], [[linear("#EADFB4")] * 4], [[normal] * 4])
            into = [(-(p - Vector((p.x, 0, 0)))).normalized() for p in (inner[i], inner[k])]
            body.add([inner[i], inner[k], deep[k], deep[i]], [(0, 1, 2, 3)], [[mix(HOLLOW, "#A98A5C", 0.5)] * 2 + [linear(HOLLOW)] * 2], [[into[0], into[1], into[1], into[0]]])
        body.add(deep, [tuple(range(sides))], [[linear(HOLLOW)] * sides], [[normal] * sides])
    for x in (-0.150, -0.137, -0.124, 0.505, 0.525, 0.538, 0.551, 0.564):
        body.ring(Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"), radius + 0.003, 0.0068, rope(0.5), 24, 6)

    def hole(x, long, wide):
        rings = ((1.32, 0.0012, "#8F8A5A"), (1.0, 0.0022, HOLLOW))
        for grow, lift, color in rings:
            center = None
            points, normals = [], []
            for i in range(16):
                a = TAU * i / 16
                across = math.sin(a) * wide * grow / radius
                ang = turn + across
                n = Vector((0, -math.cos(ang), math.sin(ang)))
                points.append(Vector((x + math.cos(a) * long * grow, 0, 0)) + n * (radius + lift))
                normals.append(n)
            n = Vector((0, -math.cos(turn), math.sin(turn)))
            points.append(Vector((x, 0, 0)) + n * (radius + lift + 0.0005))
            normals.append(n)
            faces = [(16, i, (i + 1) % 16) for i in range(16)]
            f = faces[0]
            if (points[f[1]] - points[f[0]]).cross(points[f[2]] - points[f[0]]).dot(n) < 0:
                faces = [tuple(reversed(q)) for q in faces]
            body.add(points, faces, [[linear(color)] * 3 for _ in faces], [[normals[i] for i in q] for q in faces])

    hole(0.0, 0.030, 0.0155)
    for k in range(5):
        hole(0.185 + k * 0.066, 0.0145, 0.0125)
    a = body.save("flute")

    knot = Vector((0.531, -0.045, -0.005))
    tassel = Part()
    for s in (-1, 1):
        loop = [Vector((s * (0.012 + 0.034 * math.sin(math.pi * t)), -0.004, -0.018 - 0.030 * math.sin(TAU * t) * 0.6 - 0.02 * math.sin(math.pi * t))) for t in [i / 8 for i in range(9)]]
        tassel.tube(loop, [0.0052] * 9, 6, rope(), closed=False)
        hang = [Vector((s * 0.006, 0, -0.02)), Vector((s * 0.014, -0.003, -0.06)), Vector((s * 0.027, 0, -0.105 - 0.012 * s))]
        tassel.tube(hang, [0.0052] * 3, 6, rope(), closed=False)
        end_at = hang[-1]
        profile = [(0.004, 0.006), (0.0145, -0.002), (0.0165, -0.012), (0.0125, -0.022), (0.0125, -0.036), (0.018, -0.052), (0.027, -0.090), (0.034, -0.128), (0.030, -0.134)]
        lean = Vector((s * 0.12, 0, 1))

        def hair(j, i, n):
            if j in (3, 4):
                return linear(CORAL)
            return mix(CLOTH, ROPE_DARK, 0.55 if i % 2 and j > 4 else 0.0)

        tassel.tube([end_at + Vector((-lean.x * z, 0, z)) for r, z in profile], [r for r, z in profile], 14, hair, squash=0.8)
    bead = [(0.002, 0.012), (0.012, 0.006), (0.015, -0.008), (0.012, -0.022), (0.002, -0.028)]
    tassel.tube([(0, -0.004, z) for r, z in bead], [r for r, z in bead], 8, rope(0.2), closed=False)
    b = tassel.save("tassel", knot)
    return [a, b]


def export(name, objects):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT")


def fix_winding(objects):
    for o in objects:
        me = o.data
        flips = 0
        for poly in me.polygons:
            want = Vector()
            for i in poly.loop_indices:
                want += me.corner_normals[i].vector
            if want.dot(poly.normal) < 0:
                flips += 1
        print("WINDING", o.name, flips, len(me.polygons))


bpy.ops.wm.read_factory_settings(use_empty=True)
os.makedirs(OUT, exist_ok=True)
for name, make in (("stone_chime", build_chime), ("wind_flute", build_flute)):
    made = make()
    fix_winding(made)
    export(name, made)
