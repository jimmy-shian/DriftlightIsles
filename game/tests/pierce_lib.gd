
extends RefCounted

const SKIP: Array[String] = ["water", "falls", "foam", "clouds", "arch_rune", "altar_rune", "lantern_glows", "turf", "clutter_far", "home_rocks_far", "far_isle", "FallMist", "HomeStream", "IsleSpring0", "core_far", "core_glow"]
var blobs: Array[Dictionary] = []
var cells: Dictionary = {}
var shapes: Dictionary = {}
static var faces: Dictionary = {}
var wide: Array[int] = []

func shape_of(mesh: Mesh) -> TriangleMesh:
	if not shapes.has(mesh):
		shapes[mesh] = mesh.generate_triangle_mesh()
		faces[shapes[mesh]] = shapes[mesh].get_faces()
	return shapes[mesh]

func add(mesh: Mesh, at: Transform3D, name_of: String, group: String) -> void:
	var box: AABB = at * mesh.get_aabb()
	var i: int = blobs.size()
	blobs.append({"shape": shape_of(mesh), "into": at.affine_inverse(), "box": box, "name": name_of, "group": group, "at": at.origin})
	if box.size.x > 24.0 or box.size.z > 24.0:
		wide.append(i)
		return
	for x: int in range(floori(box.position.x / 4.0), floori(box.end.x / 4.0) + 1):
		for z: int in range(floori(box.position.z / 4.0), floori(box.end.z / 4.0) + 1):
			var k := Vector2i(x, z)
			if not cells.has(k): cells[k] = []
			cells[k].append(i)

func build(scene: Node, game: Node) -> void:
	var world: Node = scene.world
	for m: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		var path: String = str(world.get_path_to(m))
		var parts: PackedStringArray = path.split("/")
		if parts[0] in SKIP or parts[-1] in SKIP or m.mesh == null: continue
		var low: String = path.to_lower()
		if low.contains("water") or low.contains("fall") or low.contains("_far") or low.contains("glow") or low.contains("rune") or low.contains("lake") or low.contains("turf") or low.contains("foam") or low.contains("pool") or low.contains("stream") or low.contains("shade") or low.contains("meshinstance"): continue
		add(m.mesh, m.global_transform, path, "land" if low.contains("ground") or low.contains("isle_top") or low.contains("cliff") else "scene")
	for m: MeshInstance3D in game.stories.ruins.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.is_visible_in_tree() and not str(m.name).to_lower().contains("fall") and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: add(m.mesh, m.global_transform, "ruin/" + str(m.name), "ruin")
	for m: MeshInstance3D in game.dig.find_children("*", "MeshInstance3D", true, false):
		if str(m.get_parent().name) == "Ores" and m.mesh != null: add(m.mesh, m.global_transform, "ore", "ore")
	var grove: Grove = scene.scenery.flora.grove
	for sector: Grove.Sector in grove.sectors:
		for crop: Grove.Crop in sector.crops:
			if crop.group == "cover": continue
			for r: Array in crop.spots: add(grove._mesh(crop.kind), Transform3D(Basis(Vector3.UP, float(r[3])).scaled(Vector3.ONE * float(r[4])), Vector3(r[0], r[1], r[2])), crop.kind, crop.group)
	for patch: Flora.Patch in scene.scenery.flora.patches:
		if patch.kind in ["lily", "reed", "fern", "plume"]: continue
		for r: Array in patch.rows: add(patch.crowd.mesh, Transform3D(Basis(Vector3.UP, float(r[3])).scaled(Vector3.ONE * float(r[4])), Vector3(r[0], r[1], r[2])), "flora_" + patch.kind, "flora")

func near(p: Vector3, room: float) -> Array[int]:
	var out: Array[int] = []
	var seen: Dictionary = {}
	for x: int in range(floori((p.x - room) / 4.0), floori((p.x + room) / 4.0) + 1):
		for z: int in range(floori((p.z - room) / 4.0), floori((p.z + room) / 4.0) + 1):
			for i: int in cells.get(Vector2i(x, z), []):
				if not seen.has(i):
					seen[i] = true
					if (blobs[i]["box"] as AABB).grow(room).has_point(p): out.append(i)
	for i: int in wide:
		if (blobs[i]["box"] as AABB).grow(room).has_point(p): out.append(i)
	return out

static func turns(shape: TriangleMesh, p: Vector3, d: Vector3) -> int:
	if not faces.has(shape): faces[shape] = shape.get_faces()
	var f: PackedVector3Array = faces[shape]
	var sum: int = 0
	var from: Vector3 = p
	for k: int in 14:
		var hit: Dictionary = shape.intersect_ray(from, d)
		if hit.is_empty(): break
		var i: int = int(hit["face_index"]) * 3
		sum += 1 if (f[i + 2] - f[i]).cross(f[i + 1] - f[i]).dot(d) > 0.0 else -1
		from = (hit["position"] as Vector3) + d * 0.002
	return sum

static func inside(shape: TriangleMesh, p: Vector3) -> bool:
	if turns(shape, p, Vector3(0.031, 1.0, 0.017).normalized()) <= 0: return false
	return turns(shape, p, Vector3(0.93, 0.21, 0.26).normalized()) > 0 and turns(shape, p, Vector3(-0.6, 0.17, -0.77).normalized()) > 0

func pierce(points: PackedVector3Array, at: Vector3, room: float, groups: Array = []) -> Dictionary:
	var out: Dictionary = {}
	for i: int in near(at, room):
		var b: Dictionary = blobs[i]
		if not groups.is_empty() and b["group"] not in groups: continue
		var n: int = 0
		for p: Vector3 in points:
			if (b["box"] as AABB).has_point(p) and inside(b["shape"], b["into"] * p): n += 1
		if n > 0: out[i] = float(n) / points.size()
	return out

static func samples(mesh: Mesh, count: int) -> PackedVector3Array:
	var all: PackedVector3Array = mesh.get_faces()
	var out := PackedVector3Array()
	var step: int = maxi(1, all.size() / (count * 6))
	var pool := PackedVector3Array()
	for i: int in range(0, all.size(), step): pool.append(all[i])
	out.append(pool[0])
	while out.size() < count:
		var best: float = -1.0
		var pick: Vector3 = pool[0]
		for p: Vector3 in pool:
			var gap: float = INF
			for q: Vector3 in out: gap = minf(gap, p.distance_squared_to(q))
			if gap > best:
				best = gap
				pick = p
		out.append(pick)
	return out
