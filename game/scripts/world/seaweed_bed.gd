class_name SeaweedBed
extends Node3D

const HOME_COUNTS: Dictionary = {"low": 36, "mid": 72, "high": 130}
const LAKE_COUNTS: Dictionary = {"low": 18, "mid": 36, "high": 56}
const STREAM_COUNTS: Dictionary = {"low": 40, "mid": 85, "high": 140}
const SEGMENTS: int = 5
const POND_MOUTH: Vector2 = Vector2(-6.0, -8.0)
const LAKE_MOUTH: Vector2 = Vector2(0.8211, 0.5708)
const DRAW: float = 0.42
const SWIRL: float = 0.30
const RETRIES: int = 2

var _world: IslandWorld
var _quality: String = "mid"
var _mesh: ArrayMesh
var _beds: Dictionary[WaterBody, MultiMesh] = {}
var _attempt: int = 0


func setup(world: IslandWorld) -> void:
	_world = world


func apply_quality(level: String) -> void:
	_quality = level
	for water: WaterBody in _beds:
		var counts: Dictionary = _counts(water)
		var bed: MultiMesh = _beds[water]
		bed.visible_instance_count = mini(bed.instance_count, counts.get(level, counts["mid"]))


func _counts(water: WaterBody) -> Dictionary:
	if water is StreamWater:
		return STREAM_COUNTS
	return HOME_COUNTS if water == _world.pond else LAKE_COUNTS


static func current_at(water: WaterBody, root: Vector3, mouth: Vector3 = Vector3.INF) -> Vector2:
	var push: Vector3 = water.flow_at(root)
	var run := Vector2(push.x, push.z)
	if run.length() > 0.05 or water is StreamWater:
		return run
	var arm := Vector2(root.x - water.global_position.x, root.z - water.global_position.z)
	run = Vector2(-arm.y, arm.x) / maxf(water.radius, 1.0) * SWIRL
	if mouth.is_finite():
		var way := Vector2(mouth.x - root.x, mouth.z - root.z)
		run += way.normalized() * DRAW * (1.0 - smoothstep(2.0, 13.0, way.length()))
	return run


static func tuft() -> ArrayMesh:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/seaweed.gdshader")
	ShaderFeed.watch(material)
	var mesh: ArrayMesh = _tuft()
	mesh.surface_set_material(0, material)
	return mesh


func _mouth(water: WaterBody) -> Vector3:
	if water == _world.pond:
		return Vector3(POND_MOUTH.x, 0.0, POND_MOUTH.y)
	if water.get_parent().name == "wetland":
		return water.global_position + Vector3(LAKE_MOUTH.x, 0.0, LAKE_MOUTH.y) * water.radius
	return Vector3.INF


func _ready() -> void:
	_mesh = tuft()


func _physics_process(_delta: float) -> void:
	_attempt += 1
	var complete := _plant(_world.pond, HOME_COUNTS["high"])
	for body: Node in _world.get_children():
		if body is StreamWater and (body as StreamWater).flowing and not _plant(body, STREAM_COUNTS["high"]):
			complete = false
	if _world.isles != null:
		for row: Dictionary in _world.isles.rows:
			if row.has("lake"):
				var lake := _world.isles.get_node_or_null("%s/Lake" % row["id"]) as WaterBody
				if not _plant(lake, LAKE_COUNTS["high"]):
					complete = false
	if complete or _attempt > RETRIES:
		set_physics_process(false)


func _plant(water: WaterBody, capacity: int) -> bool:
	if water == null:
		return false
	if _beds.has(water):
		return true
	var bounds := AABB(water.global_position - Vector3(water.radius, 0.0, water.radius), Vector3(2.0, 0.0, 2.0) * water.radius)
	var reach: float = water.depth + 1.0
	if water == _world.pond:
		var surface := _world.get_node("water").find_child("pond*", true, false) as MeshInstance3D
		if surface == null:
			return false
		bounds = surface.global_transform * surface.get_aabb()
		reach = PondWater.PROBE_DEPTH
	var stream := water as StreamWater
	var spots: Array = stream.spots() if stream != null else []
	if stream != null:
		reach = StreamWater.DEEPEST
		if spots.is_empty():
			return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 82137 if water == _world.pond else 82137 + str(water.get_parent().name).hash()
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3.UP, Vector3.DOWN, 1)
	var roots := PackedVector3Array()
	var misses := 0
	var surface_y := water.surface_y()
	for trial: int in capacity * 6:
		var point := Vector3(rng.randf_range(bounds.position.x, bounds.end.x), surface_y, rng.randf_range(bounds.position.z, bounds.end.z))
		if stream != null:
			var cell: Vector2 = spots[rng.randi() % spots.size()]
			point = Vector3(cell.x + rng.randf_range(-0.3, 0.3), surface_y, cell.y + rng.randf_range(-0.3, 0.3))
		if trial % 3 == 1 and not roots.is_empty():
			var offset := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * (rng.randf_range(0.25, 0.7) if stream != null else rng.randf_range(0.46, 1.15))
			point = roots[-1] + offset
			point.y = surface_y
		if not water.covers(point):
			continue
		query.from = point + Vector3.UP * 0.05
		query.to = point + Vector3.DOWN * reach
		query.exclude = []
		var hit := space.intersect_ray(query)
		var skip: Array[RID] = []
		while not hit.is_empty() and ((hit["collider"] as Node).has_meta("piece") or hit["collider"] is CharacterBody3D):
			skip.append(hit["rid"])
			query.exclude = skip
			hit = space.intersect_ray(query)
		if hit.is_empty():
			misses += 1
			if misses >= 12 and roots.is_empty():
				return false
			continue
		var root: Vector3 = hit["position"]
		if point.y - root.y < (0.24 if stream != null else 0.35):
			continue
		if stream != null and trial < capacity * 4 and water.flow_at(root).length() < 0.35:
			continue
		roots.append(root)
		if roots.size() == capacity:
			break
	if roots.is_empty() or (roots.size() < capacity and _attempt <= RETRIES):
		return false
	var bed := MultiMesh.new()
	bed.transform_format = MultiMesh.TRANSFORM_3D
	bed.use_custom_data = true
	bed.mesh = _mesh
	bed.instance_count = roots.size()
	var mouth: Vector3 = _mouth(water)
	for i: int in roots.size():
		var depth: float = surface_y - roots[i].y
		var height := minf(clampf(depth * 0.62, 0.35, 1.35), maxf(depth - 0.12, 0.22))
		var turn := Basis(Vector3.UP, rng.randf() * TAU)
		var width := rng.randf_range(0.78, 1.16)
		if stream != null:
			height = clampf(depth * 1.1, 0.4, 1.45)
			width *= 0.9
		var size := Vector3(width, height, width)
		bed.set_instance_transform(i, Transform3D(turn.scaled_local(size), to_local(roots[i]) - Vector3.UP * 0.035))
		var run: Vector2 = current_at(water, roots[i], mouth)
		bed.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), run.x, run.y))
	_beds[water] = bed
	apply_quality(_quality)
	var view := MultiMeshInstance3D.new()
	view.multimesh = bed
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = 75.0
	view.extra_cull_margin = 1.4
	add_child(view)
	return true


static func _tuft() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade: int in 4:
		var angle := blade * 2.4
		var outward := Vector3(cos(angle), 0.0, sin(angle))
		var side := outward.cross(Vector3.UP)
		var start := blade * (SEGMENTS + 1) * 2
		for step: int in SEGMENTS + 1:
			var h := float(step) / SEGMENTS
			var center := outward * (0.022 + (0.14 + blade * 0.043) * h * h)
			center += Vector3.UP * h * (0.98 - blade * 0.093) + side * sin(h * 4.4) * 0.045
			var half_width := 0.035 + sin(h * PI) * 0.046 - 0.032 * h
			var across := side.rotated(Vector3.UP, 0.94 * h) * half_width
			for edge: int in 2:
				tool.set_uv(Vector2(edge, h))
				tool.set_uv2(Vector2(blade * 0.65, 0.0))
				tool.add_vertex(center + across * (edge * 2.0 - 1.0))
			if step < SEGMENTS:
				var k := start + step * 2
				for index: int in [k, k + 1, k + 2, k + 2, k + 1, k + 3]:
					tool.add_index(index)
	return tool.commit()
