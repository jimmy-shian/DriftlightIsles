import sys
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[3]
MODELS = ROOT / "game/assets/models/world_m1"
BACKUP = ROOT / "build/backup_solid"

SURFACES = ["home_ground", "isle_ground", "boulders", "home_rocks", "pillars_warm", "pillars_cool", "arch", "altar"]
PROPS = ["clutter_near", "lanterns"]
WALKS = ["bridge", "terrace_stairs", "isle_stairs"]
COVERED = 0.3
PROP_REACH = 0.55
EDGE = 1.5
ISLE_SPLIT = -200.0


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    tris = []
    for item in bpy.context.scene.objects:
        if item.type != "MESH":
            continue
        mesh = item.data
        mesh.calc_loop_triangles()
        points = [item.matrix_world @ v.co for v in mesh.vertices]
        for tri in mesh.loop_triangles:
            tris.append(tuple(points[i].copy() for i in tri.vertices))
    return tris


def tree(tris):
    points = [p for tri in tris for p in tri]
    return BVHTree.FromPolygons(points, [(i, i + 1, i + 2) for i in range(0, len(points), 3)])


def pieces(tri):
    a, b, c = tri
    if max((a - b).length, (b - c).length, (c - a).length) <= EDGE:
        yield tri
        return
    ab, bc, ca = (a + b) / 2, (b + c) / 2, (c + a) / 2
    for part in ((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)):
        yield from pieces(part)


def near(field, point, reach):
    return field.find_nearest(point, reach)[0] is not None


def extras(tris, surface, props, walks):
    out = []
    for tri in tris:
        for part in pieces(tri):
            middle = (part[0] + part[1] + part[2]) / 3
            if near(walks, middle, PROP_REACH) or (not near(surface, middle, COVERED) and near(props, middle, PROP_REACH)):
                out.append(part)
    return out


def save(name, tris):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new(name)
    index = {}
    points = []
    faces = []
    for tri in tris:
        face = []
        for p in tri:
            key = (round(p.x, 3), round(p.y, 3), round(p.z, 3))
            if key not in index:
                index[key] = len(points)
                points.append(Vector(key))
            face.append(index[key])
        if len(set(face)) == 3:
            faces.append(face)
    mesh.from_pydata(points, [], faces)
    item = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(item)
    bpy.ops.export_scene.gltf(filepath=str(MODELS / (name + ".glb")), export_format="GLB", export_normals=False, export_materials="NONE", export_apply=True)
    return len(faces)


def main():
    surfaces = [t for name in SURFACES for t in load(MODELS / (name + ".glb"))]
    props = tree([t for name in PROPS for t in load(MODELS / (name + ".glb"))])
    surface = tree(surfaces)
    walks = tree([t for name in WALKS for t in load(MODELS / (name + ".glb"))])
    for name in ("solid_home", "solid_isle"):
        old = load(BACKUP / (name + ".glb"))
        own = [t for t in surfaces if (t[0].x < ISLE_SPLIT) == (name == "solid_isle")]
        kept = extras(old, surface, props, walks)
        count = save(name, own + kept)
        print("FIT", name, "old", len(old), "visible", len(own), "kept", len(kept), "faces", count)


if __name__ == "__main__":
    main()
