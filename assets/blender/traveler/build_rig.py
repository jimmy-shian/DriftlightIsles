import argparse
import ast
import importlib
import json
import math
import sys
from functools import partial
from pathlib import Path

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2] / "game/assets/models/traveler"
TEAM = Path.home() / ".gemini/antigravity/brain/48a27cd9-7df6-4a7e-8e2c-d442cb2cfa3a/scratch/codex_team"
OUTFITS = ("dawn", "meadow", "starlight")
sys.path.insert(0, str(HERE))


def paint():
    from PIL import Image

    for outfit in OUTFITS:
        atlas = importlib.import_module("atlas_" + outfit)
        path = OUT / f"traveler_{outfit}.png"
        atlas.paint(str(path))
        with Image.open(path) as image:
            image.load()
            if image.size != (1024, 1024) or image.format != "PNG":
                raise ValueError(path)
            for row, colors in ((994, atlas.PALETTE), (958, getattr(atlas, "SWATCHES", {}))):
                for index, code in enumerate(colors.values()):
                    if image.getpixel((112 * index + 56, row))[:3] != tuple(bytes.fromhex(code)):
                        raise ValueError((path, code))
            print("PNG", path.name, "1024x1024")


def atlas_data(outfit):
    source = (HERE / f"atlas_{outfit}.py").read_text(encoding="utf-8-sig")
    data = {}
    for stmt in ast.parse(source).body:
        if not isinstance(stmt, ast.Assign) or not isinstance(stmt.targets[0], ast.Name):
            continue
        key = stmt.targets[0].id
        if key == "BANDS":
            data[key] = ast.literal_eval(stmt.value)
        elif key in ("PALETTE", "SWATCHES"):
            data[key] = {kw.arg: ast.literal_eval(kw.value) for kw in stmt.value.keywords}
    return data["BANDS"], data["PALETTE"], data.get("SWATCHES", {})


def weights(kind, p):
    if kind in ("head", "eye", "mouth", "fold"):
        return {"head": 1.0}
    if kind in ("halo", "halo_edge", "spark"):
        return {"halo": 1.0}
    if kind == "boot":
        return {"foot_l" if p.x < 0 else "foot_r": 1.0}
    if kind in ("gem", "collar"):
        return {"chest": 1.0}
    if kind in ("capelet", "back_star"):
        fall = traveler.smooth(.965, .72, p.z)
        r = math.hypot(p.x, p.y) or 1.0
        side = .62 * fall * (p.x / r) ** 2
        back = .42 * fall * max(0.0, p.y / r) ** 2
        tail = back * traveler.smooth(0.84, 0.70, p.z)
        return {"cape_l" if p.x < 0 else "cape_r": side, "cape_b": back - tail, "cape_tail": tail, "chest": 1 - side - back}
    rest = 1.0
    low = 1 - traveler.smooth(0.18, 0.62, p.z)
    high = traveler.smooth(0.55, 0.85, p.z)
    out = {}
    out["chest"] = rest * high
    out["hips"] = rest * (1 - high) * (1 - low)
    swing = rest * (1 - high) * low
    r = math.hypot(p.x, p.y) or 1.0
    nx, ny = p.x / r, p.y / r
    share = {"hem_l": max(0, -nx) ** 2, "hem_r": max(0, nx) ** 2, "hem_f": max(0, -ny) ** 2, "hem_b": max(0, ny) ** 2}
    for name, value in share.items():
        out[name] = swing * value
    return out


def robe(a, t, offset=0, *, outfit=None):
    cfg = SPEC["robe"]
    side, c = math.sin(a), math.cos(a)
    flare = traveler.smooth(.58, 1, t)
    bell = .024 * flare * (1 - .14 * c ** 2)
    r = cfg["r_top"] + cfg["r_span"] * t - cfg["r_curve"] * t ** 3 / 2 + bell
    r += .005 * (1 + math.cos(6 * a)) * t ** 2 + offset
    z = cfg["z_top"] - cfg["z_span"] * t
    hem = cfg["hem_side_lift"] * side ** 2 - cfg["hem_center_dip"] * c ** 2 - .020
    if outfit == "dawn":
        hem += .030 * side ** 2
    elif outfit == "meadow":
        hem += .010 + .015 * side ** 2
    z += flare * hem
    return Vector((r * side, -r * (cfg["y_scale"] - .042 * c) * c, z + .30 * offset))


def shoulder(a, t, offset=0, *, dawn=False):
    cfg = SPEC["capelet"]
    front, back = max(0, math.cos(a)), max(0, -math.cos(a))
    if dawn:
        base, lapel, notch, tail, reach = .168, .026, .122, .086, .016
    else:
        base, lapel, notch, tail, reach = cfg["drop_base"], cfg["drop_front"], .142, .124, .044
    drop = base + lapel * front - notch * front ** 11
    drop += tail * back * (1 - abs(math.sin(a)))
    span = cfg["r_span"] + .018 - .082 * front ** 11 + reach * back ** 4
    r = cfg["r_top"] + span * t + .012 * math.sin(math.pi * t) + offset
    return Vector((r * math.sin(a), -cfg["y_scale"] * r * math.cos(a), cfg["z_top"] - drop * t + .34 * offset))


def sphere(a, t, *, outfit=None):
    cfg = SPEC["head"]
    z = math.cos(math.pi * t)
    r = math.sin(math.pi * t)
    front = r * math.cos(a)
    pad = cfg["front_pad"] * traveler.smooth(.43, .78, front - .155 * z)
    crown = .018 if outfit == "dawn" else .016
    height = cfg["center_z"] + cfg["rz"] * z + crown * max(0, z) ** 2
    return Vector((cfg["rx"] * r * math.sin(a), -cfg["ry"] * front + pad, height))


def shell(bands, swatch, kind, point, n, steps, lining=()):
    top, bottom = bands[kind]
    globe = kind == "head"
    inset = SPEC["robe"]["lining_offset"] if kind == "robe" else -.014
    rows = [(t, 0) for t in steps]
    if kind == "robe":
        rows.append((1, inset * .3))
    rows.extend((t, inset) for t in lining)
    shape = Shape()
    shape.skin_points = []
    shape.uv = []
    for t, offset in rows:
        for i in range(n):
            a = math.tau * (i / n - .25)
            shape.v.append(point(a, t) if globe else point(a, t, offset))
            if kind == "robe" and offset == inset:
                shape.v[-1].z -= (.004 + .020 * math.sin(a) ** 4) * traveler.smooth(.85, 1, t)
            shape.skin_points.append(point(a, t))

    def uv(i, t):
        return ((10 + 1004 * i / n) / 1024, 1 - (top + (bottom - top) * t) / 1024)

    for j in range(len(rows) - 1):
        for i in range(n):
            a, b = j * n + i, j * n + (i + 1) % n
            shape.f.append((b, a, a + n, b + n))
            if j < len(steps) - 1:
                shape.c.append("cream")
                shape.uv.extend((uv(i + 1, steps[j]), uv(i, steps[j]), uv(i, steps[j + 1]), uv(i + 1, steps[j + 1])))
            else:
                color = "gold" if j == len(steps) - 1 else "lavender"
                shape.c.append(color)
                shape.uv.extend([swatch(color)] * 4)
    if globe:
        for t, j in ((0, 0), (1, len(rows) - 1)):
            pole = len(shape.v)
            shape.v.append(point(0, t))
            shape.skin_points.append(shape.v[-1])
            for i in range(n):
                a, b = j * n + i, j * n + (i + 1) % n
                shape.f.append((pole, a, b) if not t else (pole, b, a))
                shape.c.append("cream")
                shape.uv.extend((uv(i + .5, t), uv(i + t, steps[j]), uv(i + 1 - t, steps[j])))
    return shape


def jewel():
    shape = Shape()
    shape.v.append((0, -.285, .978))
    for size, depth in ((.64, .028), (.83, .018), (.91, .014), (1, .009), (.94, -.016)):
        for i in range(16):
            a = math.tau * i / 16
            k = size / (abs(math.cos(a)) ** 1.05 + abs(math.sin(a)) ** 1.05) ** (1 / 1.05)
            z = .080 * k * math.sin(a)
            shape.v.append((.058 * k * math.cos(a), -.247 - depth + .49 * z, .978 + z))
    for i in range(16):
        a, b = i + 1, (i + 1) % 16 + 1
        shape.f.append((0, a, b))
        shape.c.append("gold_light")
        for j, color in enumerate(("gold", "amber", "edge", "amber")):
            k = 16 * j
            shape.f.append((a + k, a + k + 16, b + k + 16, b + k))
            shape.c.append(color)
    shape.f.append(tuple(range(80, 64, -1)))
    shape.c.append("amber")
    return shape


def build(stage, outfit, props):
    bands, palette, extras = atlas_data(outfit)
    stage.pal.update({name: linear(chr(35) + value) for name, value in {**palette, **extras}.items()})

    def swatch(color):
        colors, v = (palette, 30) if color in palette else (extras, 66)
        return ((list(colors).index(color) * 112 + 56) / 1024, v / 1024)

    body = []

    def put(name, shape, material="cloth", transform=None, smooth=True):
        mesh = stage.mesh(name, shape, zone.surface(zone.SURFACES.get(material, "zone_surface")), smooth=smooth)
        layer = mesh.uv_layers.new(name="dawn")
        coords = getattr(shape, "uv", None)
        if coords is not None and len(coords) != len(mesh.loops):
            raise ValueError(name)
        for face in mesh.polygons:
            for li in face.loop_indices:
                layer.data[li].uv = coords[li] if coords is not None else swatch(shape.c[face.index])
        body.append((stage.place(mesh, transform), getattr(shape, "skin_points", None)))

    n = 80
    cloth = SPEC["robe"]
    cap_t = cloth["cap_t"]
    robe_point = partial(robe, outfit=outfit)
    put("robe", shell(bands, swatch, "robe", robe_point, n, [i / 14 for i in range(15)], [1, .94, .85, .74, .60, cap_t]))
    angles = [math.tau * (i / n - .25) for i in range(n)]
    cap_verts = [(0, 0, cloth["cap_z"] + .18)]
    cap_skins = [Vector(cap_verts[0])]
    cap_faces = []
    cap_colors = []
    for ring_t, lift_z, shrink in ((cap_t, 0.0, 1.0), (cap_t - .04, .06, .74), (cap_t - .08, .125, .44)):
        for a in angles:
            p0 = robe_point(a, ring_t, cloth["lining_offset"])
            cap_verts.append((p0.x * shrink, p0.y * shrink, p0.z + lift_z))
            cap_skins.append(robe_point(a, ring_t))
    for i in range(n):
        j = (i + 1) % n
        cap_faces.append((1 + j, 1 + i, 1 + n + i, 1 + n + j))
        cap_colors.append("lavender")
        cap_faces.append((1 + n + j, 1 + n + i, 1 + 2 * n + i, 1 + 2 * n + j))
        cap_colors.append("lavender")
        cap_faces.append((0, 1 + 2 * n + j, 1 + 2 * n + i))
        cap_colors.append("lavender")
    cap = Shape().add(cap_verts, cap_faces, cap_colors)
    cap.skin_points = cap_skins
    put("cap", cap)
    cape_point = partial(shoulder, dawn=True) if outfit == "dawn" else shoulder
    put("capelet", shell(bands, swatch, "capelet", cape_point, n, [i / 9 for i in range(10)], [1, .93, .8, .6, .35, 0]))
    if props:
        attach = getattr(props, f"add_{outfit}_props")
        attach(Shape, Vector, ring_solid, trs, put, robe_point, cape_point, SPEC, swatch)
    else:
        c = SPEC["collar"]
        put("collar", traveler.torus(c["r_major"], c["r_minor"], c["tube_rx"] * .86, c["tube_rz"] * .86, "gold", 48, 10),
            transform=trs(0, 0, c["z"], rx=.075))
        put("gem", jewel(), "plain")
    head, boot, halo = SPEC["head"], SPEC["boot"], SPEC["halo"]
    neck_plug = ring_solid([(.132, .93), (.142, 1.02), (.135, 1.15)], 16, "cream")
    put("collar", neck_plug, "plain")
    head_point = partial(sphere, outfit=outfit)
    put("head", shell(bands, swatch, "head", head_point, 64, [i / 32 for i in range(1, 32)]))
    boot_profile = [(r * 1.14, z * 0.96) for r, z in boot["profile"]]
    ankle = .068 if outfit == "meadow" else .070
    boot_profile[3:5] = [(ankle, .050), (.076, .088)]
    for sign in (-1, 1):
        put("eye", ico(3, "ink", scale=head["eye_scale"]), "plain",
            trs(sign * head["eye_x"], head["eye_y"], head["eye_z"], rz=sign * .514))
        put("boot", ring_solid(boot_profile, 24, "boot", sy=boot["sy"] * 1.12),
            transform=trs(sign * (boot["x"] + .010), boot["y"], 0))
    w, r = head["mouth_half_w"], head["mouth_r"]
    profile = [(.25 * r, -w), (.75 * r, -w + .003), (r, -w + .009)]
    mouth = ring_solid(profile + [(radius, -x) for radius, x in reversed(profile)], 16, "ink")
    put("mouth", mouth, "plain", trs(0, head["mouth_y"] + r + .022, head["mouth_z"], ry=math.pi / 2))
    radius = halo["r_major"]
    put("halo", traveler.torus(radius, radius, halo["tube_rx"], halo["tube_rz"], "gold_light", 64, 12),
        "glow", trs(0, halo["center_y"], halo["center_z"]))
    for x, z, r in halo["sparks"]:
        put("spark", traveler.star(r, r * .31, r * .31, "sun", 1.22), "glow",
            trs(x, halo["center_y"], halo["center_z"] + z), False)
        put("spark", traveler.star(r, r * .31, r * .31, "sun", 1.22), "glow",
            trs(x, halo["center_y"], halo["center_z"] + z, rz=math.pi / 2), False)
    return body


def normalized(kind, p, props):
    custom = props.weight_of(kind, p, traveler) if props else None
    active = {k: w for k, w in (custom or weights(kind, p)).items() if w > .001}
    total = sum(active.values())
    if not total or len(active) > 4:
        raise ValueError((kind, p, active))
    return {name: value / total for name, value in active.items()}


def export(outfit):
    atlas = OUT / f"traveler_{outfit}.png"
    if not atlas.is_file():
        raise FileNotFoundError(atlas)
    props = None if outfit == "dawn" else importlib.import_module("props_" + outfit)
    stage = Stage("D")
    body = build(stage, outfit, props)
    bpy.context.view_layer.update()
    groups = [b[0] for b in BONES]
    for o, skin_points in body:
        kind = o.data.name.split(".")[0]
        while len(o.data.materials) > 1:
            o.data.materials.pop(index=1)
        if kind not in ("capelet", "cap", "robe", "gem"):
            zone.face_out(o.data)
        for name in groups:
            o.vertex_groups.new(name=name)
        for v in o.data.vertices:
            p = skin_points[v.index] if skin_points is not None else o.matrix_world @ v.co
            for name, value in normalized(kind, p, props).items():
                o.vertex_groups[name].add([v.index], value, "REPLACE")
    bpy.ops.object.select_all(action="DESELECT")
    for o, _ in body:
        o.select_set(True)
    bpy.context.view_layer.objects.active = body[0][0]
    bpy.ops.object.join()
    mesh = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    armature = bpy.data.armatures.new("rig")
    rig = bpy.data.objects.new("rig", armature)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, head in BONES:
        bone = armature.edit_bones.new(name)
        bone.head = Vector(head)
        bone.tail = Vector(head) + Vector((0, 0, 0.1))
        if parent:
            bone.parent = armature.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")

    mesh.name = mesh.data.name = "traveler_rig"
    mesh.data.color_attributes.active_color = mesh.data.color_attributes["Col"]
    triangles = sum(len(face.vertices) - 2 for face in mesh.data.polygons)
    if not 10000 <= triangles <= (16000 if outfit == "dawn" else 18000) or not mesh.data.uv_layers.get("dawn"):
        raise ValueError(triangles)
    mesh.parent = rig
    modifier = mesh.modifiers.new("skin", "ARMATURE")
    modifier.object = rig
    bpy.ops.object.select_all(action="DESELECT")
    mesh.select_set(True)
    rig.select_set(True)
    path = OUT / ("traveler_rig.glb" if outfit == "dawn" else f"traveler_{outfit}.glb")
    result = bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", use_selection=True, export_yup=True,
             export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_materials="EXPORT")
    if "FINISHED" not in result:
        raise RuntimeError(path)
    print("TRIS", triangles, path.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--paint", action="store_true")
    parser.add_argument("--outfit", choices=(*OUTFITS, "all"), default="all")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:] if "bpy" not in sys.modules else [])
    OUT.mkdir(parents=True, exist_ok=True)
    if args.paint:
        paint()
    else:
        import bpy
        sys.path.insert(0, str(HERE.parent / "arch_zone_v01"))
        sys.path.insert(0, str(HERE.parent / "style_sample_v01"))
        import build_zone as zone
        import traveler
        from kit import Shape, Stage, Vector, ico, linear, ring_solid, trs

        SPEC = json.loads((TEAM / "c01_proportions.json").read_text(encoding="utf-8-sig"))
        BONES = [(name, parent, tuple(head)) for name, parent, head in SPEC["bones"]]
        for outfit in OUTFITS if args.outfit == "all" else (args.outfit,):
            export(outfit)
