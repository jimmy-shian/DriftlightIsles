import math
import random

import bpy
from mathutils import Matrix, Vector, noise

PALETTES = {
    "A": {
        "grass": "#8CB94A", "grass_dark": "#6F9C3C", "grass_light": "#A9CC5E", "lip": "#7BA83F",
        "rock": "#D4A97E", "rock_light": "#E8D3AE", "rock_dark": "#A98768", "rock_cool": "#A59A94",
        "stone": "#CDBFA8", "stone_dark": "#9C8F80", "stone_light": "#E3D8C3",
        "water": "#47D2E2", "water_mid": "#3BBED3", "water_deep": "#2FA9C4", "foam": "#F2FBFB",
        "pine": "#4F8F45", "pine_dark": "#3E7539", "leaf": "#7DB548", "leaf_dark": "#639A3C",
        "pink": "#F3A2BE", "pink_light": "#F8C3D3", "trunk": "#8A5F43", "wood": "#A8744A", "wood_dark": "#7C5438",
        "gold": "#E7BE66", "gold_light": "#FFE8A6", "flower": "#FFFDF6", "flower2": "#F5D06E",
        "cloud": "#FFFDF9", "sky_top": "#5FA6DC", "sky_low": "#DDEEF6",
        "cream": "#FAF0DF", "cream_light": "#FFFDF6", "band": "#FBE3AE", "scarf": "#F3E4D2", "scarf_line": "#C9AE9C", "face": "#FFF7EC",
        "lavender": "#8A7C9E", "boot": "#6E564A", "ink": "#4A3832", "ground": "#F2E9DD",
    },
    "B": {
        "grass": "#A3B568", "grass_dark": "#7F9655", "grass_light": "#BECB83", "lip": "#8FA358",
        "rock": "#BFA283", "rock_light": "#DCCDB4", "rock_dark": "#94806E", "rock_cool": "#A39D98",
        "stone": "#CBC2B2", "stone_dark": "#9D9488", "stone_light": "#E2DBCE",
        "water": "#8DCDC3", "water_mid": "#80BCB7", "water_deep": "#73ABAB", "foam": "#FBF8F0",
        "pine": "#6E8A5C", "pine_dark": "#5B764F", "leaf": "#9AAF62", "leaf_dark": "#7F9655",
        "pink": "#E3B0B6", "pink_light": "#EFCBCB", "trunk": "#8A6E5B", "wood": "#A98B6D", "wood_dark": "#836A55",
        "gold": "#D9B56C", "gold_light": "#FBE7B0", "flower": "#FFFBF2", "flower2": "#E8CF8C",
        "cloud": "#FBF5E9", "sky_top": "#B9D0D3", "sky_low": "#F3EEE2",
        "cream": "#F8EEDD", "cream_light": "#FFFBF2", "band": "#F6DFAE", "scarf": "#EFE0CF", "scarf_line": "#A48D7E", "face": "#FFF7EC",
        "lavender": "#91869F", "boot": "#735E52", "ink": "#3D322A", "ground": "#F5EEE2",
    },
}


INKED_NEAR = ("arch", "lantern", "slab", "cherry", "bush", "stone", "bridge", "altar")


def blend_hex(a, b, k):
    return "#" + "".join(f"{round(int(a[i:i + 2], 16) * (1 - k) + int(b[i:i + 2], 16) * k):02X}" for i in (1, 3, 5))


PALETTES["C"] = {n: blend_hex(PALETTES["A"][n], PALETTES["B"][n], 0.62) for n in PALETTES["A"]}
PALETTES["C"].update(sky_low="#DCE9EC", sky_top="#8DBAD2", cloud="#FFFBF3")
PALETTES["D"] = dict(PALETTES["C"])

SOFTEN = {
    "home_top": ("sub", 1, 0.0), "home_cliff": ("sub", 1, 0.0), "far_isle": ("sub", 1, 0.0),
    "crag": ("sub", 1, 0.0), "grey": ("sub", 1, 0.0), "slab": ("sub", 2, 0.35), "stone": ("sub", 2, 0.15), "pine": ("sub", 1, 0.0),
    "arch": ("bevel", 0.13), "altar": ("bevel", 0.12), "terrace": ("bevel", 0.12), "bridge": ("bevel", 0.05), "lantern": ("bevel", 0.05),
    "tree": ("smooth",), "cherry": ("smooth",), "bush": ("smooth",), "foam": ("smooth",),
    "pond": ("smooth",), "stream": ("smooth",), "fall": ("smooth",), "spring": ("smooth",),
}


def linear(hexv):
    out = []
    for i in (1, 3, 5):
        c = int(hexv[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


class Shape:
    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def add(self, verts, faces, colors, m=None):
        b = len(self.v)
        self.v += [tuple(m @ Vector(p)) if m else tuple(p) for p in verts]
        self.f += [tuple(i + b for i in f) for f in faces]
        self.c += [colors] * len(faces) if isinstance(colors, str) else list(colors)
        return self

    def merge(self, other, m=None):
        return self.add(other.v, other.f, other.c, m)


def ring_solid(profile, sides, color, jitter=0.0, seed=0, sx=1.0, sy=1.0, phase=0.0):
    rnd = random.Random(seed)
    v, f = [], []
    for r, z in profile:
        for i in range(sides):
            a = phase + 2 * math.pi * i / sides
            k = r * (1 + rnd.uniform(-jitter, jitter))
            v.append((math.cos(a) * k * sx, math.sin(a) * k * sy, z))
    for j in range(len(profile) - 1):
        for i in range(sides):
            n = (i + 1) % sides
            f.append((j * sides + i, j * sides + n, (j + 1) * sides + n, (j + 1) * sides + i))
    f.append(tuple(reversed(range(sides))))
    f.append(tuple(range((len(profile) - 1) * sides, len(profile) * sides)))
    return Shape().add(v, f, color)


def block(sx, sy, sz, color, taper=1.0):
    x, y = sx / 2, sy / 2
    v = [(-x, -y, 0), (x, -y, 0), (x, y, 0), (-x, y, 0)]
    v += [(px * taper, py * taper, sz) for px, py, _ in v]
    f = [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return Shape().add(v, f, color)


def ico(subdiv, color, amount=0.0, seed=0, scale=(1, 1, 1), freq=1.3):
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1)
    v = []
    for p in bm.verts:
        q = p.co.copy()
        k = 1 + amount * noise.noise(q * freq + Vector((seed * 7.1, seed * 3.3, seed * 1.7)))
        v.append((q.x * k * scale[0], q.y * k * scale[1], q.z * k * scale[2]))
    f = [tuple(x.index for x in face.verts) for face in bm.faces]
    bm.free()
    return Shape().add(v, f, color)


class Stage:
    def __init__(self, style):
        self.style = style
        self.pal = {k: linear(v) for k, v in PALETTES[style].items()}
        bpy.ops.wm.read_factory_settings(use_empty=True)
        self.scene = bpy.context.scene
        self.mats = {}
        self.lines = []
        self.inked = False
        self.ink = self._ink()

    def _ink(self):
        m = bpy.data.materials.new("ink_outline")
        m.use_nodes = True
        n = m.node_tree
        n.nodes.clear()
        e = n.nodes.new("ShaderNodeEmission")
        e.inputs[0].default_value = self.pal["ink"]
        o = n.nodes.new("ShaderNodeOutputMaterial")
        n.links.new(e.outputs[0], o.inputs[0])
        m.use_backface_culling = True
        m.use_backface_culling_shadow = True
        return m

    def material(self, name, emit=0.0, wash=0.35, soft=False):
        key = (name, emit, wash, soft)
        if key in self.mats:
            return self.mats[key]
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        t = m.node_tree
        t.nodes.clear()
        nw, ln = t.nodes.new, t.links.new
        col = nw("ShaderNodeVertexColor")
        col.layer_name = "Col"
        out = nw("ShaderNodeOutputMaterial")
        if emit:
            e = nw("ShaderNodeEmission")
            e.inputs[1].default_value = emit
            ln(col.outputs[0], e.inputs[0])
            ln(e.outputs[0], out.inputs[0])
        elif self.style in "ACD":
            b = nw("ShaderNodeBsdfPrincipled")
            b.inputs["Roughness"].default_value = 0.94
            b.inputs["Specular IOR Level"].default_value = 0.15
            ln(col.outputs[0], b.inputs["Base Color"])
            ln(b.outputs[0], out.inputs[0])
        else:
            d = nw("ShaderNodeBsdfDiffuse")
            d.inputs[0].default_value = (0.8, 0.8, 0.8, 1)
            s2 = nw("ShaderNodeShaderToRGB")
            ln(d.outputs[0], s2.inputs[0])
            ramp = nw("ShaderNodeValToRGB")
            el = ramp.color_ramp.elements
            el[0].position, el[1].position = 0.30, 0.66
            el[0].color, el[1].color = (0.50, 0.47, 0.60, 1), (1.04, 1.02, 0.98, 1)
            mid = el.new(0.44)
            mid.color = (0.78, 0.75, 0.80, 1)
            ln(s2.outputs[0], ramp.inputs[0])
            geo = nw("ShaderNodeNewGeometry")
            n1 = nw("ShaderNodeTexNoise")
            n1.inputs["Scale"].default_value = wash
            n1.inputs["Detail"].default_value = 5
            n1.inputs["Distortion"].default_value = 0.25
            ln(geo.outputs["Position"], n1.inputs["Vector"])
            wr = nw("ShaderNodeValToRGB")
            we = wr.color_ramp.elements
            we[0].position, we[1].position = 0.34, 0.66
            we[0].color, we[1].color = (0.70, 0.71, 0.75, 1), (1.20, 1.17, 1.11, 1)
            ln(n1.outputs[0], wr.inputs[0])
            a = nw("ShaderNodeMix")
            a.data_type, a.blend_type = "RGBA", "MULTIPLY"
            a.inputs[0].default_value = 1
            ln(col.outputs[0], a.inputs[6])
            ln(ramp.outputs[0], a.inputs[7])
            c = nw("ShaderNodeMix")
            c.data_type, c.blend_type = "RGBA", "MULTIPLY"
            c.inputs[0].default_value = 0.35 if soft else 0.85
            ln(a.outputs[2], c.inputs[6])
            ln(wr.outputs[0], c.inputs[7])
            tc, gr, gm = nw("ShaderNodeTexCoord"), nw("ShaderNodeTexNoise"), nw("ShaderNodeMapRange")
            gr.inputs["Scale"].default_value = 260
            gr.inputs["Detail"].default_value = 3
            gm.inputs[1].default_value, gm.inputs[2].default_value = 0.3, 0.7
            gm.inputs[3].default_value, gm.inputs[4].default_value = 0.92, 1.05
            ln(tc.outputs["Window"], gr.inputs["Vector"])
            ln(gr.outputs[0], gm.inputs[0])
            bleed, pap, grain = nw("ShaderNodeMapRange"), nw("ShaderNodeMix"), nw("ShaderNodeVectorMath")
            bleed.inputs[1].default_value, bleed.inputs[2].default_value = 0.52, 0.74
            bleed.inputs[4].default_value = 0.10 if soft else 0.38
            ln(n1.outputs[0], bleed.inputs[0])
            pap.data_type = "RGBA"
            pap.inputs[7].default_value = linear("#FBF7F0")
            ln(bleed.outputs[0], pap.inputs[0])
            ln(c.outputs[2], pap.inputs[6])
            grain.operation = "SCALE"
            ln(pap.outputs[2], grain.inputs[0])
            ln(gm.outputs[0], grain.inputs["Scale"])
            e = nw("ShaderNodeEmission")
            ln(grain.outputs[0], e.inputs[0])
            ln(e.outputs[0], out.inputs[0])
        self.mats[key] = m
        return m

    def mesh(self, name, shape, mat, smooth=False, vary=0.0, paint=None):
        me = bpy.data.meshes.new(name)
        me.from_pydata(shape.v, [], shape.f)
        me.validate()
        attr = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for p in me.polygons:
            c = self.pal[shape.c[p.index]]
            k = 1 + vary * noise.noise(p.center * 0.21) + vary * 0.6 * noise.noise(p.center * 1.7)
            for li in p.loop_indices:
                attr.data[li].color = (c[0] * k, c[1] * k, c[2] * k, 1)
        me.shade_smooth() if smooth else me.shade_flat()
        me.materials.append(mat)
        me.materials.append(self.ink)
        rule = SOFTEN.get(name.split("_")[0]) or SOFTEN.get(name)
        if self.style == "D" and rule and not name.endswith(("_rune", "_glow")):
            me = self.soften(me, rule, paint)
        return me

    def soften(self, me, rule, paint):
        name = me.name
        data = me.color_attributes["Col"].data
        if rule[0] != "bevel":
            total = [[0.0, 0.0, 0.0, 0] for _ in me.vertices]
            for lp in me.loops:
                c, t = data[lp.index].color, total[lp.vertex_index]
                for q in range(3):
                    t[q] += c[q]
                t[3] += 1
            for lp in me.loops:
                t = total[lp.vertex_index]
                data[lp.index].color = (t[0] / t[3], t[1] / t[3], t[2] / t[3], 1)
        me.shade_smooth()
        if rule[0] != "smooth":
            o = bpy.data.objects.new("soften", me)
            self.scene.collection.objects.link(o)
            if rule[0] == "sub":
                if rule[2]:
                    crease = me.attributes.new("crease_edge", "FLOAT", "EDGE")
                    crease.data.foreach_set("value", [rule[2]] * len(me.edges))
                mod = o.modifiers.new("sub", "SUBSURF")
                mod.levels = mod.render_levels = rule[1]
            else:
                mod = o.modifiers.new("bevel", "BEVEL")
                mod.width, mod.segments, mod.limit_method, mod.angle_limit = rule[1], 2, "ANGLE", math.radians(35)
                mod.use_clamp_overlap = True
                mod.harden_normals = True
            dg = bpy.context.evaluated_depsgraph_get()
            out = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
            bpy.data.objects.remove(o)
            bpy.data.meshes.remove(me)
            me = out
            me.name = name
        if paint:
            tint = [paint(p.co, p.normal) for p in me.vertices]
            data = me.color_attributes["Col"].data
            for lp in me.loops:
                data[lp.index].color = (*tint[lp.vertex_index], 1)
        return me

    def place(self, me, m=None, line=0.0, name=None, shadow=True):
        o = bpy.data.objects.new(name or me.name, me)
        if m:
            o.matrix_world = m
        self.scene.collection.objects.link(o)
        o.visible_shadow = shadow
        if line and (self.style == "B" or self.style in "CD" and (line < .02 or me.name.startswith(INKED_NEAR))):
            self.lines.append((o, me, line, o.scale.copy()))
        return o

    def light(self, energy, euler, color, fill, world_top="sky_top", world_low="sky_low", angle=2.0):
        sun = bpy.data.lights.new("sun", "SUN")
        sun.energy, sun.color, sun.angle = energy, color, math.radians(angle)
        o = bpy.data.objects.new("sun", sun)
        o.rotation_euler = [math.radians(a) for a in euler]
        self.scene.collection.objects.link(o)
        w = bpy.data.worlds.new("sky")
        self.scene.world = w
        w.use_nodes = True
        t = w.node_tree
        t.nodes.clear()
        nw, ln = t.nodes.new, t.links.new
        tc, sep, ramp = nw("ShaderNodeTexCoord"), nw("ShaderNodeSeparateXYZ"), nw("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.0, 0.5
        ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = self.pal[world_low], self.pal[world_top]
        ln(tc.outputs["Generated"], sep.inputs[0])
        ln(sep.outputs[2], ramp.inputs[0])
        cam, amb = nw("ShaderNodeBackground"), nw("ShaderNodeBackground")
        ln(ramp.outputs[0], cam.inputs[0])
        amb.inputs[0].default_value = (*fill, 1)
        lp, mix, out = nw("ShaderNodeLightPath"), nw("ShaderNodeMixShader"), nw("ShaderNodeOutputWorld")
        ln(lp.outputs["Is Camera Ray"], mix.inputs[0])
        ln(amb.outputs[0], mix.inputs[1])
        ln(cam.outputs[0], mix.inputs[2])
        ln(mix.outputs[0], out.inputs[0])

    def shoot(self, path, loc, target, lens, size=(1600, 900), ortho=0):
        self.ink_ready()
        c = bpy.data.cameras.new("cam")
        c.lens, c.clip_end = lens, 4000
        if ortho:
            c.type, c.ortho_scale = "ORTHO", ortho
        o = bpy.data.objects.new("cam", c)
        o.location = loc
        o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        s = self.scene
        s.collection.objects.link(o)
        s.camera = o
        s.render.engine = "BLENDER_EEVEE_NEXT"
        s.eevee.taa_render_samples = 48
        s.eevee.use_shadows = True
        s.render.resolution_x, s.render.resolution_y = size
        s.view_settings.view_transform = "Standard"
        s.render.filepath = path
        bpy.ops.render.render(write_still=True)

    def hull(self, me, t, sc):
        def push(p):
            d = Vector((p.normal.x / sc.x, p.normal.y / sc.y, p.normal.z / sc.z)).normalized() * t
            w = Vector((p.co.x * sc.x, p.co.y * sc.y, p.co.z * sc.z))
            d *= max(0.25, 0.95 + 1.1 * noise.noise(w * (0.06 / max(t, 0.004))))
            return (p.co.x + d.x / sc.x, p.co.y + d.y / sc.y, p.co.z + d.z / sc.z)

        n = len(me.vertices)
        v = [tuple(p.co) for p in me.vertices] + [push(p) for p in me.vertices]
        f = [tuple(p.vertices) for p in me.polygons]
        out = bpy.data.meshes.new(me.name + "_ink")
        out.from_pydata(v, [], f + [tuple(i + n for i in reversed(q)) for q in f])
        k = len(f)
        out.polygons.foreach_set("material_index", [0] * k + [1] * k)
        out.polygons.foreach_set("use_smooth", [p.use_smooth for p in me.polygons] + [True] * k)
        src = me.color_attributes["Col"].data
        cols = [0.0] * (len(src) * 4)
        src.foreach_get("color", cols)
        attr = out.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        attr.data.foreach_set("color", cols + [0.0] * len(cols))
        for m in me.materials:
            out.materials.append(m)
        out.update()
        if self.style == "D":
            nr = [tuple(q.vector) for q in me.corner_normals]
            out.normals_split_custom_set(nr + [(0, 0, 0)] * len(nr))
        return out

    def line_scale(self, k, eye=None, reach=0.0):
        self.inked = True
        first, made = {}, {}
        for o, me, t, sc in self.lines:
            first.setdefault(me.name, (t, sc))
        for o, me, _, _ in self.lines:
            if eye and (o.matrix_world.translation - Vector(eye)).length > reach:
                o.data = me
                continue
            if me.name not in made:
                made[me.name] = self.hull(me, first[me.name][0] * k, first[me.name][1])
            o.data = made[me.name]

    def ink_ready(self):
        if self.lines and not self.inked:
            self.line_scale(1.0)

    def add_haze(self, near, far, amount):
        for m in self.mats.values():
            t = m.node_tree
            out = next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL")
            src = out.inputs[0].links[0].from_socket
            cam, mr = t.nodes.new("ShaderNodeCameraData"), t.nodes.new("ShaderNodeMapRange")
            mr.inputs[1].default_value, mr.inputs[2].default_value, mr.inputs[4].default_value = near, far, amount
            e, mix = t.nodes.new("ShaderNodeEmission"), t.nodes.new("ShaderNodeMixShader")
            e.inputs[0].default_value = self.pal["sky_low"]
            t.links.new(cam.outputs["View Distance"], mr.inputs[0])
            t.links.new(mr.outputs[0], mix.inputs[0])
            t.links.new(src, mix.inputs[1])
            t.links.new(e.outputs[0], mix.inputs[2])
            t.links.new(mix.outputs[0], out.inputs[0])

    def triangles(self):
        dg = 0
        for o in self.scene.objects:
            if o.type == "MESH":
                dg += sum(len(p.vertices) - 2 for p in o.data.polygons)
        return dg


def trs(x, y, z, rz=0.0, s=1.0, rx=0.0, ry=0.0):
    sc = s if isinstance(s, tuple) else (s, s, s)
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X") @ Matrix.Diagonal((*sc, 1))
