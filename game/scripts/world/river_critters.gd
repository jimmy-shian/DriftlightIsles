class_name RiverCritters
extends Node3D

const FROG_HOME: Dictionary = {"low": 3, "mid": 5, "high": 7}
const FROG_LAKE: Dictionary = {"low": 3, "mid": 6, "high": 8}
const TADPOLE_HOME: Dictionary = {"low": 8, "mid": 14, "high": 22}
const TADPOLE_LAKE: Dictionary = {"low": 10, "mid": 18, "high": 26}
const STEP: float = 1.0 / 20.0
const RETRIES: int = 3
const SEEN: float = 70.0
const HOP_TIME: float = 0.42
const HOP_HEIGHT: float = 0.34
const GIRTH: float = 0.3


class Frog:
	var up: Vector3 = Vector3.UP
	var next_up: Vector3 = Vector3.UP
	var home: Vector3 = Vector3.ZERO
	var at: Vector3 = Vector3.ZERO
	var from: Vector3 = Vector3.ZERO
	var to: Vector3 = Vector3.ZERO
	var heading: float = 0.0
	var size: float = 1.0
	var wait: float = 2.0
	var air: float = 0.0
	var beat: float = 0.0
	var pool: WaterBody


class TadpolePod:
	var water: WaterBody
	var surface_y: float = 0.0
	var crowd: MultiMesh
	var homes: PackedVector3Array = PackedVector3Array()
	var at: PackedVector3Array = PackedVector3Array()
	var vel: PackedVector3Array = PackedVector3Array()


var frogs: Array[Frog] = []
var pods: Array[TadpolePod] = []

var _world: IslandWorld
var _player: Player
var _cast := WildlifeCast.new()
var _quality: String = "mid"
var _frog_mesh: ArrayMesh
var _tadpole_mesh: ArrayMesh
var _tadpole_paint: ShaderMaterial
var _frog_crowds: Dictionary[WaterBody, MultiMesh] = {}
var _frog_lists: Dictionary[WaterBody, Array] = {}
var _attempt: int = 0
var _wait: float = 0.0
var _clock: float = 0.0


func setup(world: IslandWorld, player: Player) -> void:
	_world = world
	_player = player


func apply_quality(level: String) -> void:
	_quality = level
	for water: WaterBody in _frog_crowds:
		var counts: Dictionary = FROG_HOME if water == _world.pond else FROG_LAKE
		var crowd: MultiMesh = _frog_crowds[water]
		crowd.visible_instance_count = mini(crowd.instance_count, int(counts.get(level, counts["mid"])))
	for pod: TadpolePod in pods:
		var counts: Dictionary = TADPOLE_HOME if pod.water == _world.pond else TADPOLE_LAKE
		pod.crowd.visible_instance_count = mini(pod.crowd.instance_count, int(counts.get(level, counts["mid"])))


func _ready() -> void:
	if _cast.traits.has("frog") and ResourceLoader.exists(WildlifeCast.DIR + "frog.glb"):
		_frog_mesh = _cast.dress("frog")
	if ResourceLoader.exists(WildlifeCast.DIR + "tadpole.glb"):
		var loaded: Array[ArrayMesh] = SoftMaterials.new(false, 1.2).load_meshes(WildlifeCast.DIR + "tadpole.glb", false)
		if not loaded.is_empty():
			_tadpole_mesh = loaded[0]
			_tadpole_paint = FishSchool.paint()
	if _frog_mesh == null and _tadpole_mesh == null:
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _attempt <= RETRIES:
		_attempt += 1
		var done: bool = _populate_water(_world.pond, int(FROG_HOME["high"]), int(TADPOLE_HOME["high"]))
		if _world.isles != null:
			for row: Dictionary in _world.isles.rows:
				if row.has("lake"):
					var lake := _world.isles.get_node_or_null("%s/Lake" % row["id"]) as WaterBody
					if not _populate_water(lake, int(FROG_LAKE["high"]), int(TADPOLE_LAKE["high"])):
						done = false
		if done:
			_attempt = RETRIES + 1
	_wait += delta
	_clock += delta
	if _wait < STEP:
		return
	_tick(_wait)
	_wait = 0.0


func _populate_water(water: WaterBody, frog_cap: int, tad_cap: int) -> bool:
	if water == null:
		return false
	if _frog_crowds.has(water):
		return true
	var bounds := AABB(water.global_position - Vector3(water.radius, 0.0, water.radius), Vector3(2.0, 0.0, 2.0) * water.radius)
	var reach: float = water.depth + 1.4
	if water == _world.pond:
		var surface := _world.get_node("water").find_child("pond*", true, false) as MeshInstance3D
		if surface == null:
			return false
		bounds = surface.global_transform * surface.get_aabb()
		reach = PondWater.PROBE_DEPTH
	var rng := RandomNumberGenerator.new()
	rng.seed = 41907 if water == _world.pond else 41907 + str(water.get_parent().name).hash()
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3.UP, Vector3.DOWN, 1)
	var surface_y: float = water.surface_y()
	var banks := PackedVector3Array()
	var shallows := PackedVector3Array()
	for trial: int in 240:
		var px: float = rng.randf_range(bounds.position.x - 1.2, bounds.end.x + 1.2)
		var pz: float = rng.randf_range(bounds.position.z - 1.2, bounds.end.z + 1.2)
		var probe := Vector3(px, surface_y, pz)
		query.from = probe + Vector3.UP * 1.4
		query.to = probe + Vector3.DOWN * reach
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.72:
			continue
		var spot: Vector3 = hit["position"]
		var depth: float = surface_y - spot.y
		if water.covers(probe) and depth >= 0.08 and depth <= 0.65:
			if shallows.size() < tad_cap:
				shallows.append(Vector3(spot.x, surface_y - minf(depth * 0.45, 0.14), spot.z))
		elif depth >= -0.35 and depth <= 0.10 and _uncovered(spot):
			if banks.size() < frog_cap and _far_from(banks, spot, 1.3):
				banks.append(spot)
		if banks.size() >= frog_cap and shallows.size() >= tad_cap:
			break
	if banks.is_empty() and shallows.is_empty():
		return false
	if _frog_mesh != null and not banks.is_empty():
		var crowd: MultiMesh = _cast.crowd(self, _frog_mesh, banks.size(), bounds.grow(4.0), SEEN, true)
		var list: Array = []
		for i: int in banks.size():
			var f := Frog.new()
			f.home = banks[i]
			f.up = _slope(banks[i])
			f.at = banks[i]
			f.from = banks[i]
			f.to = banks[i]
			f.heading = rng.randf() * TAU
			f.size = rng.randf_range(0.95, 1.28)
			f.wait = rng.randf_range(1.2, 5.5)
			f.beat = rng.randf() * TAU
			f.pool = water
			frogs.append(f)
			list.append(f)
			_show_frog(crowd, i, f)
		_frog_crowds[water] = crowd
		_frog_lists[water] = list
	if _tadpole_mesh != null and not shallows.is_empty():
		var pod := TadpolePod.new()
		pod.water = water
		pod.surface_y = surface_y
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _tadpole_mesh
		mm.instance_count = shallows.size()
		var view := MultiMeshInstance3D.new()
		view.multimesh = mm
		view.material_override = _tadpole_paint
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.visibility_range_end = 48.0
		add_child(view)
		pod.crowd = mm
		for i: int in shallows.size():
			pod.homes.append(shallows[i])
			pod.at.append(shallows[i])
			pod.vel.append(Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized() * 0.4)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1.15), to_local(shallows[i])))
		pods.append(pod)
	apply_quality(_quality)
	return true


func _uncovered(spot: Vector3) -> bool:
	if Thicket.bits(spot) & Thicket.LOW != 0:
		return false
	for i: int in 6:
		var side: Vector3 = spot + Vector3(cos(i * TAU / 6.0), 0.0, sin(i * TAU / 6.0)) * GIRTH
		if Thicket.bits(side) & Thicket.LOW != 0:
			return false
		var step: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(side + Vector3.UP * 0.7, side + Vector3.DOWN * 0.1, 1))
		if not step.is_empty() and (step["position"] as Vector3).y > spot.y + 0.24:
			return false
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 6.0, spot + Vector3.UP * 0.15, 1)).is_empty()


func _slope(spot: Vector3) -> Vector3:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.4, spot + Vector3.DOWN * 0.4, 1)).get("normal", Vector3.UP)


func _far_from(points: PackedVector3Array, spot: Vector3, gap: float) -> bool:
	for p: Vector3 in points:
		if p.distance_squared_to(spot) < gap * gap:
			return false
	return true


func _tick(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var eye: Vector3 = camera.global_position if camera != null else Vector3.ZERO
	var threat: Vector3 = _player.global_position if _player != null else Vector3(9999, 0, 0)
	var rush: bool = _player != null and _player.velocity.length() > 2.4
	for water: WaterBody in _frog_crowds:
		if eye.distance_to(water.global_position) > SEEN + water.radius:
			continue
		var crowd: MultiMesh = _frog_crowds[water]
		var list: Array = _frog_lists[water]
		var limit: int = crowd.visible_instance_count if crowd.visible_instance_count >= 0 else list.size()
		for i: int in mini(limit, list.size()):
			var f: Frog = list[i]
			_live_frog(f, delta, threat, rush)
			_show_frog(crowd, i, f)
	for pod: TadpolePod in pods:
		if eye.distance_to(pod.water.global_position) > 54.0 + pod.water.radius:
			continue
		var limit: int = pod.crowd.visible_instance_count if pod.crowd.visible_instance_count >= 0 else pod.at.size()
		for i: int in mini(limit, pod.at.size()):
			var at: Vector3 = pod.at[i]
			var home: Vector3 = pod.homes[i]
			var steer: Vector3 = (home - at) * 0.65
			steer += Vector3(sin(_clock * 1.2 + i * 1.9), 0.0, cos(_clock * 0.9 + i * 2.3)) * 0.45
			for j: int in mini(limit, pod.at.size()):
				var gap: Vector3 = at - pod.at[j]
				if j != i and gap.length_squared() < 0.09:
					steer += gap.normalized() * 0.8
			var away: Vector3 = at - threat
			away.y = 0.0
			if away.length() < 2.2:
				steer += away.normalized() * (3.2 if rush else 1.4)
			var vel: Vector3 = (pod.vel[i] + steer * delta).limit_length(1.15 if rush else 0.58)
			vel.y = 0.0
			var next: Vector3 = at + vel * delta
			if not pod.water.covers(next):
				vel = (home - at).normalized() * 0.4
				next = at + vel * delta
			next.y = pod.surface_y - 0.10 - 0.03 * sin(_clock * 1.8 + i)
			pod.vel[i] = vel
			pod.at[i] = next
			var heading: float = atan2(-vel.x, -vel.z) if vel.length_squared() > 0.0001 else 0.0
			var size: float = 1.05 + 0.14 * (i % 3)
			pod.crowd.set_instance_transform(i, Transform3D(Basis(Vector3.UP, heading).scaled(Vector3.ONE * size), to_local(next)))


func _live_frog(f: Frog, delta: float, threat: Vector3, rush: bool) -> void:
	if f.air > 0.0:
		f.air += delta / HOP_TIME
		if f.air >= 1.0:
			f.air = 0.0
			f.at = f.to
			f.up = f.next_up
			f.wait = randf_range(2.2, 6.5)
		else:
			f.at = WildlifePath.hop_point(f.from, f.to, HOP_HEIGHT, f.air)
		return
	f.wait -= delta
	var away: Vector3 = f.at - threat
	away.y = 0.0
	var scare: bool = away.length() < (2.6 if rush else 1.3)
	if f.wait <= 0.0 or scare:
		var ang: float = atan2(away.x, away.z) + randf_range(-0.6, 0.6) if scare else randf() * TAU
		var dist: float = randf_range(0.55, 1.15)
		var target: Vector3 = f.at + Vector3(sin(ang), 0.0, cos(ang)) * dist
		if target.distance_to(f.home) > 2.4:
			target = f.home
		var space := get_world_3d().direct_space_state
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(target + Vector3.UP * 1.2, target + Vector3.DOWN * 2.2, 1))
		if not hit.is_empty() and (hit["normal"] as Vector3).y >= 0.7:
			var spot: Vector3 = hit["position"]
			var depth: float = f.pool.surface_y() - spot.y
			if depth <= 0.12 and _uncovered(spot):
				f.next_up = hit["normal"]
				f.from = f.at
				f.to = spot
				f.heading = atan2(-(spot.x - f.at.x), -(spot.z - f.at.z))
				f.air = 0.001
				return
		f.wait = randf_range(1.6, 4.0)


func _show_frog(crowd: MultiMesh, index: int, f: Frog) -> void:
	var hop: float = sin(clampf(f.air, 0.0, 1.0) * PI) if f.air > 0.0 else 0.0
	var pitch: float = (0.35 - f.air * 0.7) if f.air > 0.0 else 0.0
	var lean: Vector3 = f.up.slerp(f.next_up, clampf(f.air, 0.0, 1.0)) if f.air > 0.0 else f.up
	var basis := Basis(Quaternion(Vector3.UP, lean)) * Basis(Vector3.UP, f.heading) * Basis(Vector3.RIGHT, pitch)
	crowd.set_instance_transform(index, Transform3D(basis.scaled(Vector3.ONE * f.size), to_local(f.at)))
	crowd.set_instance_custom_data(index, Color(f.beat, hop, 0.0, 0.0))
