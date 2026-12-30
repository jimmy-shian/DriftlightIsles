class_name DiscoveryLog
extends Node

signal discovered(id: String, title: String)

const INTERVAL: float = 0.4
const ANIMAL_REACH: float = 8.0
const OWL_REACH: float = 12.0
const FLIGHT_REACH: float = 40.0
const MOTH_REACH: float = 8.0
const ISLE_MARGIN: float = 1.15
const NOWHERE: String = "群島之間"
const ISLE_HEIGHT: float = 45.0
const CATEGORIES: Array[String] = ["島嶼", "水域", "洞穴", "動物", "魚", "古蹟"]
const ANIMAL_NAMES: Dictionary = {"sheep": "圓毛羊", "deer": "鹿", "crane": "鶴", "penguin": "企鵝", "bear": "熊", "fox": "狐", "beetle": "甲蟲", "owl": "夜梟", "bird": "飛鳥", "crane_fly": "飛鶴", "butterfly": "光蝶"}
const HOME: String = "home"
const HOME_RADIUS: float = 100.0
const FOREST_RADIUS: float = 55.0
const ISLE_TITLES: Dictionary = {"wetland": "濕地島", "windland": "高風島", "caveland": "洞窟島", "coldland": "寒地島"}

var entries: Dictionary = {}
var places: Array[Dictionary] = []
var player: Player
var world: IslandWorld
var wildlife_source: Callable

var _wait: float = 0.0
var _unread: Dictionary = {}


func setup(island: IslandWorld, traveler: Player) -> void:
	world = island
	player = traveler
	places.clear()
	_isle(HOME, "主島", Vector3.ZERO, HOME_RADIUS, world.point("spawn"))
	_isle("forest", "森林島", world.point("isle_center"), FOREST_RADIUS, world.point("isle_landing"))
	for row: Dictionary in world.isles.rows:
		var id: String = row["id"]
		_isle(id, ISLE_TITLES.get(id, id), world.isles.center(id), float(row["radius"]), world.isles.spot(id, "landing"))


func _isle(id: String, title: String, center: Vector3, radius: float, landing: Vector3) -> void:
	places.append({"id": id, "title": title, "center": center, "radius": radius, "landing": landing})


func place(id: String) -> Dictionary:
	for row: Dictionary in places:
		if row["id"] == id:
			return row
	return {}


func known(id: String) -> bool:
	return entries.has(id)


func add(id: String, title: String, category: String, at: Vector3 = Vector3.INF) -> bool:
	if entries.has(id):
		return false
	var row: Dictionary = {"title": title, "category": category, "time": Time.get_unix_time_from_system()}
	if at.is_finite() or player != null:
		row["isle"] = isle_at(at if at.is_finite() else player.global_position)
	if at.is_finite():
		row["x"] = at.x
		row["y"] = at.y
		row["z"] = at.z
	entries[id] = row
	discovered.emit(id, title)
	return true


func position_of(id: String) -> Vector3:
	var row: Dictionary = entries.get(id, {})
	for key: String in ["x", "y", "z"]:
		if not (row.get(key) is float or row.get(key) is int):
			return Vector3.INF
	var at := Vector3(row["x"], row["y"], row["z"])
	return at if at.is_finite() else Vector3.INF


func of_category(category: String) -> Array[String]:
	var titles: Array[String] = []
	for row: Dictionary in entries.values():
		if row["category"] == category:
			titles.append(row["title"])
	return titles


func isle_at(at: Vector3) -> String:
	for row: Dictionary in places:
		var center: Vector3 = row["center"]
		if Vector2(at.x - center.x, at.z - center.z).length() < float(row["radius"]) * ISLE_MARGIN and absf(at.y - (row["landing"] as Vector3).y) < ISLE_HEIGHT:
			return row["id"]
	return ""


func isle_title(id: String) -> String:
	var row: Dictionary = entries.get(id, {})
	var isle: Variant = row.get("isle")
	if not isle is String:
		var at: Vector3 = position_of(id)
		if not at.is_finite():
			return ""
		isle = isle_at(at)
	return NOWHERE if isle == "" else str(place(isle).get("title", ""))


func time_of(id: String) -> float:
	var stamp: Variant = (entries.get(id, {}) as Dictionary).get("time")
	return float(stamp) if (stamp is float or stamp is int) and is_finite(float(stamp)) else 0.0


func recent() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(entries.keys())
	var order: Dictionary = {}
	for i: int in ids.size():
		order[ids[i]] = i
	ids.sort_custom(func(a: String, b: String) -> bool: return time_of(a) > time_of(b) if time_of(a) != time_of(b) else order[a] > order[b])
	return ids


func catch_fish(species: Dictionary) -> void:
	add("fish:" + str(species["id"]), str(species["name"]), "魚")


func export_state() -> Dictionary:
	return _unread.merged(entries, true).duplicate(true)


func import_state(data: Variant) -> void:
	entries.clear()
	_unread.clear()
	if not data is Dictionary:
		return
	for id: Variant in data:
		var row: Variant = data[id]
		if row is Dictionary and row.get("title") is String and row.get("category") is String:
			entries[str(id)] = (row as Dictionary).duplicate(true)
		else:
			_unread[id] = row


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or player == null:
		return
	_wait = INTERVAL
	scan()


func scan() -> void:
	var at: Vector3 = player.global_position
	if player.state == Player.State.GROUND:
		for row: Dictionary in places:
			var center: Vector3 = row["center"]
			var landing: Vector3 = row["landing"]
			if Vector2(at.x - center.x, at.z - center.z).length() < float(row["radius"]) and absf(at.y - landing.y) < ISLE_HEIGHT:
				add(row["id"], row["title"], "島嶼", landing)
	if player.in_water() or (player.state == Player.State.GROUND and player.wading_depth() > 0.1):
		_scan_water(at)
	_scan_inside(at)
	_scan_animals(at)


func _scan_water(at: Vector3) -> void:
	if world.pond.covers(at):
		add("water:pond", "主島池塘", "水域", at)
	elif player.water is StreamWater and (player.water as StreamWater).record_id != "":
		var stream: StreamWater = player.water
		add(stream.record_id, stream.record_title, "水域", at)
	elif Vector2(at.x - WaterBody.SKY_POOL_AT.x, at.z - WaterBody.SKY_POOL_AT.z).length() < 16.0 and absf(at.y - WaterBody.SKY_POOL_AT.y) < 8.0:
		add("water:skypool", "天池", "水域", WaterBody.SKY_POOL_AT)
	elif at.distance_to(world.isles.center("wetland")) < 25.0:
		add("water:wetland", "濕地湖", "水域", world.isles.center("wetland"))


func _scan_inside(at: Vector3) -> void:
	var path: Array = world.isles.row("caveland").get("tunnel", [])
	if path.size() == 2:
		var center: Vector3 = world.isles.center("caveland")
		var a: Vector3 = center + OuterIsles.vector(path[0]) * 0.6
		var b: Vector3 = center + OuterIsles.vector(path[1]) * 0.6
		if at.distance_to(Geometry3D.get_closest_point_to_segment(at, a, b)) < 4.0:
			add("cave:tunnel", "洞窟通道", "洞穴", center)
	var core: Vector3 = world.core_room.spot("core")
	if at.y < core.y + 2.5 and at.y > core.y - 1.0 and Vector2(at.x - core.x, at.z - core.z).length() < 12.0:
		add("cave:core", "地下控制室", "洞穴", core)


func _scan_animals(at: Vector3) -> void:
	if not wildlife_source.is_valid():
		return
	var wildlife: Wildlife = wildlife_source.call()
	if wildlife == null:
		return
	if not wildlife.is_visible_in_tree():
		return
	for animal: Wildlife.Animal in wildlife.animals:
		if animal.mood != Wildlife.Mood.SLEEP and _new_animal(animal.kind) and animal.at.distance_to(at) < ANIMAL_REACH:
			_meet(animal.kind)
	if wildlife.owls != null and wildlife.owls.visible and _new_animal("owl"):
		for owl: WildlifeOwls.Owl in wildlife.owls.owls:
			if owl.mood != WildlifeOwls.Mood.DOZE and owl.at.distance_to(at) < OWL_REACH:
				_meet("owl")
				break
	if wildlife.sky_life == null or not wildlife.sky_life.visible:
		return
	_scan_flights(wildlife.sky_life, at)
	if not wildlife.rain() and _new_animal("butterfly"):
		for swarm: Dictionary in wildlife.sky_life.moths:
			if (swarm["at"] as Vector3).distance_to(at) < MOTH_REACH:
				_meet("butterfly")
				break


func _scan_flights(sky: WildlifeSky, at: Vector3) -> void:
	for flight: Dictionary in sky.flights:
		var kind: String = flight["kind"]
		if not _new_animal(kind):
			continue
		var gone: PackedFloat32Array = flight["gone"]
		for i: int in gone.size():
			if gone[i] < 0.5 and sky.flight_point(flight, i, sky.time).distance_to(at) < FLIGHT_REACH:
				_meet(kind)
				break


func _new_animal(kind: String) -> bool:
	return ANIMAL_NAMES.has(kind) and not known("animal:" + kind)


func _meet(kind: String) -> void:
	add("animal:" + kind, ANIMAL_NAMES[kind], "動物")
