import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "game", "assets", "ui", "sandstone")
RAW = os.path.join(ROOT, "build", "ui_sandstone")
PAD = 18.0
FACE = (0xEB, 0xD3, 0xA6)
PALE = (0xF3, 0xE4, 0xC6)
DARK = (0x3A, 0x38, 0x35)
INK = (0x2F, 0x2B, 0x27)
SIDE = (0xA9, 0x8A, 0x5C)
DARK_SIDE = (0x24, 0x22, 0x20)


def linear(rgb):
    return tuple((c / 255 / 12.92) if c / 255 <= 0.04045 else ((c / 255 + 0.055) / 1.055) ** 2.4 for c in rgb)


def soften(points, corners, radius):
    count = len(points)
    result = []
    skip = set()
    bends = {}
    for corner in corners:
        near = [0.0, 0.0]
        ends = []
        for side, step in enumerate((-1, 1)):
            at = corner
            left = radius
            while True:
                nxt = (at + step) % count
                gap = math.dist(points[at], points[nxt])
                if gap >= left:
                    t = left / gap
                    ends.append(tuple(points[at][k] + (points[nxt][k] - points[at][k]) * t for k in range(2)))
                    break
                left -= gap
                skip.add(nxt)
                at = nxt
        skip.add(corner)
        a, b, c = ends[0], points[corner], ends[1]
        bends[corner] = [tuple((1 - t) ** 2 * a[k] + 2 * t * (1 - t) * b[k] + t * t * c[k] for k in range(2)) for t in [i / 10 for i in range(11)]]
    for i, point in enumerate(points):
        if i in bends:
            result.extend(bends[i])
        elif i not in skip:
            result.append(point)
    return result


def disc(radius):
    def make(inset):
        r = radius - inset
        return [(math.cos(i * math.tau / 160) * r, math.sin(i * math.tau / 160) * r) for i in range(160)]
    return make


def sector(inner, outer, low, high, corner):
    def make(inset):
        a, b = inner + inset, outer - inset
        points = []
        steps = 60
        for r, start, end in ((b, low, high), (a, high, low)):
            turn = math.degrees(inset / r)
            first = start + (turn if end > start else -turn)
            last = end - (turn if end > start else -turn)
            for i in range(steps + 1):
                angle = math.radians(first + (last - first) * i / steps)
                points.append((math.cos(angle) * r, math.sin(angle) * r))
        return soften(points, [0, steps, steps + 1, steps * 2 + 1], max(corner - inset * 0.6, 2.0))
    return make


def tile(width, height, cut, corner=3.0):
    def make(inset):
        x, y = width * 0.5 - inset, height * 0.5 - inset
        c = max(cut - inset * 0.586, 1.0)
        points = [(x, -y + c), (x, y - c), (x - c, y), (-x + c, y), (-x, y - c), (-x, -y + c), (-x + c, -y), (x - c, -y)]
        return soften(points, range(8), min(corner, c * 0.4))
    return make


def stone(name, face, side, light, grain, bump):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    link = material.node_tree.links.new
    shader = nodes.new("ShaderNodeBsdfPrincipled")
    output = nodes.new("ShaderNodeOutputMaterial")
    link(shader.outputs[0], output.inputs[0])
    shader.inputs["Roughness"].default_value = 0.95
    shader.inputs["Specular IOR Level"].default_value = 0.1
    geometry = nodes.new("ShaderNodeNewGeometry")
    split = nodes.new("ShaderNodeSeparateXYZ")
    link(geometry.outputs["Normal"], split.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.70
    ramp.color_ramp.elements[0].color = (*linear(side), 1)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (*linear(face), 1)
    link(split.outputs["Z"], ramp.inputs[0])
    coarse = nodes.new("ShaderNodeTexNoise")
    coarse.inputs["Scale"].default_value = 0.35
    coarse.inputs["Detail"].default_value = 6.0
    fleck = nodes.new("ShaderNodeTexNoise")
    fleck.inputs["Scale"].default_value = 0.62
    fleck.inputs["Detail"].default_value = 1.0
    dots = nodes.new("ShaderNodeValToRGB")
    dots.color_ramp.elements[0].position = 0.27
    dots.color_ramp.elements[0].color = (1 - grain * 1.8, 1 - grain * 2.1, 1 - grain * 2.6, 1)
    dots.color_ramp.elements[1].position = 0.36
    dots.color_ramp.elements[1].color = (1, 1, 1, 1)
    cloud = nodes.new("ShaderNodeValToRGB")
    cloud.color_ramp.elements[0].position = 0.3
    cloud.color_ramp.elements[0].color = (1 - grain, 1 - grain, 1 - grain * 1.2, 1)
    cloud.color_ramp.elements[1].position = 0.7
    cloud.color_ramp.elements[1].color = (1 + grain * 0.4, 1 + grain * 0.4, 1 + grain * 0.4, 1)
    space = nodes.new("ShaderNodeTexCoord")
    link(space.outputs["Object"], coarse.inputs["Vector"])
    link(space.outputs["Object"], fleck.inputs["Vector"])
    link(coarse.outputs["Fac"], cloud.inputs[0])
    link(fleck.outputs["Fac"], dots.inputs[0])
    aim = nodes.new("ShaderNodeVectorMath")
    aim.operation = "DOT_PRODUCT"
    aim.inputs[1].default_value = (-0.35, 0.94, 0.0)
    link(geometry.outputs["Normal"], aim.inputs[0])
    edge = nodes.new("ShaderNodeValToRGB")
    edge.color_ramp.elements[0].position = 0.12
    edge.color_ramp.elements[0].color = (0, 0, 0, 1)
    edge.color_ramp.elements[1].position = 0.38
    edge.color_ramp.elements[1].color = (1, 1, 1, 1)
    link(aim.outputs["Value"], edge.inputs[0])
    lit = nodes.new("ShaderNodeMix")
    lit.data_type = "RGBA"
    lit.inputs[7].default_value = (*linear(light), 1)
    link(edge.outputs[0], lit.inputs[0])
    link(ramp.outputs[0], lit.inputs[6])
    last = lit.outputs[2]
    for source in (cloud, dots):
        mix = nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 1.0
        link(last, mix.inputs[6])
        link(source.outputs[0], mix.inputs[7])
        last = mix.outputs[2]
    link(last, shader.inputs["Base Color"])
    relief = nodes.new("ShaderNodeBump")
    relief.inputs["Strength"].default_value = bump
    relief.inputs["Distance"].default_value = 0.5
    link(coarse.outputs["Fac"], relief.inputs["Height"])
    link(relief.outputs["Normal"], shader.inputs["Normal"])
    return material


def slab(loops, low, high, bevel, material):
    curve = bpy.data.curves.new("slab", "CURVE")
    curve.dimensions = "2D"
    curve.fill_mode = "BOTH"
    curve.extrude = max((high - low) * 0.5 - bevel, 0.0)
    curve.bevel_depth = bevel
    curve.bevel_resolution = 5
    curve.offset = -bevel
    for loop in loops:
        line = curve.splines.new("POLY")
        line.points.add(len(loop) - 1)
        for point, at in zip(line.points, loop):
            point.co = (*at, 0, 1)
        line.use_cyclic_u = True
    curve.materials.append(material)
    source = bpy.data.objects.new("source", curve)
    bpy.context.collection.objects.link(source)
    graph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(source.evaluated_get(graph))
    bpy.data.objects.remove(source)
    shear = Matrix.Identity(4)
    shear[1][2] = 1.0
    mesh.transform(shear @ Matrix.Translation((0, 0, (low + high) * 0.5)))
    item = bpy.data.objects.new("slab", mesh)
    bpy.context.collection.objects.link(item)
    return item


def setup():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "16"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "CUDA"
    prefs.get_devices()
    for device in prefs.devices:
        device.use = device.type == "CUDA"
    scene.cycles.device = "GPU"
    world = bpy.data.worlds.new("sky")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes.clear()
    sky = world.node_tree.nodes.new("ShaderNodeBackground")
    sky.inputs[0].default_value = (1.0, 0.97, 0.92, 1)
    sky.inputs[1].default_value = 0.55
    output = world.node_tree.nodes.new("ShaderNodeOutputWorld")
    world.node_tree.links.new(sky.outputs[0], output.inputs[0])
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 2.6
    sun.angle = 0.25
    lamp = bpy.data.objects.new("sun", sun)
    lamp.rotation_euler = Vector((-0.35, 0.95, 0.95)).to_track_quat("Z", "Y").to_euler()
    scene.collection.objects.link(lamp)
    camera = bpy.data.cameras.new("eye")
    camera.type = "ORTHO"
    eye = bpy.data.objects.new("eye", camera)
    eye.location = (0, 0, 200)
    camera.clip_end = 500
    scene.collection.objects.link(eye)
    scene.camera = eye
    return scene


def shoot(scene, name, box, scale):
    left, bottom, right, top = box[0] - PAD, box[1] - PAD, box[2] + PAD, box[3] + PAD
    wide, tall = right - left, top - bottom
    scene.render.resolution_x = round(wide * scale)
    scene.render.resolution_y = round(tall * scale)
    scene.camera.location = ((left + right) * 0.5, (bottom + top) * 0.5, 200)
    scene.camera.data.ortho_scale = max(wide, tall)
    path = os.path.join(RAW, name + ".exr")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(path)
    image.colorspace_settings.name = "Non-Color"
    data = np.empty(image.size[0] * image.size[1] * 4, dtype=np.float32)
    image.pixels.foreach_get(data)
    data = data.reshape(image.size[1], image.size[0], 4)[::-1].copy()
    bpy.data.images.remove(image)
    return data


def blur(mask, sigma):
    reach = max(int(sigma * 3), 1)
    kernel = np.exp(-0.5 * (np.arange(-reach, reach + 1) / sigma) ** 2)
    kernel /= kernel.sum()
    for axis in (0, 1):
        mask = np.apply_along_axis(lambda row: np.convolve(row, kernel, "same"), axis, mask)
    return mask


def shift(mask, x, y):
    result = np.roll(np.roll(mask, y, 0), x, 1)
    return result


def srgb(value):
    value = np.clip(value, 0, 1)
    return np.where(value <= 0.0031308, value * 12.92, 1.055 * value ** (1 / 2.4) - 0.055)


def finish(data, name, tone, scale, drop, probe):
    alpha = np.clip(data[..., 3], 0, 1)
    color = data[..., :3] / np.maximum(alpha, 0.001)[..., None]
    row, column = probe
    reach = max(int(6 * scale), 4)
    patch = color[row - reach:row + reach, column - reach:column + reach].reshape(-1, 3)
    color = color * (np.array(linear(tone)) / np.median(patch, axis=0))
    color = srgb(color)
    near = blur(alpha, 1.25 * scale)
    outline = np.clip((near - 0.13) / 0.12, 0, 1)
    inner = np.clip((alpha - 0.0), 0, 1)
    rim = np.clip((blur(alpha, 0.55 * scale) - 0.55) / 0.4, 0, 1)
    ink = np.array(INK) / 255
    painted = ink + (color - ink) * (rim * inner)[..., None]
    body = np.maximum(outline, alpha)
    offset, spread, strength = drop
    shade = shift(blur(alpha, spread * scale), round(1.5 * scale), round(offset * scale)) * strength
    full = body + shade * (1 - body)
    mixed = (painted * body[..., None] + ink * 0.8 * (shade * (1 - body))[..., None]) / np.maximum(full, 0.001)[..., None]
    save(np.dstack([mixed, full]), os.path.join(OUT, name + ".png"))


def save(data, path):
    tall, wide = data.shape[:2]
    image = bpy.data.images.new("out", wide, tall, alpha=True)
    image.alpha_mode = "STRAIGHT"
    image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(np.clip(data[::-1], 0, 1).astype(np.float32).ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


PLATES = [
    ("disc", disc(92.0), (-92, -112, 92, 92), 20.0, 5.0, 2.5, FACE, True),
    ("orb", disc(42.0), (-42, -53, 42, 42), 11.0, 3.5, 3.0, FACE, True),
    ("arc_top", sector(102.0, 188.0, 58.0, 128.0, 9.0), (-118, 62, 102, 190), 17.0, 4.5, 2.5, FACE, True),
    ("arc_left", sector(102.0, 188.0, 135.0, 194.0, 9.0), (-190, -64, -70, 136), 17.0, 4.5, 2.5, FACE, True),
    ("tile", tile(116.0, 86.0, 18.0), (-58, -57, 58, 43), 14.0, 3.5, 3.0, FACE, True),
    ("card", tile(118.0, 174.0, 13.0), (-59, -99, 59, 87), 12.0, 3.0, 2.5, FACE, True),
    ("bar", tile(160.0, 76.0, 12.0), (-80, -50, 80, 38), 12.0, 3.0, 2.5, FACE, True),
    ("note", tile(360.0, 62.0, 13.0), (-180, -39, 180, 31), 8.0, 2.5, 2.0, PALE, True),
    ("panel", tile(720.0, 424.0, 24.0), (-360, -228, 360, 212), 16.0, 5.0, 1.5, PALE, False),
]


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(RAW, exist_ok=True)
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for name, shape, box, depth, bevel, scale, tone, sinks in PLATES:
        if wanted and name not in wanted:
            continue
        for pressed in ((False, True) if sinks else (False,)):
            scene = setup()
            full = name + ("_on" if pressed else "")
            if pressed:
                stand = max(depth * 0.4, 3.0)
                wall = min(bevel * 1.6 + 1.5, 7.0)
                material = stone("night", DARK, DARK_SIDE, (0x78, 0x72, 0x6A), 0.2, 0.6)
                ridge = stone("ridge", (0x52, 0x4E, 0x49), DARK_SIDE, (0x86, 0x7F, 0x75), 0.2, 0.6)
                slab([shape(0.0), shape(wall)], -depth, stand - depth, 1.3, ridge)
                slab([shape(wall * 0.6)], -depth - 1.0, stand - depth - 2.6, 0.2, material)
                tone = DARK
                drop = (4.0, 3.5, 0.34)
            else:
                material = stone("sand", tone, SIDE, (0xFF, 0xFA, 0xEC), 0.12, 0.35)
                slab([shape(0.0)], -depth, 0.0, bevel, material)
                drop = (7.0, 6.0, 0.5)
            data = shoot(scene, full, box, scale)
            loop = shape(0.0)
            middle = (sum(p[0] for p in loop) / len(loop), sum(p[1] for p in loop) / len(loop))
            sink = -depth + max(depth * 0.4, 3.0) - 2.6 if pressed else 0.0
            probe = (round((box[3] + PAD - middle[1] - sink) * scale), round((middle[0] - box[0] + PAD) * scale))
            finish(data, full, tone, scale, drop, probe)
            print("PLATE", full, data.shape)


main()
