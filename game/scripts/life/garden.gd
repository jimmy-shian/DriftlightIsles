class_name Garden
extends Node3D

const LIMIT: int = 200
const COST: String = "flower"
const APART: float = 0.7
const BUILD_GAP: float = 0.5
const SLOPE: float = 0.8
const AHEAD: float = 1.8
const PICK_REACH: float = 2.6
const SEED_SIZE: float = 0.22
const LOOK_FAR: float = 44.0
const SHOW_FAR: float = 52.0
const GROUND_FAR: float = 60.0
const GROUND_DROP: float = 9.0
const FOLD_SECONDS: float = 0.6
const SOLE_PAD: float = 0.28
const SOLE_REACH: float = 7.0
const MAX_AWAY: float = 30.0 * 86400.0
const PLANTS: Dictionary = {
	"starbloom": {"label": "星鈴花", "seconds": 4500.0, "height": 0.963, "far": Color(0.218, 0.346, 0.08), "glow": 0.0},
	"meadow": {"label": "草原花叢", "seconds": 1800.0, "height": 0.684, "far": Color(0.235, 0.367, 0.085), "glow": 0.0},
	"fern": {"label": "蕨葉", "seconds": 3000.0, "height": 0.816, "far": Color(0.323, 0.474, 0.11), "glow": 0.0},
	"plume": {"label": "羽穗草", "seconds": 5400.0, "height": 1.35, "far": Color(0.275, 0.392, 0.162), "glow": 0.05},
	"reed": {"label": "蘆葦", "seconds": 3600.0, "height": 2.153, "far": Color(0.606, 0.493, 0.297), "glow": 0.0},
}


class Plant:
	var id: int = 0
	var kind: String = ""
	var at: Vector3 = Vector3.ZERO
	var home: float = 0.0
	var age: float = 0.0
	var blocked: bool = false
	var fold: float = 0.0
	var extra: Dictionary = {}


	func grown() -> float:
		return clampf(age / float(PLANTS[kind]["seconds"]), 0.0, 1.0)


	func pose() -> Transform3D:
		var spin: float = fposmod(float(id) * 2.399963, TAU)
		var size: float = lerpf(SEED_SIZE, 1.0, grown()) * (0.88 + 0.2 * fposmod(float(id) * 0.618034, 1.0)) * (1.0 - fold)
		return Transform3D(Basis(Vector3.UP, spin).scaled(Vector3.ONE * size), at)


var player: Player
var inventory: Inventory
var build: BuildSystem
var pits: DigPits

var _plants: Array[Plant] = []
var _next: int = 1
var _odd: Array = []
var _raw: Dictionary = {}
var _views: Dictionary[String, MultiMeshInstance3D] = {}
var _cursor: int = 0
var _beat: int = 0
var _rush: int = 0
var _built: int = 0
var _folding: bool = false
var _stale: bool = false
var _wait: float = 0.0
var _seen_from: Vector3 = Vector3.INF


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	if build != null:
		build.changed.connect(_on_built)
	_refresh()


func count() -> int:
	return _plants.size()


func rows() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for one: Plant in _plants:
		list.append({"id": one.id, "kind": one.kind, "label": PLANTS[one.kind]["label"], "at": one.at, "age": one.age, "grown": one.grown(), "blocked": one.blocked})
	return list


func spot_ahead(who: Player) -> Vector3:
	if who == null or not who.is_inside_tree():
		return Vector3.INF
	var yaw: float = who.visual.global_rotation.y
	var over: Vector3 = who.global_position + Vector3(-sin(yaw), 0.0, -cos(yaw)) * AHEAD
	var hit: Dictionary = _ray(over + Vector3.UP * 1.6, over + Vector3.DOWN * 3.0)
	return hit["position"] if not hit.is_empty() else Vector3.INF


func plant_reason(kind: String, at: Vector3) -> String:
	return str(_look_over(kind, at)["reason"])


func plant(kind: String, at: Vector3) -> bool:
	var found: Dictionary = _look_over(kind, at)
	if str(found["reason"]) != "" or inventory.take(COST).is_empty():
		return false
	var one := Plant.new()
	one.id = _next
	_next += 1
	one.kind = kind
	one.at = found["at"]
	one.home = one.at.y
	one.home = _ground_top(one)
	_plants.append(one)
	_refresh()
	return true


func pick_near(at: Vector3) -> bool:
	if inventory == null or not at.is_finite():
		return false
	var best: Plant = null
	var reach: float = PICK_REACH
	for one: Plant in _plants:
		var gap: float = one.at.distance_to(at)
		if not one.blocked and gap <= reach:
			reach = gap
			best = one
	if best == null or inventory.add(COST) == "":
		return false
	_plants.erase(best)
	_refresh()
	return true


func advance(seconds: float) -> void:
	if not is_finite(seconds) or seconds <= 0.0:
		return
	var step: float = minf(seconds, MAX_AWAY)
	for one: Plant in _plants:
		var full: float = PLANTS[one.kind]["seconds"]
		if not one.blocked and one.age < full:
			one.age = minf(one.age + step, full)
			_stale = true


func export_state() -> Dictionary:
	var list: Array = []
	for one: Plant in _plants:
		var row: Dictionary = one.extra.duplicate(true)
		row.merge({"id": one.id, "kind": one.kind, "x": one.at.x, "y": one.at.y, "z": one.at.z, "home": one.home, "age": one.age, "blocked": one.blocked}, true)
		list.append(row)
	list.append_array(_odd.duplicate(true))
	var state: Dictionary = _raw.duplicate(true)
	state["next"] = _next
	state["plants"] = list
	return state


func import_state(data: Variant) -> void:
	_plants.clear()
	_odd.clear()
	_raw = (data as Dictionary).duplicate(true) if data is Dictionary else {}
	_next = int(clampf(number(_raw.get("next"), 1.0), 1.0, 1.0e9))
	var list: Variant = _raw.get("plants")
	_raw.erase("plants")
	var used: Dictionary = {}
	var fresh: Array[Plant] = []
	if list is Array:
		for item: Variant in list:
			var one: Plant = _read(item)
			if one == null or _plants.size() >= LIMIT:
				_odd.append(item.duplicate(true) if item is Dictionary or item is Array else item)
				continue
			if one.id <= 0 or used.has(one.id):
				fresh.append(one)
			else:
				used[one.id] = true
				_next = maxi(_next, one.id + 1)
			_plants.append(one)
	for one: Plant in fresh:
		one.id = _next
		_next += 1
	_cursor = 0
	_rush = _plants.size()
	_refresh()


static func number(value: Variant, fallback: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return fallback


static func soles(from: BuildSystem, at: Vector3, reach: float) -> Array[Dictionary]:
	if from == null or from.count() == 0 or not from.is_inside_tree():
		return []
	return from.footprints(at, reach, from.count())


static func covered(spots: Array[Dictionary], at: Vector3, margin: float, below: float, above: float) -> bool:
	for spot: Dictionary in spots:
		var gap: Vector3 = at - (spot["at"] as Vector3)
		if -gap.y < -below or -gap.y > above:
			continue
		var wide: Vector2 = (spot["wide"] as Vector2) - Vector2.ONE * SOLE_PAD
		var local: Vector3 = gap.rotated(Vector3.UP, -float(spot["turn"]))
		if Vector2(maxf(absf(local.x) - wide.x, 0.0), maxf(absf(local.z) - wide.y, 0.0)).length() <= margin:
			return true
	return false


func _look_over(kind: String, at: Vector3) -> Dictionary:
	if not PLANTS.has(kind):
		return {"reason": "還不認得這種植物"}
	if _plants.size() >= LIMIT:
		return {"reason": "花園已經種滿了，先取回幾株吧"}
	if inventory == null or inventory.count(COST) < 1:
		return {"reason": "需要一份花草"}
	if not at.is_finite() or not is_inside_tree():
		return {"reason": "前方沒有可以種的地面"}
	var hit: Dictionary = _ray(at + Vector3.UP, at + Vector3.DOWN * 1.5)
	if hit.is_empty():
		return {"reason": "前方沒有可以種的地面"}
	var spot: Vector3 = hit["position"]
	if _on_piece(hit):
		return {"reason": "這裡蓋了東西，換塊泥土吧"}
	if WaterBody.find(get_tree(), spot) != null:
		return {"reason": "這裡是水，種在岸上比較好"}
	if (hit["normal"] as Vector3).y < SLOPE:
		return {"reason": "這裡太陡了，找平一點的地方"}
	if covered(soles(build, spot, SOLE_REACH), spot, BUILD_GAP, 1.5, float(PLANTS[kind]["height"])):
		return {"reason": "離建物太近了，留點空間吧"}
	for one: Plant in _plants:
		if one.at.distance_squared_to(spot) < APART * APART:
			return {"reason": "離另一株太近了，隔開一點"}
	return {"reason": "", "at": spot}


func _read(item: Variant) -> Plant:
	if not item is Dictionary:
		return null
	var row: Dictionary = item
	if not row.get("kind") is String or not PLANTS.has(row["kind"]):
		return null
	var at := Vector3(number(row.get("x"), INF), number(row.get("y"), INF), number(row.get("z"), INF))
	if not at.is_finite():
		return null
	var one := Plant.new()
	one.id = int(clampf(number(row.get("id"), 0.0), 0.0, 1.0e9))
	one.kind = row["kind"]
	one.at = at
	one.home = maxf(number(row.get("home"), at.y), at.y)
	one.age = clampf(number(row.get("age"), 0.0), 0.0, float(PLANTS[one.kind]["seconds"]))
	one.blocked = row.get("blocked") is bool and row["blocked"]
	one.fold = 1.0 if one.blocked else 0.0
	one.extra = row.duplicate(true)
	return one


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, BuildSystem.WORLD_LAYER))


func _on_piece(hit: Dictionary) -> bool:
	var body := hit["collider"] as CollisionObject3D
	return body != null and body.collision_layer & BuildSystem.PIECE_LAYER != 0


func _on_built() -> void:
	_rush = _plants.size()


func _process(delta: float) -> void:
	if _plants.is_empty():
		return
	if build != null and build.count() != _built:
		_built = build.count()
		_rush = _plants.size()
	_beat = (_beat + 1) % 3
	var steps: int = 2 if _rush > 0 else (1 if _beat == 0 else 0)
	for i: int in mini(steps, _plants.size()):
		_cursor = (_cursor + 1) % _plants.size()
		_rush = maxi(_rush - 1, 0)
		_tend(_plants[_cursor])
	if _folding:
		_folding = false
		for one: Plant in _plants:
			var goal: float = 1.0 if one.blocked else 0.0
			if one.fold != goal:
				one.fold = move_toward(one.fold, goal, delta / FOLD_SECONDS)
				_folding = true
		_refresh()
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = 1.0
		if _stale or (player != null and player.global_position.distance_to(_seen_from) > 4.0):
			_refresh()


func _ground_top(one: Plant) -> float:
	return maxf(one.home, one.at.y + (pits.drop_at(one.at) if pits != null and not pits.pending_at(one.at) else 0.0))


func _tend(one: Plant) -> void:
	var shut: bool = covered(soles(build, one.at, SOLE_REACH), one.at, 0.1, 1.5, float(PLANTS[one.kind]["height"]))
	if shut != one.blocked:
		one.blocked = shut
		_folding = true
	if shut or player == null or player.global_position.distance_squared_to(one.at) > GROUND_FAR * GROUND_FAR:
		return
	if pits != null and pits.pending_at(one.at):
		return
	one.home = _ground_top(one)
	var top := Vector3(one.at.x, one.home + 0.6, one.at.z)
	var hit: Dictionary = _ray(top, top + Vector3.DOWN * GROUND_DROP)
	if hit.is_empty() or _on_piece(hit):
		return
	var level: float = (hit["position"] as Vector3).y
	if absf(level - one.at.y) > 0.03:
		one.at.y = level
		_stale = true
		_wait = 0.0


func lift(at: Vector3, reach: float, by: float) -> void:
	for one: Plant in _plants:
		if Vector2(one.at.x - at.x, one.at.z - at.z).length() < reach and absf(one.at.y - at.y) < by:
			one.home = maxf(one.home, one.at.y + by)


func _refresh() -> void:
	_stale = false
	_seen_from = player.global_position if player != null and player.is_inside_tree() else Vector3.INF
	var groups: Dictionary[String, Array] = {}
	for one: Plant in _plants:
		if one.fold < 1.0 and (not _seen_from.is_finite() or one.at.distance_squared_to(_seen_from) < SHOW_FAR * SHOW_FAR):
			if not groups.has(one.kind):
				groups[one.kind] = []
			groups[one.kind].append(one)
	for kind: String in PLANTS:
		if not groups.has(kind):
			if _views.has(kind):
				_views[kind].visible = false
			continue
		if not _views.has(kind):
			_views[kind] = _make_view(kind)
		_fill(_views[kind], kind, groups[kind])


func _fill(view: MultiMeshInstance3D, kind: String, group: Array) -> void:
	var crowd: MultiMesh = view.multimesh
	if crowd.instance_count < group.size():
		crowd.instance_count = mini(ceili(group.size() / 16.0) * 16, LIMIT)
	var far: Color = PLANTS[kind]["far"]
	var tint := Color(far.r, far.g, far.b, LOOK_FAR)
	var box := AABB()
	for i: int in group.size():
		var one: Plant = group[i]
		crowd.set_instance_transform(i, one.pose())
		crowd.set_instance_color(i, Color.WHITE)
		crowd.set_instance_custom_data(i, tint)
		var own := AABB(one.at - Vector3(1.4, 0.2, 1.4), Vector3(2.8, float(PLANTS[kind]["height"]) + 0.8, 2.8))
		box = own if i == 0 else box.merge(own)
	crowd.visible_instance_count = group.size()
	view.custom_aabb = box
	view.visible = true


func _make_view(kind: String) -> MultiMeshInstance3D:
	var scene: Node = (load(Flora.DIR + kind + ".glb") as PackedScene).instantiate()
	var mesh: ArrayMesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh.duplicate()
	scene.free()
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/flora.gdshader")
	skin.set_shader_parameter("wash_map", preload("res://assets/textures/paint_wash.png"))
	skin.set_shader_parameter("meadow_map", preload("res://assets/textures/meadow_wash.png"))
	skin.set_shader_parameter("glow", PLANTS[kind]["glow"])
	ShaderFeed.watch(skin)
	mesh.surface_set_material(0, skin)
	var crowd: MultiMesh = SoftMaterials.crowd(mesh)
	var view: MultiMeshInstance3D = SoftMaterials.crowd_view(crowd)
	view.name = kind.capitalize()
	add_child(view)
	return view
