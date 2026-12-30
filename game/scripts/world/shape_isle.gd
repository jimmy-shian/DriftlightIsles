class_name ShapeIsle
extends Node3D

const KEY: String = "islands"
const ROOT: String = "clay"
const TITLE: String = "試驗島"
const RECORD: String = "isle:clay"
const SHOT: String = "島嶼快照"
const RADIUS: float = 24.0
const SEED: int = 23
const BASIN: Vector4 = Vector4(-8.0, 3.0, 7.0, 4.0)
const BOUND: float = 470.0
const FENCE: float = 1.12
const LUMP: int = 1020
const BITE: float = 1.5
const PATCH: float = 1.5
const CORE_ROOM: float = 4.0
const GLADE: float = 7.0
const HELM_REACH: float = 4.5
const HISTORY_BYTES: int = 2097152
const STUCK_AFTER: float = 12.0
const TURNING: float = 0.02
const WEIGH: float = 0.25
const QUIET: int = 3
const STANDING: String = "島上有建物或植株，無法還原"
const NO_DIG: String = "這裡是核心，不能挖"
const LOADED: String = "島上有建物或植株，無法出航"
const BERTHS: Dictionary = {
	"east": {"title": "主島東側", "at": Vector3(190.0, 12.0, -40.0)},
	"wetland": {"title": "濕地島旁", "at": Vector3(200.0, 6.0, -165.0)},
	"coldland": {"title": "寒地島旁", "at": Vector3(250.0, 30.0, 140.0)},
}
const PROP: Dictionary = {"at": "point", "?size": "point", "?tint": "text"}
const LAND: Dictionary = {
	"id": "text", "origin_id": "text", "core_id": "text", "managed_by": "text", "lineage": ["text"], "core_at": ["number"], "maturity": "number",
	"place": "point", "drift": "point", "yaw": "number", "spin": "number", "props": {"*": PROP},
	"terrain": {"size": "point", "origin": "point", "data": "text", "kinds": "text"},
}
const LINK: Dictionary = {"kind": "text", "a": "text", "b": "text", "at_a": "point", "at_b": "point", "length": "number"}
const STATE: Dictionary = {
	"version": "number", "sky_water": "number", "center": "point", "islands": [LAND], "dormant": {"*": {}}, "children_made": {"*": "number"},
	"store": {"*": "number"}, "bag": {"*": PROP}, "vault": {"*": PROP}, "links": {"made": "number", "links": {"*": LINK}},
	"helm": {"home": "text", "target": ["number"], "target_island": "text"},
	"wounds": [{"island": "text", "radius": "number", "age": "number", "patches": "text", "bytes": "number"}],
	"growth": {"near": {"*": {"a": "text", "b": "text", "at_a": "point", "at_b": "point", "time": "number", "lay": "number", "laid": "number"}}, "first_size": {"*": "number"}, "grown": "number"},
	"relics": {"*": {"island": "text", "record": PROP, "s0": "text", "s1": "text", "parts": ["text"]}},
	"snapshots": {"*": {"root": "text", "islands": {"*": LAND}, "links": {"*": LINK}}},
	"riders": [{"island": "text", "local": "point", "place": "point", "turn": "number"}],
}
const EARTH: Dictionary = {LabVolume.SOIL: "soil", LabVolume.SAND: "sand", LabVolume.STONE: "stone"}

var game: Gameplay
var land_world: LabWorld
var berth: String = "east"
var bound_for: String = ""

var _stuck: float = 0.0
var _nearest: float = INF
var _wait: float = 0.0
var _things: int = -1
var _calm: int = 0
var _lost: Array[AABB] = []
var _placed: Dictionary[String, Transform3D] = {}


func setup(gameplay: Gameplay) -> void:
	game = gameplay


func _ready() -> void:
	add_to_group(Gameplay.SAVE_BLOCK)
	land_world = LabWorld.new()
	land_world.name = "Lands"
	land_world.bound = BOUND
	land_world.show_roots = true
	land_world.history.byte_limit = HISTORY_BYTES
	for place: Dictionary in game.discovery.places:
		var center: Vector3 = place["center"]
		land_world.fences.append(Vector4(center.x, center.y, center.z, float(place["radius"]) * FENCE))
	land_world.fences.append(Vector4(Gameplay.POOL_AT.x, Gameplay.POOL_AT.y, Gameplay.POOL_AT.z, game.pool.radius + game.pool.rim))
	add_child(land_world)
	_found()
	land_world.ride(game.player)
	land_world.rider_turned.connect(_on_turned)
	land_world.helm.arrived.connect(_on_arrived)
	land_world.helm.stopped.connect(func() -> void: bound_for = "")
	land_world.island_split.connect(game.travel_points.marks.follow_split)
	land_world.occupied = _occupied
	land_world.settle.slumped.connect(func(_id: String, _columns: int) -> void: game.hud.toast("地面塌落", 1.6))


func _found() -> void:
	var at: Vector3 = BERTHS["east"]["at"]
	var land: LabIsland = land_world.found(ROOT, LabVolume.island(SEED, RADIUS, 11.0, 3.0, BASIN), LabSpace.far(at.x, at.y, at.z))
	land.glade = GLADE
	land_world.helm.take(ROOT)
	var bowl: float = land.volume.top_at(Vector3(BASIN.x, 0.0, BASIN.y))
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			land.water.pour(land.volume.to_cell(Vector3(BASIN.x + x, bowl + 1.0, BASIN.y + z)), 2200)
	berth = "east"
	bound_for = ""
	land_world.history.take(SHOT, ROOT)


func root_land() -> LabIsland:
	return land_world.island(ROOT)


func save_key() -> String:
	return KEY


func export_state() -> Dictionary:
	var state: Dictionary = land_world.export_state()
	state["berth"] = berth
	state["bound_for"] = bound_for
	state["lost"] = _lost.map(func(box: AABB) -> Array: return [box.position.x, box.position.y, box.position.z, box.size.x, box.size.y, box.size.z])
	return state


func import_state(data: Variant) -> void:
	if not sound(data):
		return
	var at: Vector3 = game.player.global_position
	var heading: float = game.player.visual.rotation.y
	land_world.import_state(data)
	land_world.history.byte_limit = HISTORY_BYTES
	root_land().glade = GLADE
	berth = str(data.get("berth", "")) if BERTHS.has(str(data.get("berth", ""))) else ""
	bound_for = str(data.get("bound_for", "")) if BERTHS.has(str(data.get("bound_for", ""))) else ""
	if bound_for == "" and land_world.helm.is_sailing():
		land_world.helm.cancel()
	if not land_world.helm.is_sailing():
		bound_for = ""
	_placed.clear()
	for id: String in land_world.islands:
		_placed[id] = land_world.island(id).transform
	_lost.clear()
	_calm = 0
	var rows: Variant = data.get("lost", [])
	for row: Variant in rows if rows is Array else []:
		if row is Array and row.size() == 6 and row.all(func(part: Variant) -> bool: return (part is float or part is int) and is_finite(float(part))) and row.slice(3).all(func(part: Variant) -> bool: return part >= 0.0):
			_lost.append(AABB(Vector3(row[0], row[1], row[2]), Vector3(row[3], row[4], row[5])))
	_things = -1
	var under: LabIsland = land_world.island(str(land_world.riders[0]["island"]))
	if under != null:
		under.finish_now()
	else:
		game.player.global_position = at
		game.player.visual.rotation.y = heading
		game.player.reset_physics_interpolation()


static func sound(data: Variant) -> bool:
	if not _fits(data, STATE) or int(data["version"]) != LabWorld.VERSION or not (data["helm"]["target"] as Array).size() in [0, 3]:
		return false
	var ids: Dictionary = {}
	for land: Dictionary in data["islands"]:
		if ids.has(land["id"]) or not land.has("water") or not _sound_land(land):
			return false
		ids[land["id"]] = true
	for link: Dictionary in data["links"]["links"].values():
		if not ids.has(link["a"]) or not ids.has(link["b"]):
			return false
	for shot: Dictionary in data["snapshots"].values():
		if not (shot["islands"] as Dictionary).values().all(_sound_land):
			return false
	for wound: Dictionary in data["wounds"]:
		var raw: PackedByteArray = _opened(wound["patches"], int(wound["bytes"]))
		var parts: Variant = null if raw.is_empty() else bytes_to_var(raw)
		if not parts is Array or parts.size() != 3 or not parts[0] is Vector3 or not parts[1] is Dictionary or not parts[2] is Dictionary:
			return false
	return ids.has(ROOT)


static func _fits(value: Variant, form: Variant) -> bool:
	if form is Array:
		return value is Array and (value as Array).all(func(part: Variant) -> bool: return _fits(part, form[0]))
	if form is Dictionary:
		if not value is Dictionary:
			return false
		if form.has("*"):
			return (value as Dictionary).values().all(func(part: Variant) -> bool: return _fits(part, form["*"]))
		for key: String in form:
			var plain: String = key.trim_prefix("?")
			if not (value as Dictionary).has(plain) and plain != key:
				continue
			if not (value as Dictionary).has(plain) or not _fits(value[plain], form[key]):
				return false
		return true
	match form:
		"text":
			return value is String
		"point":
			return value is Array and value.size() == 3 and (value as Array).all(func(part: Variant) -> bool: return _fits(part, "number") and absf(part) < 1.0e6)
	return absf(Garden.number(value, INF)) < 1.0e15


static func _opened(text: String, count: int) -> PackedByteArray:
	if count <= 0 or count > 1 << 26:
		return PackedByteArray()
	var raw: PackedByteArray = Marshalls.base64_to_raw(text)
	var plain: PackedByteArray = PackedByteArray() if raw.is_empty() else raw.decompress(count, FileAccess.COMPRESSION_ZSTD)
	return plain if plain.size() == count else PackedByteArray()


static func _sound_land(land: Dictionary) -> bool:
	var terrain: Dictionary = land["terrain"]
	var count: int = 1
	for span: Variant in terrain["size"]:
		if int(span) < 3 or int(span) > 512:
			return false
		count *= int(span)
	if not (land["core_at"] as Array).size() in [0, 3] or _opened(terrain["data"], count).is_empty() or _opened(terrain["kinds"], count).is_empty():
		return false
	var water: Variant = land.get("water")
	return water == null or (_fits(water, {"cells": "text", "spill": [["number"]], "count": "number"}) and int(water["count"]) == count and not _opened(water["cells"], count * 4).is_empty() and (water["spill"] as Array).all(func(lost: Array) -> bool: return lost.size() == 4))


func land_at(point: Vector3) -> LabIsland:
	for id: String in land_world.islands:
		var land: LabIsland = land_world.island(id)
		if _on_land(land, land.to_island(point)):
			return land
	return null


func _on_land(land: LabIsland, local: Vector3) -> bool:
	return local.distance_to(land.middle) < land.reach + 2.0 and (land_world.carries(land, local) or land_world.on_water(land, local))


func _holds(land: LabIsland) -> bool:
	for box: AABB in game.build.boxes_near(land.to_scene(land.middle), land.reach + 2.0):
		if _on_land(land, land.to_island(Vector3(box.get_center().x, box.position.y + 0.1, box.get_center().z))):
			return true
	return game.life.garden.rows().any(func(row: Dictionary) -> bool: return _on_land(land, land.to_island(row["at"])))


func _occupied(at: Vector3, reach: float) -> bool:
	if not game.build.boxes_near(at, reach).is_empty():
		return true
	if game.life.companions.bodies.values().any(func(found: Companions.Body) -> bool: return found.animal.at.distance_to(at) < reach):
		return true
	return game.life.garden.rows().any(func(row: Dictionary) -> bool: return (row["at"] as Vector3).distance_to(at) < reach)


func is_quiet() -> bool:
	return _calm >= QUIET


func near_helm(at: Vector3) -> bool:
	var land: LabIsland = root_land()
	return land != null and land.core_at.is_finite() and land.to_scene(land.core_at).distance_to(at) < HELM_REACH


func landing_point() -> Vector3:
	var land: LabIsland = root_land()
	return land_world.lifted(land, land.core_at + Vector3(2.6, 0.2, 0.0))


func refusal(at: Vector3) -> String:
	var land: LabIsland = land_at(at)
	if land == null:
		return "這裡挖不動"
	if land.core_at.is_finite() and land.to_scene(land.core_at).distance_to(at) < CORE_ROOM:
		return NO_DIG
	if not game.build.boxes_near(at, BITE + 0.5).is_empty():
		return "旁邊有石頭或建物，挖不了"
	return ""


func _footed(box: AABB, shapes: Dictionary[String, LabVolume]) -> float:
	var feet: float = 0.0
	for id: String in shapes:
		var land: LabIsland = land_world.island(id)
		for corner: Vector2 in [Vector2(0.5, 0.5), Vector2(0.1, 0.1), Vector2(0.9, 0.1), Vector2(0.1, 0.9), Vector2(0.9, 0.9)]:
			var foot: Vector3 = land.to_island(box.position + Vector3(box.size.x * corner.x, 0.0, box.size.z * corner.y))
			for high: float in [0.2, 0.0, -0.2, -0.4, -0.6]:
				feet += shapes[id].density(foot + Vector3.UP * high)
	return feet


func dig(at: Vector3) -> Dictionary:
	var before: Dictionary[String, LabVolume] = {}
	var boxes: Dictionary[AABB, bool] = {}
	for id: String in land_world.islands:
		var land: LabIsland = land_world.island(id)
		if land.to_island(at).distance_to(land.middle) > land.reach + BITE + 2.0:
			continue
		before[id] = land.volume.copy()
		for box: AABB in game.build.boxes_near(land.to_scene(land.middle), land.reach + 2.0):
			boxes[box] = true
	var done: Dictionary = land_world.dig(at, BITE)
	if not done.is_empty():
		var after: Dictionary[String, LabVolume] = {}
		for id: String in before.keys() + done["children"]:
			after[id] = land_world.island(id).volume
		var broken: bool = (land_world.history.undo_list.back()["changes"] as Array).any(func(change: Dictionary) -> bool: return change.has("whole"))
		for box: AABB in boxes:
			var gap: Vector3 = at - at.clamp(box.position, box.end)
			if (broken or Vector2(gap.x, gap.z).length() < BITE + 3.0) and _footed(box, after) < _footed(box, before):
				_lost.append(box)
	if loaded():
		_hold_still()
	return _pack(done)


func _pack(done: Dictionary) -> Dictionary:
	var store: Dictionary = land_world.store
	store[LabVolume.SOIL] = int(store.get(LabVolume.SOIL, 0)) + int(store.get(LabVolume.GRASS, 0))
	store[LabVolume.GRASS] = 0
	var found: Dictionary = {}
	for kind: int in EARTH:
		var count: int = floori(float(store.get(kind, 0)) / LUMP)
		if count <= 0:
			continue
		store[kind] = int(store[kind]) - count * LUMP
		found[EARTH[kind]] = count
		for i: int in count:
			game.inventory.add(EARTH[kind], {"category": ItemCatalog.ITEMS[EARTH[kind]]["category"], "origin": ROOT})
	return {"touched": not done.is_empty(), "found": found}


func earth_ready() -> bool:
	return _earth_kind() >= 0


func _earth_kind() -> int:
	for kind: int in EARTH:
		if int(land_world.store.get(kind, 0)) >= LUMP or game.inventory.count(EARTH[kind]) > 0:
			return kind
	return -1


func fill(at: Vector3) -> String:
	var kind: int = _earth_kind()
	if kind < 0:
		return ""
	var had: int = int(land_world.store.get(kind, 0))
	land_world.store[kind] = had + LUMP
	var done: Dictionary = land_world.fill(at, PATCH, kind)
	if done.is_empty():
		land_world.store[kind] = had
		return ""
	if int(land_world.store[kind]) >= LUMP:
		land_world.store[kind] = int(land_world.store[kind]) - LUMP
	else:
		game.inventory.take(EARTH[kind])
	land_world.history._free_riders(land_world.island(done["island"]))
	game.life.garden.lift(at, PATCH + 1.0, PATCH + 1.0)
	return EARTH[kind]


func loaded() -> bool:
	return (land_world.links.group_of(ROOT).get("members", []) as Array).any(func(land: LabIsland) -> bool: return _holds(land))


func _hold_still() -> void:
	land_world.helm.cancel()
	bound_for = ""
	for group: Dictionary in land_world.links.groups:
		group["drift"] = Vector3.ZERO
		group["spin"] = 0.0


func sail(id: String) -> String:
	if loaded():
		return LOADED
	if id == berth or (id == bound_for and land_world.helm.is_sailing()):
		return ""
	var at: Vector3 = BERTHS[id]["at"]
	_ground().call()
	bound_for = id
	berth = ""
	_nearest = INF
	land_world.helm.take(ROOT)
	var middle: Vector3 = root_land().middle
	land_world.helm.sail_to(LabSpace.far(at.x + middle.x, at.y + middle.y, at.z + middle.z))
	return ""


func steer(throttle: float, turn: float, climb: float) -> String:
	if loaded():
		_hold_still()
		return LOADED
	if land_world.helm.is_sailing():
		land_world.helm.cancel()
	_ground().call()
	bound_for = ""
	berth = ""
	land_world.helm.throttle = throttle
	land_world.helm.turn = turn
	land_world.helm.climb = climb
	return ""


func anchor() -> void:
	_hold_still()


func snap() -> bool:
	return land_world.history.take(SHOT, ROOT)


func preview() -> Dictionary:
	return land_world.history.preview(SHOT)


func restore(plan: Dictionary) -> String:
	var ids: Array = (plan.get("islands", {}) as Dictionary).keys() + plan.get("absorb", [])
	if loaded() or _any_holds(ids):
		return STANDING
	var before: Array[Dictionary] = _ground_regions(ids)
	if land_world.helm.is_sailing():
		land_world.helm.cancel()
	bound_for = ""
	var guests: Array[Dictionary] = _guests()
	var why: String = str(land_world.history.restore(SHOT, false, true, plan).get("refuse", ""))
	if why == "":
		_reseat_guests(guests)
		_ground_changed(before, ids)
	return why


func can_take_back() -> bool:
	return not land_world.history.undo_list.is_empty() and land_world.history.undo_list.back()["kind"] == "restore"


func take_back() -> String:
	if not can_take_back():
		return ""
	var ids: Array = (land_world.history.undo_list.back()["scope"] as Dictionary).keys()
	if loaded() or _any_holds(ids):
		return STANDING
	var before: Array[Dictionary] = _ground_regions(ids)
	var guests: Array[Dictionary] = _guests()
	var why: String = land_world.history.undo()
	if why == "":
		_reseat_guests(guests)
		for parent: String in land_world.islands:
			for child: String in land_world.islands:
				if parent != child:
					game.travel_points.marks.follow_split(parent, child)
		_ground_changed(before, ids)
	return why


func _any_holds(ids: Array) -> bool:
	return ids.any(func(id: String) -> bool: return land_world.islands.has(id) and _holds(land_world.island(id)))


func _ground() -> Callable:
	var land: LabIsland = root_land()
	return game.build.ground_changed.bind(land.to_scene(land.middle), land.reach + 2.0, land.reach + 2.0)


func _ground_regions(ids: Array) -> Array[Dictionary]:
	var regions: Array[Dictionary] = []
	for id: String in ids:
		if not land_world.islands.has(id):
			continue
		var land: LabIsland = land_world.island(id)
		regions.append({"at": land.to_scene(land.middle), "reach": land.reach + 2.0})
	return regions


func _ground_changed(before: Array[Dictionary], ids: Array) -> void:
	var regions: Array[Dictionary] = before + _ground_regions(ids)
	for region: Dictionary in regions:
		game.build.ground_changed(region["at"], region["reach"], region["reach"])
	_lift_guests()


const BURIED: float = 40.0


func _guests() -> Array[Dictionary]:
	var friends: Companions = game.life.companions
	var rows: Array[Dictionary] = []
	for id: String in land_world.islands:
		var land: LabIsland = land_world.island(id)
		var frame: Transform3D = _placed.get(id, land.transform)
		for friend: String in game.life.roster.ids():
			var spots: Dictionary[String, Vector3] = {"home": friends.recalled(friend, "home")}
			var found: Companions.Body = friends.bodies.get(friend)
			if found != null and not found.aloft and friend != friends.riding:
				spots["body"] = found.animal.at
			for key: String in spots:
				var local: Vector3 = frame.affine_inverse() * spots[key]
				if spots[key].is_finite() and _on_land(land, local + Vector3.UP * 0.2):
					rows.append({"friend": friend, "key": key, "land": id, "frame": frame, "local": local})
	return rows


func _reseat_guests(rows: Array[Dictionary]) -> void:
	var friends: Companions = game.life.companions
	for id: String in _placed.keys():
		if not land_world.islands.has(id):
			_placed.erase(id)
	var homes: Dictionary[String, Vector3] = {}
	for row: Dictionary in rows:
		var land: LabIsland = game.travel_points.marks.land_of(row["land"])
		if land == null:
			continue
		var local: Vector3 = row["local"]
		if not _on_land(land, local + Vector3.UP * 0.2):
			for id: String in land_world.islands:
				if _on_land(land_world.island(id), local + Vector3.UP * 0.2):
					land = land_world.island(id)
					break
		if land.id == row["land"]:
			continue
		var frame: Transform3D = _placed.get(land.id, land.transform)
		if row["key"] == "home":
			homes[row["friend"]] = frame * local
		elif friends.bodies.has(row["friend"]):
			friends.carry(row["friend"], frame * (row["frame"] as Transform3D).affine_inverse())
	for friend: String in homes:
		friends.remember(friend, "home", homes[friend])


func _lift_guests() -> void:
	var friends: Companions = game.life.companions
	for friend: String in friends.bodies:
		var found: Companions.Body = friends.bodies[friend]
		if found.aloft or friend == friends.riding:
			continue
		for id: String in land_world.islands:
			var land: LabIsland = land_world.island(id)
			var local: Vector3 = (_placed.get(id, land.transform) as Transform3D).affine_inverse() * found.animal.at
			var rise: float = 0.0
			while rise < BURIED and land.volume.density(local + Vector3.UP * (rise + 0.5)) >= LabVolume.SOLID:
				rise += 0.25
			if rise > 0.0 and rise < BURIED:
				friends.carry(friend, Transform3D(Basis.IDENTITY, Vector3.UP * (rise + 0.5)))
				break


func _on_arrived() -> void:
	berth = bound_for
	if bound_for != "":
		game.hud.toast("已抵達%s" % BERTHS[bound_for]["title"], 2.4, "lab_anchor")
	bound_for = ""


func _on_turned(_node: Node3D, by: float) -> void:
	if game.follow != null:
		game.follow.yaw = wrapf(game.follow.yaw + by, -PI, PI)


func _weigh(delta: float) -> void:
	_wait -= delta
	var things: int = game.build.count() + game.life.garden.count() * 100000
	if _wait > 0.0 and things == _things:
		return
	_wait = WEIGH
	_things = things
	land_world.pinned.clear()
	if things == 0:
		return
	for id: String in land_world.islands:
		if _holds(land_world.island(id)):
			land_world.pinned[id] = true
	var helm: LabHelm = land_world.helm
	var driven: bool = helm.is_sailing() or helm.throttle != 0.0 or helm.turn != 0.0 or helm.climb != 0.0
	if driven and land_world.is_pinned(land_world.links.group_of(ROOT)):
		_hold_still()
		game.hud.toast("島上有建物或植株，已停駐", 2.4, "lab_anchor")


func _settle_ground() -> void:
	for id: String in land_world.islands:
		if not land_world.island(id).is_settled():
			_calm = 0
			return
	_calm = mini(_calm + 1, QUIET)
	if _calm < QUIET:
		return
	for box: AABB in _lost:
		game.build.ground_lost(box.grow(0.05))
	_lost.clear()


func _carry_guests() -> void:
	var friends: Companions = game.life.companions
	for id: String in land_world.islands:
		var land: LabIsland = land_world.island(id)
		var was: Transform3D = _placed.get(id, land.transform)
		_placed[id] = land.transform
		if was == land.transform:
			continue
		var back: Transform3D = was.affine_inverse()
		game.life.power.carry_ice(land.transform * back, func(at: Vector3) -> bool: return land_world.on_water(land, back * at))
		for friend: String in game.life.roster.ids():
			for key: String in ["home", "at"]:
				var spot: Vector3 = friends.recalled(friend, key)
				if spot.is_finite() and _on_land(land, back * spot + Vector3.UP * 0.2):
					friends.remember(friend, key, land.transform * (back * spot))
		for friend: String in friends.bodies:
			var found: Companions.Body = friends.bodies[friend]
			var local: Vector3 = back * found.animal.at
			if not found.aloft and friend != friends.riding and local.distance_to(land.middle) < land.reach + 2.0 and (land_world.carries(land, local + Vector3.UP * 0.2) or land.water.depth_at(local) > 0.0):
				friends.carry(friend, land.transform * back)


func _physics_process(delta: float) -> void:
	_weigh(delta)
	_settle_ground()
	_carry_guests()
	if not game.discovery.known(RECORD) and game.player.state == Player.State.GROUND and land_world.riders[0]["island"] != "":
		game.discovery.add(RECORD, TITLE, "島嶼")
	if not land_world.helm.is_sailing():
		_nearest = INF
		return
	var land: LabIsland = root_land()
	var left: float = LabSpace.distance(LabSpace.moved(land.place, land.basis * land.middle), land_world.helm.target)
	_stuck += delta
	if left < _nearest - 1.0:
		_nearest = left
		_stuck = 0.0
	elif absf(land.spin) > TURNING:
		_stuck = 0.0
	if _stuck > STUCK_AFTER:
		_hold_still()
		game.hud.toast("航路受阻，已停駐", 2.4, "lab_anchor")
