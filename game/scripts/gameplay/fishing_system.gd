class_name FishingSystem
extends Node3D

signal phase_changed(phase: Phase)
signal nibble
signal escaped
signal caught(species: Dictionary)
signal released
signal blocked

enum Phase { IDLE, CASTING, WAITING, BITE, REELING, CAUGHT }

const SPECIES: Array[Dictionary] = [
	{"id": "fish_0", "name": "月白小魚", "habitats": ["pond", "spring", "stream"], "weight": 4.0, "surge": 0.55},
	{"id": "fish_1", "name": "暖橘圓鰭", "habitats": ["pond"], "weight": 3.0, "surge": 0.65},
	{"id": "fish_2", "name": "青苔斑斑", "habitats": ["stream", "spring"], "weight": 3.0, "surge": 0.7},
	{"id": "fish_3", "name": "暮紫長尾", "habitats": ["pond", "spring"], "weight": 1.0, "surge": 0.8},
]
const NEAR_MARGIN: float = 3.0
const BANK_RISE: float = 1.0
const CAST_TIME: float = 0.65
const BITE_WINDOW: float = 1.8
const OVERLOAD_GRACE: float = 1.0
const CELL: float = 3.0
const WATER_REACH: float = 3.2
const SAMPLE_STEP: float = 1.2
const NEAR_REFRESH: float = 0.15
const LATE_PRESS_GRACE: float = 0.6
const CAST_SIDE_DEGREES: float = 30.0
const HOME_DISPLAY: int = 8
const SCHOOL_RADIUS: float = 1.15
const SCHOOL_DEPTH: float = 0.55
const STOCK_REACH: float = 6.0

var player: Player
var sky: DayWeather
var home_pond: PondWater
var paused: bool = false
var spots: Array[Dictionary] = []
var bag: Dictionary = {}
var phase: Phase = Phase.IDLE
var progress: float = 0.0
var tension: float = 0.0
var reeling: bool = false
var species: Dictionary = {}
var spot: Dictionary = {}
var bobber_target: Vector3 = Vector3.ZERO
var reel_target: Vector3 = Vector3.ZERO

var _clock: float = 0.0
var _wait: float = 0.0
var _overload: float = 0.0
var _random := RandomNumberGenerator.new()
var _water: Dictionary = {}
var _near: bool = false
var _near_age: float = 1.0
var _missed: bool = false
var _home: Dictionary = {}
var _schools: Dictionary[String, FishSchool] = {}
var _hooked_home: String = ""
var _float_pool: LabPool
var _float_local: Vector3 = Vector3.ZERO
var _reel_local: Vector3 = Vector3.ZERO


func _ready() -> void:
	_random.randomize()


func home_count(id: String) -> int:
	return int(_home.get(id, {}).get("count", 0))


func export_home() -> Dictionary:
	return _home.duplicate(true)


func restore_home(data: Variant) -> void:
	for id: String in _schools.keys():
		_remove_school(id)
	_home.clear()
	_hooked_home = ""
	if home_pond == null or not data is Dictionary:
		return
	for entry: Dictionary in SPECIES:
		var id: String = entry["id"]
		var row: Variant = (data as Dictionary).get(id)
		if not row is Dictionary or not _number(row.get("count")) or not _number(row.get("x")) or not _number(row.get("z")):
			continue
		if int(row["count"]) <= 0:
			continue
		_home[id] = {"count": int(row["count"]), "x": float(row["x"]), "z": float(row["z"])}
		_sync_school(id)


func set_home_count(id: String, count: int, source: Vector3 = Vector3.INF) -> bool:
	if count < 0:
		return false
	if not _home.has(id):
		if count == 0 or home_pond == null or not source.is_finite() or not home_pond.over_water(source) or not SpeciesBook.is_fish(id):
			return false
		var local: Vector3 = home_pond.to_local(source)
		_home[id] = {"x": local.x, "z": local.z}
	if count == 0:
		_home.erase(id)
		_remove_school(id)
		return true
	_home[id]["count"] = count
	_sync_school(id)
	return true


func take_one(id: String, from_pond: bool) -> bool:
	if from_pond:
		if home_count(id) <= 0 or (phase != Phase.IDLE and _hooked_home == id):
			return false
		return set_home_count(id, home_count(id) - 1)
	if int(bag.get(id, 0)) <= 0:
		return false
	bag[id] = int(bag[id]) - 1
	if bag[id] == 0:
		bag.erase(id)
	return true


func school_point(id: String) -> Vector3:
	if home_pond == null or not _home.has(id):
		return Vector3.INF
	return home_pond.to_global(Vector3(float(_home[id]["x"]), 0.0, float(_home[id]["z"])))


func quiet_spot() -> Vector3:
	if home_pond == null or player == null:
		return Vector3.INF
	var local: Vector3 = _school_center()
	if local.is_finite():
		return home_pond.to_global(local)
	for id: String in _home:
		return school_point(id)
	return Vector3.INF


func _number(value: Variant) -> bool:
	return (value is int or value is float) and absf(float(value)) < 1.0e6


func at_home_bank() -> bool:
	if home_pond == null or player == null or phase != Phase.IDLE or player.state != Player.State.GROUND:
		return false
	for row: Array in _water_around(player.global_position, WATER_REACH):
		var point: Vector3 = row[0]
		if row[1] == "pond" and point.y - player.global_position.y < BANK_RISE and home_pond.over_water(point) and _open_water(point):
			return true
	return false


func _fits_school(point: Vector3) -> bool:
	for row: Dictionary in _home.values():
		if Vector2(point.x - home_pond.global_position.x - float(row["x"]), point.z - home_pond.global_position.z - float(row["z"])).length() < SCHOOL_RADIUS * 1.5:
			return false
	for i: int in 9:
		var angle: float = i * TAU / 8.0
		var edge: Vector3 = point if i == 8 else point + Vector3(cos(angle), 0.0, sin(angle)) * (SCHOOL_RADIUS + 0.3)
		if not home_pond.over_water(edge) or not _open_water(edge) or home_pond.depth_at(edge) < SCHOOL_DEPTH + 0.4:
			return false
	return true


func _school_center() -> Vector3:
	var points: Array[Vector3] = []
	var middle := Vector3.ZERO
	for bucket: Array in _water.values():
		for row: Array in bucket:
			if row[1] == "pond" and home_pond.over_water(row[0]) and absf((row[0] as Vector3).y - home_pond.surface_y()) < 0.5:
				points.append(row[0])
				middle += row[0]
	if points.is_empty():
		return Vector3.INF
	var origin: Vector3 = player.global_position if at_home_bank() else middle / points.size()
	var ideal: float = 4.5 if at_home_bank() else 0.0
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool: return absf(a.distance_to(origin) - ideal) < absf(b.distance_to(origin) - ideal))
	for point: Vector3 in points:
		if _fits_school(point):
			return home_pond.to_local(point)
	return Vector3.INF


func stock_home(id: String) -> bool:
	if int(bag.get(id, 0)) <= 0 or not _settle(id):
		return false
	bag[id] = int(bag[id]) - 1
	if bag[id] == 0:
		bag.erase(id)
	return true


func send_home() -> bool:
	if phase != Phase.CAUGHT:
		return false
	var id: String = species["id"]
	if not (id == _hooked_home and home_count(id) > 0) and not _settle(id):
		return false
	_enter(Phase.IDLE)
	return true


func _settle(id: String) -> bool:
	if home_pond == null:
		return false
	if not _home.has(id):
		var local: Vector3 = _school_center()
		if not local.is_finite():
			return false
		_home[id] = {"count": 0, "x": local.x, "z": local.z}
	_home[id]["count"] += 1
	_sync_school(id)
	return true


func _remove_school(id: String) -> void:
	if _schools.has(id):
		var school: FishSchool = _schools[id]
		_schools.erase(id)
		remove_child(school)
		school.queue_free()


func _sync_school(id: String) -> void:
	var shown: int = mini(home_count(id), HOME_DISPLAY)
	if _schools.has(id) and _schools[id].count == shown:
		return
	_remove_school(id)
	if shown == 0:
		return
	var row: Dictionary = _home[id]
	var school := FishSchool.new()
	school.mesh_path = "res://assets/models/fishing/%s.glb" % id
	school.player = player
	school.count = shown
	school.reach = SCHOOL_RADIUS
	school.in_pond = true
	school.position = to_local(home_pond.to_global(Vector3(row["x"], -SCHOOL_DEPTH, row["z"])))
	_schools[id] = school
	add_child(school)


func _near_stock(id: String, habitat: String) -> bool:
	return habitat == "pond" and _schools.has(id) and home_pond.over_water(bobber_target) and _schools[id].global_position.distance_to(bobber_target) < STOCK_REACH


func load_spots(layout: Dictionary) -> void:
	spots.clear()
	for row: Variant in layout.get("fishing_spots", []):
		var data: Dictionary = row
		var center: Array = data.get("center", [0.0, 0.0, 0.0])
		spots.append({
			"center": Vector3(center[0], center[1], center[2]),
			"radius": float(data.get("radius", 3.0)),
			"habitat": str(data.get("habitat", "pond")),
		})


func load_water(holder: Node) -> void:
	_water.clear()
	for piece: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		var title: String = str(piece.name)
		var habitat: String = "pond" if title.begins_with("pond") else ("spring" if title.contains("spring") else "stream")
		var faces: PackedVector3Array = piece.mesh.get_faces()
		for i: int in range(0, faces.size(), 3):
			var a: Vector3 = piece.global_transform * faces[i]
			var b: Vector3 = piece.global_transform * faces[i + 1]
			var c: Vector3 = piece.global_transform * faces[i + 2]
			var cuts: int = clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / SAMPLE_STEP), 1, 24)
			for u: int in cuts:
				for v: int in cuts - u:
					var wu: float = (u + 0.33) / cuts
					var wv: float = (v + 0.33) / cuts
					_add_water(a + (b - a) * wu + (c - a) * wv, habitat)


func add_water_disc(center: Vector3, radius: float, habitat: String) -> void:
	var cells: int = ceili(radius / SAMPLE_STEP)
	for x: int in range(-cells, cells + 1):
		for z: int in range(-cells, cells + 1):
			var offset := Vector3(x, 0.0, z) * SAMPLE_STEP
			if offset.length() < radius:
				_add_water(center + offset, habitat)


func _add_water(at: Vector3, habitat: String) -> void:
	var key := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	if not _water.has(key):
		_water[key] = []
	var bucket: Array = _water[key]
	for row: Array in bucket:
		if (row[0] as Vector3).distance_squared_to(at) < 0.64:
			return
	bucket.append([at, habitat])


func _water_around(at: Vector3, reach: float) -> Array:
	var rows: Array = []
	var span: int = ceili(reach / CELL)
	var home := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for x: int in range(-span, span + 1):
		for z: int in range(-span, span + 1):
			var key: Vector2i = home + Vector2i(x, z)
			if not _water.has(key):
				continue
			for row: Array in _water[key]:
				var point: Vector3 = row[0]
				if Vector2(point.x - at.x, point.z - at.z).length() <= reach and absf(point.y - at.y) < 3.5:
					rows.append(row)
	for body: Node in get_tree().get_nodes_in_group(WaterBody.GROUP) if is_inside_tree() else []:
		if body is LabPool:
			rows.append_array((body as LabPool).open_water(at, reach, SAMPLE_STEP))
	return rows


func is_near() -> bool:
	return _near


func near_spot() -> Dictionary:
	if player == null or player.state != Player.State.GROUND:
		return {}
	var at: Vector3 = player.global_position
	var closest: Dictionary = {}
	var best: float = INF
	for row: Array in _water_around(at, WATER_REACH):
		var distance: float = (row[0] as Vector3).distance_to(at)
		if distance < best and (row[0] as Vector3).y - at.y < BANK_RISE:
			best = distance
			closest = {"center": row[0], "radius": 1.0, "habitat": row[1]}
	if not closest.is_empty():
		return closest
	for entry: Dictionary in spots:
		var center: Vector3 = entry["center"]
		var flat: float = Vector2(at.x - center.x, at.z - center.z).length()
		if flat <= float(entry["radius"]) + NEAR_MARGIN and center.y - at.y < BANK_RISE and at.y - center.y < 3.5:
			return entry
	return {}


func is_busy() -> bool:
	return phase != Phase.IDLE


func cast() -> bool:
	if phase != Phase.IDLE:
		return false
	spot = near_spot().duplicate()
	if spot.is_empty():
		return false
	_missed = false
	var target: Vector3 = _cast_point(spot["center"])
	if not target.is_finite():
		blocked.emit()
		return false
	bobber_target = target
	reel_target = _reel_point(bobber_target)
	_float_pool = WaterBody.find(get_tree(), bobber_target) as LabPool
	if _float_pool != null:
		_float_local = _float_pool.to_local(bobber_target)
		_reel_local = _float_pool.to_local(reel_target)
	_enter(Phase.CASTING)
	return true


func _cast_point(near: Vector3) -> Vector3:
	var from: Vector3 = player.global_position
	var facing := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, player.camera_yaw)
	var toward := Vector2(facing.x, facing.z).rotated(deg_to_rad(CAST_SIDE_DEGREES))
	var chosen: Vector3 = Vector3.INF
	var best: float = -INF
	for row: Array in _water_around(from, 6.5):
		var point: Vector3 = row[0]
		var offset := Vector2(point.x - from.x, point.z - from.z)
		var score: float = offset.normalized().dot(toward) * 4.0 - absf(offset.length() - 4.5)
		if absf(point.y - near.y) < 0.4 and score > best and _open_water(point):
			best = score
			chosen = point
			# 溪口與池塘相接時，依浮標實際落水處決定棲地。
			spot["habitat"] = row[1]
	if not chosen.is_finite() and _open_water(near):
		return near
	return chosen


func _can_reach(near: Vector3) -> bool:
	if _open_water(near):
		return true
	for row: Array in _water_around(player.global_position, 6.5):
		if absf((row[0] as Vector3).y - near.y) < 0.4 and _open_water(row[0]):
			return true
	return false


func _open_water(point: Vector3) -> bool:
	# 水面網格會延伸到河岸下方。只在拋竿時計算，略過被地面或建物蓋住的樣本。
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3.5, point + Vector3.DOWN * 0.06, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _reel_point(start: Vector3) -> Vector3:
	# 沿著釣線抽樣到岸前，避免把浮標拉上土坡或越過窄溪。
	var end := Vector3(player.global_position.x, start.y, player.global_position.z)
	var count: int = ceili(start.distance_to(end) / 0.4)
	var last: Vector3 = start
	for i: int in range(1, count):
		var point: Vector3 = start.lerp(end, float(i) / count)
		if point.distance_to(end) < 1.6 or not _open_water(point) or _water_around(point, SAMPLE_STEP).is_empty():
			break
		last = point
	return last


func press() -> void:
	match phase:
		Phase.IDLE:
			cast()
		Phase.BITE:
			progress = 0.25
			tension = 0.0
			_overload = 0.0
			_enter(Phase.REELING)
			reeling = true
		Phase.WAITING:
			if not (_missed and _clock < LATE_PRESS_GRACE):
				cancel()
		Phase.REELING:
			reeling = true


func release_press() -> void:
	reeling = false


func keep() -> void:
	if phase != Phase.CAUGHT:
		return
	var id: String = species["id"]
	if id == _hooked_home and home_count(id) > 0:
		_home[id]["count"] -= 1
		if home_count(id) == 0:
			_home.erase(id)
		_sync_school(id)
	bag[id] = int(bag.get(id, 0)) + 1
	_enter(Phase.IDLE)


func let_go() -> void:
	if phase == Phase.CAUGHT:
		_enter(Phase.IDLE)
		released.emit()


func cancel() -> void:
	if phase != Phase.IDLE and phase != Phase.CAUGHT:
		_enter(Phase.IDLE)


func surging() -> bool:
	return phase == Phase.REELING and sin(_clock * 2.1) + sin(_clock * 0.9) * 0.5 > 0.45


func phase_time() -> float:
	return _clock


func _physics_process(delta: float) -> void:
	_near_age += delta
	if _near_age >= NEAR_REFRESH:
		_near_age = 0.0
		if phase == Phase.IDLE:
			var place: Dictionary = near_spot()
			_near = not place.is_empty() and _can_reach(place["center"])
	if phase == Phase.IDLE or phase == Phase.CAUGHT or paused:
		return
	if player.state != Player.State.GROUND or player.horizontal_speed() > 0.6:
		cancel()
		return
	if is_instance_valid(_float_pool):
		bobber_target = _float_pool.to_global(_float_local)
		reel_target = _float_pool.to_global(_reel_local)
		if _float_pool.depth_at(bobber_target) <= 0.0:
			cancel()
			return
	_clock += delta
	match phase:
		Phase.CASTING:
			if _clock >= CAST_TIME:
				_wait = _random.randf_range(2.2, 5.5)
				_enter(Phase.WAITING)
		Phase.WAITING:
			if _clock >= _wait:
				var habitat: String = str(spot.get("habitat", "pond"))
				species = _pick(habitat)
				_hooked_home = species["id"] if _near_stock(species["id"], habitat) else ""
				nibble.emit()
				_enter(Phase.BITE)
		Phase.BITE:
			if _clock >= BITE_WINDOW:
				_missed = true
				_wait = _random.randf_range(1.5, 4.0)
				_enter(Phase.WAITING)
		Phase.REELING:
			_reel(delta)


func _reel(delta: float) -> void:
	var surge: bool = surging()
	var strength: float = species.get("surge", 0.6)
	if reeling:
		progress += delta * (0.07 if surge else 0.3)
		tension += delta * (strength if surge else 0.1)
	else:
		progress -= delta * (0.05 if surge else 0.02)
		tension -= delta * 0.9
	progress = clampf(progress, 0.0, 1.0)
	tension = clampf(tension, 0.0, 1.0)
	_overload = _overload + delta if tension >= 0.999 else maxf(_overload - delta, 0.0)
	if _overload >= OVERLOAD_GRACE:
		escaped.emit()
		_enter(Phase.IDLE)
	elif progress >= 1.0:
		_enter(Phase.CAUGHT)
		caught.emit(species)


func _pick(habitat: String) -> Dictionary:
	var weights := PackedFloat32Array()
	var total: float = 0.0
	for entry: Dictionary in SPECIES:
		var weight: float = _weight(entry, habitat)
		weights.append(weight)
		total += weight
	var roll: float = _random.randf() * total
	for i: int in SPECIES.size():
		roll -= weights[i]
		if weights[i] > 0.0 and roll <= 0.0:
			return SPECIES[i]
	return SPECIES[0]


func _weight(entry: Dictionary, habitat: String) -> float:
	if habitat not in entry["habitats"] and not _near_stock(entry["id"], habitat):
		return 0.0
	# 時段、天候與附近魚群只調整比例，任何時段都能釣到原棲地的魚。
	var weight: float = entry["weight"]
	var id: String = entry["id"]
	if sky != null:
		if id == "fish_3" and sky.phase() in ["dusk", "night"]:
			weight *= 2.0
		if id == "fish_1" and sky.phase() == "day" and sky.weather == "clear":
			weight *= 1.4
		if id == "fish_2" and sky.weather == "rain":
			weight *= 1.6
	for school: FishSchool in get_tree().get_nodes_in_group(FishSchool.GROUP):
		if school.mesh_path.get_file().get_basename() == id:
			weight *= 1.0 + school.presence(bobber_target)
	return weight


func _enter(next: Phase) -> void:
	phase = next
	_clock = 0.0
	reeling = false
	if next == Phase.IDLE or next == Phase.WAITING:
		_hooked_home = ""
	if next == Phase.IDLE:
		progress = 0.0
		tension = 0.0
	for id: String in _schools:
		_schools[id].show_only(home_count(id) - int(id == _hooked_home))
	phase_changed.emit(phase)
