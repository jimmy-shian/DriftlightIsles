extends Persona
const Lib = preload("res://tests/pierce_lib.gd")
var lib: RefCounted
var skip: Array[RID] = []
var floors: Dictionary = {}
func _initialize() -> void:
	title = "BAKE"
	limit_ms = 170000
	run.call_deferred()
func high(p: Vector3) -> float:
	var key := Vector3i(floori(p.x * 4.0), floori(p.y * 2.0), floori(p.z * 4.0))
	if not floors.has(key):
		var q := PhysicsRayQueryParameters3D.create(Vector3((key.x + 0.5) / 4.0, key.y / 2.0 + 0.55, (key.z + 0.5) / 4.0), Vector3((key.x + 0.5) / 4.0, key.y / 2.0 - 2.2, (key.z + 0.5) / 4.0), 1, skip)
		var h: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(q)
		floors[key] = h["position"].y if not h.is_empty() else INF
	return p.y - floors[key] if floors[key] != INF else -1.0
func run() -> void:
	wipe("user://bake.json")
	await open("user://bake.json")
	await steps(90)
	lib = Lib.new()
	lib.build(scene, game)
	skip.append(player.get_rid())
	for body: Node in scene.scenery.flora.find_children("*", "StaticBody3D", true, false): skip.append((body as StaticBody3D).get_rid())
	var marks: Dictionary = {}
	var hull: Dictionary = {}
	for i: int in lib.blobs.size():
		var b: Dictionary = lib.blobs[i]
		if b["group"] == "land" or b["group"] == "flora" and not b["name"] in ["flora_bamboo", "flora_crystal"]: continue
		var low: String = (b["name"] as String).to_lower()
		if low.contains("crag") or low.contains("boulder") or low.contains("pillar") or low.contains("zone_rock") or low.contains("_rocks") or low.contains("core"): continue
		var out: Transform3D = (b["into"] as Transform3D).affine_inverse()
		var f: PackedVector3Array = b["shape"].get_faces()
		for t: int in range(0, f.size(), 3):
			var v0: Vector3 = out * f[t]; var v1: Vector3 = out * f[t + 1]; var v2: Vector3 = out * f[t + 2]
			var n: int = clampi(ceili(maxf(v0.distance_to(v1), maxf(v1.distance_to(v2), v2.distance_to(v0))) / 0.2), 1, 60)
			for x: int in n + 1:
				for y: int in n + 1 - x:
					var p: Vector3 = v0 + (v1 - v0) * (float(x) / n) + (v2 - v0) * (float(y) / n)
					var h: float = high(p)
					if h < 0.12 or h > 2.0: continue
					var c: int = Thicket.code(p.x, p.z)
					marks[c] = marks.get(c, 0) | (1 if h < 0.75 else 2)
					if h >= 0.4 and not hull.has(c): hull[c] = Vector3(p.x, p.y - h + 0.35, p.z)
	var filled: int = 0
	for c: int in hull:
		if marks[c] & 1: continue
		var p: Vector3 = hull[c]
		for i: int in lib.near(p, 0.05):
			if lib.blobs[i]["group"] != "land" and Lib.inside(lib.blobs[i]["shape"], lib.blobs[i]["into"] * p):
				marks[c] |= 1; filled += 1
				break
	var keys: Array = marks.keys(); keys.sort()
	var starts := PackedInt32Array()
	var ends := PackedInt32Array()
	var kinds := PackedByteArray()
	var i: int = 0
	while i < keys.size():
		var j: int = i
		while j + 1 < keys.size() and keys[j + 1] == keys[j] + 1 and marks[keys[j + 1]] == marks[keys[i]]: j += 1
		starts.append(keys[i]); ends.append(keys[j]); kinds.append(marks[keys[i]])
		i = j + 1
	var file := FileAccess.open("res://assets/models/world_m1/thicket.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"runs": starts.size(), "data": Marshalls.raw_to_base64((starts.to_byte_array() + ends.to_byte_array() + kinds).compress(FileAccess.COMPRESSION_DEFLATE))}) + "\n")
	file.close()
	print("BAKED cells ", keys.size(), " runs ", starts.size(), " filled ", filled, " rays ", floors.size())
	finish()
