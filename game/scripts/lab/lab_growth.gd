class_name LabGrowth
extends RefCounted

signal core_formed(id: String)
signal fused(a: String, b: String)

const BEAT: float = 1.0
const RIPEN_TIME: float = 1200.0
const RIPE_SIZE: int = 1500
const SETTLE_TIME: float = 600.0
const REACH: float = 9.0
const STILL: float = 0.12
const NECK: float = 2.6
const LAY_EVERY: float = 8.0
const SWELL_EVERY: float = 20.0
const SWELL_LIMIT: float = 1.25
const GUARD: float = 3.0
const Joinery := preload("res://scripts/lab/lab_joinery.gd")


class CoreView extends Node3D:
	static var _base: ArrayMesh
	static var _bud: ArrayMesh
	static var _orb: SphereMesh
	static var _light: ShaderMaterial
	var _land: LabIsland
	var _cup := MeshInstance3D.new()
	var _pearl := MeshInstance3D.new()
	var _halo := MeshInstance3D.new()
	var _veil := QuadMesh.new()
	var _growth: float
	var _formed: bool
	var _pulse: float = 0.0

	func _ready() -> void:
		_land = get_parent() as LabIsland
		if _base == null:
			_base = Joinery.new().cradle()
			_bud = Joinery.new().bud()
			_bud.surface_set_material(0, LabIsland.materials().craft)
			_base.surface_set_material(0, LabIsland.materials().craft)
			_orb = SphereMesh.new()
			_orb.radius = 0.48
			_orb.height = 1.08
			_orb.radial_segments = 24
			_orb.rings = 12
			var pearl := ShaderMaterial.new()
			pearl.shader = preload("res://shaders/core_orb.gdshader")
			pearl.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
			_orb.material = pearl
			_light = ShaderMaterial.new()
			_light.shader = preload("res://shaders/core_halo.gdshader")
		_cup.mesh = _base
		_pearl.mesh = _orb
		_veil.material = _light
		_halo.mesh = _veil
		for piece: MeshInstance3D in [_cup, _pearl, _halo]:
			piece.visibility_range_end = 190.0
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(piece)
		_growth = _land.maturity
		_formed = _land.core_id != ""
		_land.rebuilt.connect(_anchor)
		_anchor()
		_present()

	func _anchor() -> void:
		var point: Vector3 = _land.core_at if _land.core_at.is_finite() else _land.middle
		point.y = _land.volume.top_at(point)
		visible = point.is_finite()
		if visible:
			position = point
			var slope := Vector2.ZERO
			for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				var delta_y := _land.volume.top_at(point + axis * 0.52) - _land.volume.top_at(point - axis * 0.52)
				if is_finite(delta_y):
					slope += Vector2(axis.x, axis.z) * clampf(delta_y / 1.04, -0.48, 0.48)
			var up := Vector3(-slope.x, 1.0, -slope.y).normalized()
			quaternion = Quaternion(Vector3.UP, up)

	func _process(delta: float) -> void:
		if not _formed and _land.core_id != "":
			_formed = true
			_pulse = 1.0
			_anchor()
		if _growth == _land.maturity and _pulse == 0.0:
			return
		_growth = move_toward(_growth, _land.maturity, delta * 0.9)
		_pulse = maxf(_pulse - delta, 0.0)
		_present()

	func _present() -> void:
		var bloom: float = sin(_pulse * PI)
		var rise: float = smoothstep(0.0, 1.0, _growth)
		_cup.mesh = _base if _formed else _bud
		_cup.visible = _growth > 0.0
		_cup.scale = Vector3.ONE * (0.1 + 0.9 * smoothstep(0.0, 0.84, _growth))
		_pearl.visible = _growth > 0.08
		_pearl.scale = Vector3.ONE * (0.035 + 0.965 * rise + 0.13 * bloom)
		_pearl.position.y = 0.15 + rise * 1.0 + 0.15 * bloom
		if not _formed:
			_pearl.scale = Vector3(0.47, 0.72, 0.47) * _cup.scale.x
			_pearl.position.y = 0.64 * _cup.scale.x
		_halo.visible = _formed and _pearl.visible
		_halo.position = _pearl.position
		_veil.size = Vector2.ONE * (0.24 + 2.65 * rise + 1.3 * bloom)


static func show_core(land: LabIsland) -> void:
	if not land.origin_id.is_empty():
		add_core(land)


static func add_core(land: LabIsland) -> void:
	var view := CoreView.new()
	view.name = "GrowthCore"
	land.add_child(view)


var pace: float = 1.0
var near: Dictionary = {}
var first_size: Dictionary = {}
var grown: int = 0
var last_ms: float = 0.0
var worst_ms: float = 0.0

var _world: LabWorld
var _clock: float = 0.0
var _swell: float = 0.0
var _rng := RandomNumberGenerator.new()


func _init(world: LabWorld) -> void:
	_world = world
	_rng.seed = 41


func step(delta: float) -> void:
	_clock += delta
	if _clock < BEAT:
		return
	var from: int = Time.get_ticks_usec()
	var span: float = _clock * pace
	_clock = 0.0
	_swell += span
	for id: String in _world.islands.keys():
		_ripen(_world.islands[id], span)
	if _swell > SWELL_EVERY:
		_swell = 0.0
		for id: String in _world.islands.keys():
			_accrete(_world.islands[id])
	_draw_together(span)
	last_ms = (Time.get_ticks_usec() - from) / 1000.0
	worst_ms = maxf(worst_ms, last_ms)


func ripeness(land: LabIsland) -> float:
	var bulk: float = clampf(float(land.solid_units) / RIPE_SIZE, 0.0, 1.0)
	var calm: float = 1.0 if land.drift.length() < STILL * 4.0 else 0.4
	var green: int = 0
	for prop_id: String in land.props:
		if land.props[prop_id].get("kind", "") == "plant":
			green += 1
	return bulk * calm * (0.6 + 0.4 * minf(green / 3.0, 1.0))


func _ripen(land: LabIsland, span: float) -> void:
	if land.core_id != "":
		return
	land.maturity = minf(land.maturity + span / RIPEN_TIME * ripeness(land), 1.0)
	if land.maturity < 1.0:
		return
	land.core_id = "core:" + land.id
	land.managed_by = land.core_id
	land.core_at = Vector3(land.middle.x, land.volume.top_at(land.middle), land.middle.z)
	if is_nan(land.core_at.y):
		land.core_at = land.middle
	core_formed.emit(land.id)


func _accrete(land: LabIsland) -> void:
	if land.origin_id == "":
		return
	if not first_size.has(land.id):
		first_size[land.id] = land.solid_units
	if land.solid_units >= int(first_size[land.id]) * SWELL_LIMIT:
		return
	for attempt: int in 6:
		var angle: float = _rng.randf() * TAU
		var out := Vector3(cos(angle), _rng.randf_range(-0.7, 0.1), sin(angle)).normalized()
		var at: Vector3 = land.middle + out * land.reach
		while at.distance_to(land.middle) > 1.0 and land.volume.density(at) < LabVolume.SOLID:
			at -= out
		if _busy(land, at, 2.0):
			continue
		_lay(land, at + out * 0.5, 1.9, LabVolume.SOIL)
		return


func _busy(land: LabIsland, at: Vector3, radius: float) -> bool:
	if land.props_near(at, radius + GUARD) or _world.is_occupied(land.to_scene(at), radius + GUARD):
		return true
	for rider: Dictionary in _world.riders:
		if land.to_island((rider["node"] as Node3D).global_position).distance_to(at) < radius + GUARD:
			return true
	return false


func _lay(land: LabIsland, at: Vector3, radius: float, kind: int) -> void:
	_world.make_room(land, at, radius)
	var laid: Dictionary = land.volume.fill(at, radius, kind)
	grown += int(laid["spent"])
	if laid["touched"]:
		land.touch(laid["low"], laid["high"])
		land.stretch(at, radius, laid["spent"])


func _key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


func _draw_together(span: float) -> void:
	var ids: Array = _world.islands.keys()
	for i: int in ids.size():
		for j: int in range(i + 1, ids.size()):
			var a: LabIsland = _world.islands[ids[i]]
			var b: LabIsland = _world.islands[ids[j]]
			var key: String = _key(a.id, b.id)
			if _joined(a.id, b.id):
				near.erase(key)
				continue
			var gap: float = a.to_scene(a.middle).distance_to(b.to_scene(b.middle)) - a.reach - b.reach
			if gap > REACH or (a.drift - b.drift).length() > STILL or absf(a.spin - b.spin) > 0.01:
				near.erase(key)
				continue
			if not near.has(key):
				var ends: Array[Vector3] = closest(a, b)
				if ends.is_empty() or ends[0].distance_to(ends[1]) > REACH:
					continue
				near[key] = {"a": a.id, "b": b.id, "at_a": a.to_island(ends[0]), "at_b": b.to_island(ends[1]), "time": 0.0, "lay": 0.0, "laid": 0}
			_approach(key, near[key], a, b, span)


func _approach(key: String, pair: Dictionary, a: LabIsland, b: LabIsland, span: float) -> void:
	var from: Vector3 = a.to_scene(pair["at_a"])
	var to: Vector3 = b.to_scene(pair["at_b"])
	if from.distance_to(to) > REACH + 2.0:
		near.erase(key)
		return
	pair["time"] = float(pair["time"]) + span
	if pair["time"] < SETTLE_TIME:
		return
	pair["lay"] = float(pair["lay"]) + span
	if pair["lay"] < LAY_EVERY:
		return
	pair["lay"] = 0.0
	var steps: int = maxi(ceili(from.distance_to(to) * 0.5 / 1.0), 1)
	var share: float = float(int(pair["laid"]) + 1) / steps
	var here: Vector3 = from.lerp(to, minf(share, 1.0) * 0.5)
	var there: Vector3 = to.lerp(from, minf(share, 1.0) * 0.5)
	if _busy(a, a.to_island(here), 0.0) or _busy(b, b.to_island(there), 0.0):
		return
	_lay(a, a.to_island(here), NECK, LabVolume.SOIL)
	_lay(b, b.to_island(there), NECK, LabVolume.SOIL)
	pair["laid"] = int(pair["laid"]) + 1
	if share >= 1.0 and touching(a.id, b.id):
		near.erase(key)
		_world.links.tie(LabLinks.FUSED, a.id, pair["at_a"], b.id, pair["at_b"])
		fused.emit(a.id, b.id)


func hurry(a_id: String, b_id: String) -> bool:
	var key: String = _key(a_id, b_id)
	if not near.has(key):
		_draw_together(0.0)
	if not near.has(key):
		return false
	near[key]["time"] = maxf(near[key]["time"], SETTLE_TIME)
	return true


func _joined(a: String, b: String) -> bool:
	for link: Dictionary in _world.links.links.values():
		if link["kind"] == LabLinks.FUSED and ((link["a"] == a and link["b"] == b) or (link["a"] == b and link["b"] == a)):
			return true
	return false


func closest(a: LabIsland, b: LabIsland) -> Array[Vector3]:
	var to: Vector3 = b.to_scene(b.middle)
	var from := Vector3.ZERO
	for pass_index: int in 3:
		var one: Vector3 = _nearest(a, a.to_island(to))
		if not one.is_finite():
			return []
		from = a.to_scene(one)
		var two: Vector3 = _nearest(b, b.to_island(from))
		if not two.is_finite():
			return []
		to = b.to_scene(two)
	return [from, to]


func _nearest(land: LabIsland, local: Vector3) -> Vector3:
	var volume: LabVolume = land.volume
	var best: float = INF
	var found := Vector3.INF
	for y: int in range(1, volume.size.y, 2):
		for z: int in range(1, volume.size.z, 2):
			var row: int = volume.size.x * (z + volume.size.z * y)
			var at := volume.origin + Vector3(0, y, z)
			var aside: float = (at.y - local.y) * (at.y - local.y) + (at.z - local.z) * (at.z - local.z) + maxf(land.middle.y + 4.0 - at.y, 0.0) * 2.0
			if aside >= best:
				continue
			for x: int in range(1, volume.size.x, 2):
				if volume.data[row + x] >= LabVolume.SOLID:
					var off: float = volume.origin.x + x - local.x
					var far: float = aside + off * off
					if far < best:
						best = far
						found = Vector3(volume.origin.x + x, at.y, at.z)
	return found


func touching(a_id: String, b_id: String) -> bool:
	var a: LabIsland = _world.island(a_id)
	var b: LabIsland = _world.island(b_id)
	if a == null or b == null:
		return false
	var small: LabIsland = a if a.volume.data.size() < b.volume.data.size() else b
	var big: LabIsland = b if small == a else a
	var volume: LabVolume = small.volume
	for index: int in volume.data.size():
		if volume.data[index] >= LabVolume.SOLID:
			var local: Vector3 = big.to_island(small.to_scene(volume.to_point(volume.cell_of(index))))
			if big.volume.density(local) >= LabVolume.SOLID:
				return true
	return false


func export_state() -> Dictionary:
	var pairs: Dictionary = {}
	for key: String in near:
		var pair: Dictionary = (near[key] as Dictionary).duplicate()
		for end: String in ["at_a", "at_b"]:
			pair[end] = [pair[end].x, pair[end].y, pair[end].z]
		pairs[key] = pair
	return {"near": pairs, "first_size": first_size.duplicate(), "grown": grown}


func import_state(state: Dictionary) -> void:
	near.clear()
	for key: String in state["near"]:
		var pair: Dictionary = (state["near"][key] as Dictionary).duplicate()
		for end: String in ["at_a", "at_b"]:
			pair[end] = Vector3(pair[end][0], pair[end][1], pair[end][2])
		near[key] = pair
	first_size = LabWorld._whole(state["first_size"])
	grown = int(state["grown"])
