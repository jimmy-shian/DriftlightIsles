class_name OreNodes
extends Node3D

const GatherSystem := preload("res://scripts/gameplay/gather_system.gd")
const DIR: String = "res://assets/models/minerals/"
const KINDS: Dictionary = ItemCatalog.MINERALS
const VEINS: Dictionary = {
	"home": ["quartz", "copper_ore", "iron_ore", "quartz", "copper_ore", "jade"],
	"forest": ["quartz", "iron_ore", "iron_ore", "copper_ore", "quartz"],
	"wetland": ["jade", "copper_ore", "jade", "jade", "quartz"],
	"windland": ["quartz", "iron_ore", "quartz", "iron_ore", "copper_ore"],
	"caveland": ["amethyst", "amethyst", "quartz", "amethyst", "copper_ore", "amethyst", "quartz"],
	"coldland": ["quartz", "amethyst", "quartz", "jade", "quartz"],
}
const REGROW_SECONDS: float = 300.0
const STUB: float = 0.3
const REACH: float = 2.1
const TRIES: int = 90
const TRIES_PER_FRAME: int = 10
const APART: float = 9.0
const SEEN: float = 70.0
const SHUN: Array[String] = ["altar", "arch", "bridge", "terrace_stairs", "isle_stairs", "lanterns"]

var nodes: Array[Dictionary] = []
var world: IslandWorld
var places: Array[Dictionary] = []
var grown: bool = false
var pits: DigPits
var gather: GatherSystem

var _state: Dictionary = {}
var _meshes: Dictionary = {}
var _wait: float = 0.0
var _shunned: Array[DigPlate] = []
var _leaves: Array[DigPlate] = []


func _ready() -> void:
	var soft := SoftMaterials.new(false, 1.2)
	for kind: String in KINDS:
		_meshes[kind] = soft.load_meshes(DIR + kind + ".glb", false)[0]
	_grow.call_deferred()


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	for node: Dictionary in nodes:
		_show(node)


func ripeness(node: Dictionary) -> float:
	var until: float = float(_state.get(node["id"], {}).get("until", 0.0))
	return clampf(1.0 - GatherSystem.wait_left(until, REGROW_SECONDS) / REGROW_SECONDS, 0.0, 1.0)


func _show(node: Dictionary) -> void:
	var ripe: float = ripeness(node)
	var view: MeshInstance3D = node["view"]
	var size: float = float(node["size"]) * lerpf(STUB, 1.0, ripe * ripe)
	if absf(view.scale.x - size) > 0.002:
		view.scale = Vector3.ONE * size
	view.visible = not _covered(node)


func _covered(node: Dictionary) -> bool:
	return gather != null and gather.blocked(node["at"])


func nearest(at: Vector3, reach: float = REACH) -> Dictionary:
	var best: Dictionary = {}
	var gap: float = reach
	for node: Dictionary in nodes:
		var spot: Vector3 = node["at"]
		var far: float = Vector2(spot.x - at.x, spot.z - at.z).length()
		if far < gap and absf(spot.y - at.y) < 1.8 and ripeness(node) >= 1.0 and not _covered(node):
			gap = far
			best = node
	return best


func occupied(at: Vector3, reach: float) -> bool:
	for node: Dictionary in nodes:
		if (node["at"] as Vector3).distance_to(at) < reach:
			return true
	return false


func collect(node: Dictionary, inventory: Inventory) -> bool:
	if ripeness(node) < 1.0 or _covered(node):
		return false
	if not GatherSystem.harvest(node, inventory, _state, REGROW_SECONDS):
		return false
	_show(node)
	return true


func export_state() -> Dictionary:
	return _state.duplicate(true)


func import_state(data: Variant) -> void:
	_state = GatherSystem.restore_timers(data, REGROW_SECONDS)
	for node: Dictionary in nodes:
		_show(node)


func _grow() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for title: String in SHUN:
		var holder: Node = world.get_node_or_null(title)
		if holder == null:
			continue
		for piece: Node in holder.find_children("*", "MeshInstance3D", true, false):
			var plate := DigPlate.new(piece, DigPlate.Role.THING)
			plate.fetch()
			plate.sort_out()
			_shunned.append(plate)
	var random := RandomNumberGenerator.new()
	for place: Dictionary in places:
		random.seed = hash("ore:" + str(place["id"]))
		var kinds: Array = VEINS.get(place["id"], [])
		await _read_leaves(place["id"])
		for i: int in kinds.size():
			var spot: Dictionary = {}
			for turn: int in TRIES:
				if turn % TRIES_PER_FRAME == TRIES_PER_FRAME - 1:
					await get_tree().physics_frame
				spot = _cave_spot(place, random) if place["id"] == "caveland" and i < 4 else _wall_spot(place, random, turn > TRIES * 2 / 3)
				if not spot.is_empty():
					break
			if not spot.is_empty():
				_plant(place["id"], i, kinds[i], spot, random)
	_shunned.clear()
	_leaves.clear()
	grown = true


func _read_leaves(id: String) -> void:
	_leaves.clear()
	var views: Array[Node] = []
	if world.isles.get_node_or_null(id) == null:
		var holder: Node = world.get_node_or_null("clutter_near")
		if holder != null:
			views = holder.find_children("*", "MeshInstance3D", true, false)
	else:
		for part: Node in world.isles.get_node(id).get_children():
			if part is MeshInstance3D and (part as MeshInstance3D).visibility_range_begin <= 0.0 and ("_plants" in str(part.name) or "_green" in str(part.name)):
				views.append(part)
	for view: MeshInstance3D in views:
		for i: int in view.mesh.get_surface_count():
			var plate := DigPlate.new(view, DigPlate.Role.THING, i)
			plate.fetch()
			_leaves.append(plate)
	var plates: Array[DigPlate] = _leaves.duplicate()
	await pits._in_thread(func() -> void:
		for plate: DigPlate in plates:
			plate.sort_out())


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var skip: Array[RID] = []
	if gather != null and gather.build != null:
		for piece: Node in gather.build.get_children():
			if piece is StaticBody3D:
				skip.append((piece as StaticBody3D).get_rid())
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, skip))


func _wall_spot(place: Dictionary, random: RandomNumberGenerator, flat: bool) -> Dictionary:
	var center: Vector3 = place["center"]
	var landing: Vector3 = place["landing"]
	var angle: float = random.randf() * TAU
	var far: float = sqrt(random.randf()) * float(place["radius"]) * 0.8
	var over := Vector3(center.x + cos(angle) * far, landing.y + 14.0, center.z + sin(angle) * far)
	var ground: Dictionary = _ray(over, over + Vector3.DOWN * 40.0)
	if ground.is_empty() or (ground["normal"] as Vector3).y < 0.82:
		return {}
	var foot: Vector3 = ground["position"]
	if flat:
		return _settle(foot, ground["normal"], landing)
	var turn: float = random.randf() * TAU
	for i: int in 6:
		var way := Vector3(cos(turn + i * TAU / 6.0), 0.0, sin(turn + i * TAU / 6.0))
		var wall: Dictionary = _ray(foot + Vector3.UP * 0.75, foot + Vector3.UP * 0.75 + way * 7.0)
		if wall.is_empty() or not _is_land(wall["collider"]) or absf((wall["normal"] as Vector3).y) > 0.62 or (wall["normal"] as Vector3).dot(way) > -0.4:
			continue
		var found: Dictionary = _settle(wall["position"], wall["normal"], landing)
		if not found.is_empty():
			return found
	return {}


func _is_land(body: Node) -> bool:
	return DigPits.BODIES.has(str(body.name).trim_suffix("_whole")) or body.get_parent() != null and body.get_parent().get_parent() == world.isles


func _cave_spot(place: Dictionary, random: RandomNumberGenerator) -> Dictionary:
	var path: Array = world.isles.row("caveland").get("tunnel", [])
	if path.size() < 2:
		return {}
	var center: Vector3 = place["center"]
	var a: Vector3 = center + OuterIsles.vector(path[0]) * Vector3(0.75, 1.0, 0.75)
	var b: Vector3 = center + OuterIsles.vector(path[1]) * Vector3(0.75, 1.0, 0.75)
	var from: Vector3 = a.lerp(b, random.randf())
	var ground: Dictionary = _ray(from, from + Vector3.DOWN * 6.0)
	if ground.is_empty():
		return {}
	from = (ground["position"] as Vector3) + Vector3.UP * 0.8
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized() * (1.0 if random.randf() > 0.5 else -1.0)
	var wall: Dictionary = _ray(from, from + side * 9.0)
	return {} if wall.is_empty() else _settle(wall["position"], wall["normal"], place["landing"])


func _settle(at: Vector3, normal: Vector3, landing: Vector3) -> Dictionary:
	if at.distance_to(landing) < 6.0 or occupied(at, APART) or WaterBody.find(get_tree(), at) != null:
		return {}
	for plate: DigPlate in _shunned:
		if plate.box.grow(4.0).has_point(at) and plate.touches_disc(at, 2.0, -3.0, 3.0):
			return {}
	var stand: Vector3 = at + Vector3(normal.x, 0.0, normal.z).normalized() * 0.9 + Vector3.UP * 0.4
	var floor_hit: Dictionary = _ray(stand, stand + Vector3.DOWN * 1.9)
	if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < 0.7:
		return {}
	var foot: Vector3 = floor_hit["position"]
	if normal.y < 0.7:
		var close: Vector3 = at + Vector3(normal.x, 0.0, normal.z).normalized() * 0.22 + Vector3.UP * 0.3
		var base: Dictionary = _ray(close, close + Vector3.DOWN * 1.8)
		if base.is_empty() or (base["normal"] as Vector3).y < 0.6:
			return {}
		at = base["position"]
		stand = at + Vector3(normal.x, 0.0, normal.z).normalized() * 0.9 + Vector3.UP * 0.4
		floor_hit = _ray(stand, stand + Vector3.DOWN * 1.9)
		if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < 0.7:
			return {}
		foot = floor_hit["position"]
	for plate: DigPlate in _leaves:
		if plate.box.grow(2.0).has_point(at) and (plate.touches_disc(at, 0.7, 0.05, 1.8) or plate.touches_disc(foot, 0.45, 0.05, 1.6)):
			return {}
	if pits.tall_crowd(at, 1.3):
		return {}
	for body: WaterBody in get_tree().get_nodes_in_group(WaterBody.GROUP):
		if body.covers(floor_hit["position"]) and body.level_at(floor_hit["position"]) > (floor_hit["position"] as Vector3).y:
			return {}
	return {"at": at, "normal": normal}


func _plant(isle: String, index: int, kind: String, spot: Dictionary, random: RandomNumberGenerator) -> void:
	var view := MeshInstance3D.new()
	view.mesh = _meshes[kind]
	var normal: Vector3 = ((spot["normal"] as Vector3) + Vector3.UP * 1.5).normalized()
	view.basis = Basis(Quaternion(Vector3.UP, normal)) * Basis(Vector3.UP, random.randf() * TAU)
	view.position = (spot["at"] as Vector3) - normal * 0.04
	view.visibility_range_end = SEEN
	view.visibility_range_end_margin = 4.0
	view.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(view)
	var node: Dictionary = {"id": "%s:ore:%d" % [isle, index], "kind": kind, "isle": isle, "at": spot["at"], "size": random.randf_range(1.15, 1.45), "view": view}
	nodes.append(node)
	_show(node)
