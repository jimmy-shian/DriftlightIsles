class_name Companions
extends Node3D

const FishingSystem := preload("res://scripts/gameplay/fishing_system.gd")
signal notice(text: String)
signal moved

const AWAKE: float = 90.0
const LEAVE: float = 26.0
const DROP: float = 6.0
const THINK: float = 0.12
const BERTH: float = 0.85
const STUCK: float = 3.0
const NO_ROOM: float = 4.0
const HEEL: float = 2.6
const WANDER: float = 7.0
const HOME_REACH: float = 14.0
const REACH: float = 3.2
const RIDE_REACH: float = 6.0
const RIDE_SIZE: float = 1.9
const RIDE_DROP: float = 0.3
const RIDE_GRACE: float = 0.8
const RISE: float = 0.36
const SHINS: Array[float] = [0.18, 0.3, 0.44]
const FALL: float = 0.75
const FISH_DEPTH: float = 0.55
const FLY_FAR: float = 60.0
const DEEP: float = 12.0
const MISSES: int = 3
const TURNS: Array[float] = [0.0, 0.7, -0.7, 1.4, -1.4]


class Body:
	var id: String = ""
	var species: String = ""
	var animal: Wildlife.Animal
	var crowd: MultiMesh
	var wings: MultiMesh
	var motes: CPUParticles3D
	var goal: Vector3 = Vector3.ZERO
	var anchor: Vector3 = Vector3.ZERO
	var clock: float = 0.0
	var wait: float = 0.0
	var stuck: float = 0.0
	var lost: float = 0.0
	var speed: float = 0.0
	var aloft: bool = false
	var misses: int = 0
	var form: String = ""


var player: Player
var world: IslandWorld
var wildlife: Wildlife
var fishing: FishingSystem
var pits: DigPits
var roster: CompanionRoster
var bodies: Dictionary = {}
var riding: String = ""

var _waiting: Array[String] = []
var _ride_time: float = 0.0
var _ride_stroke: float = 0.55
var _ride_pitch: float = 0.0
var _ride_bank: float = 0.0
var _ride_fold: float = 0.0
var _ride_freq: float = 1.0
var _ride_yaw: float = 0.0
var _time: float = 0.0
var _fish_paint: ShaderMaterial
var _fish_meshes: Dictionary = {}
var _crests: Dictionary = {}
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.seed = 827
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func ready_to_live() -> bool:
	return wildlife != null and wildlife.roaming()


func clear() -> void:
	for id: String in bodies.keys():
		_drop(id)
	_waiting.clear()
	riding = ""


func body(id: String) -> Body:
	return bodies.get(id)


func position_of(id: String) -> Vector3:
	var found: Body = bodies.get(id)
	return found.animal.at if found != null else Vector3.INF


func isle_at(at: Vector3) -> String:
	var near: String = world.isles.nearest(at)
	if near != "":
		return near
	return "forest" if at.distance_to(world.point("isle_center")) < 95.0 else "home"


func isle_origin(isle: String) -> Vector3:
	if isle == "forest":
		return world.point("isle_center")
	if isle == "home":
		return Vector3.ZERO
	return Vector3.INF if world.isles.row(isle).is_empty() else world.isles.center(isle)


func remember(id: String, key: String, at: Vector3) -> void:
	var isle: String = isle_at(at)
	roster.set_spot(id, key, isle, at - isle_origin(isle))


func recalled(id: String, key: String) -> Vector3:
	var row: Dictionary = roster.spot(id, key)
	if row.is_empty():
		return Vector3.INF
	return isle_origin(row["isle"]) + Vector3(float(row["x"]), float(row["y"]), float(row["z"]))


func adopt(id: String, animal: Wildlife.Animal) -> void:
	_make(id, animal.at, animal.heading, animal.size)


func order(id: String, place: String) -> bool:
	var row: Dictionary = roster.row(id)
	if row.is_empty() or place not in ["home", "follow", "stay", "stored"]:
		return false
	if riding == id:
		dismount()
	match place:
		"stored":
			_drop(id)
			roster.put(id, "stored")
		"stay":
			if not bodies.has(id) and not summon(id):
				return false
			var held: Body = bodies.get(id)
			if held == null:
				return false
			if held.aloft and not _touch_down(held):
				return false
			held.anchor = held.animal.at
			held.goal = held.animal.at
			held.clock = 4.0
			held.animal.mood = Wildlife.Mood.STAND
			remember(id, "at", held.animal.at)
			roster.put(id, "stay")
			_spread(bodies[id])
		"follow":
			return summon(id)
		"home":
			return _send_home(id)
	moved.emit()
	return true


func summon(id: String) -> bool:
	var row: Dictionary = roster.row(id)
	if row.is_empty():
		return false
	if riding == id:
		return true
	var species: String = row["species"]
	if SpeciesBook.is_fish(species):
		roster.put(id, "follow")
		_place_fish(id)
		moved.emit()
		return true
	var near: Body = bodies.get(id)
	if near == null or near.animal.at.distance_to(player.global_position) > LEAVE:
		if not _bring(id):
			return false
	roster.put(id, "follow")
	moved.emit()
	return true


func _bring(id: String) -> bool:
	var row: Dictionary = roster.row(id)
	var flies: bool = str(SpeciesBook.row(row["species"])["move"]) == "fly"
	if flies and player.is_flying():
		var beside: Vector3 = _air_spot()
		if beside == Vector3.INF:
			return false
		_make(id, beside, player.visual.global_rotation.y, float(row["size"]))
		_lift(bodies[id])
		return true
	if player.is_flying() or player.in_water():
		return false
	var at: Vector3 = find_ground(player.global_position, _room(row["species"]))
	if at == Vector3.INF:
		return false
	_make(id, at, player.visual.global_rotation.y, float(row["size"]))
	return true


func _send_home(id: String, notify: bool = true) -> bool:
	var row: Dictionary = roster.row(id)
	if SpeciesBook.is_fish(row["species"]):
		var pool: Vector3 = recalled(id, "home")
		if pool == Vector3.INF and not roster.spot(id, "home").is_empty():
			return false
		if pool == Vector3.INF or not _swims(pool):
			pool = fishing.quiet_spot()
			if pool == Vector3.INF or not _swims(pool):
				return false
			remember(id, "home", pool)
		_make(id, pool + Vector3.DOWN * FISH_DEPTH, 0.0, float(row["size"]))
	else:
		var home: Vector3 = recalled(id, "home")
		if home == Vector3.INF:
			return false
		var at: Vector3 = find_ground(home, _room(row["species"]), true)
		if at == Vector3.INF:
			return false
		_make(id, at, 0.0, float(row["size"]))
	(bodies[id] as Body).anchor = recalled(id, "home")
	roster.put(id, "home")
	if notify:
		moved.emit()
	return true


func _stay_put(id: String, at: Vector3) -> void:
	var found: Body = bodies.get(id)
	if found == null or at == Vector3.INF or at.distance_to(found.anchor) > HOME_REACH:
		return
	var anchor: Vector3 = found.anchor
	var row: Dictionary = roster.row(id)
	var spot: Vector3 = at
	if SpeciesBook.is_fish(row["species"]):
		if not _swims(at):
			return
	else:
		spot = find_ground(at, _room(row["species"]), true)
		if spot == Vector3.INF or spot.distance_to(anchor) > HOME_REACH:
			return
	_make(id, spot, roster.turn_of(id), float(row["size"]))
	(bodies[id] as Body).anchor = anchor


func settle_here(id: String) -> bool:
	var found: Body = bodies.get(id)
	if found == null or found.aloft or riding == id:
		return false
	remember(id, "home", found.animal.at)
	found.anchor = found.animal.at
	roster.put(id, "home")
	moved.emit()
	return true


func restore() -> void:
	clear()
	for id: String in roster.ids():
		if _pool_unready(id):
			_waiting.append(id)
		else:
			_restore_one(id)


func _restore_one(id: String) -> void:
	var row: Dictionary = roster.row(id)
	match str(row["place"]):
		"home":
			if not _send_home(id, false):
				_shelter(id)
			else:
				_stay_put(id, recalled(id, "at"))
		"stay":
			var at: Vector3 = recalled(id, "at")
			var spot: Vector3 = Vector3.INF if at == Vector3.INF else find_ground(at, _room(row["species"]), true)
			if SpeciesBook.is_fish(row["species"]):
				spot = at if at != Vector3.INF and _swims(at) else Vector3.INF
			if spot == Vector3.INF:
				_shelter(id)
			else:
				_make(id, spot, roster.turn_of(id), float(row["size"]))
				(bodies[id] as Body).anchor = spot
		"follow":
			if SpeciesBook.is_fish(row["species"]):
				_place_fish(id)
			elif not player.is_flying() and not player.in_water() and not _bring(id):
				_shelter(id)


func _pool_unready(id: String) -> bool:
	var row: Dictionary = roster.row(id)
	if not SpeciesBook.is_fish(row["species"]) or not row["place"] in ["home", "stay"]:
		return false
	return _pit_unready(recalled(id, "home" if row["place"] == "home" else "at"))


func _pit_unready(at: Vector3) -> bool:
	if pits == null or not at.is_finite() or pits.find(at, 0.5) < 0:
		return false
	return pits.pending_at(at) or not pits.ready_at(at)


func _settle_waiting() -> void:
	for id: String in _waiting.duplicate():
		if roster.has(id) and not bodies.has(id) and _pool_unready(id):
			continue
		_waiting.erase(id)
		if roster.has(id) and not bodies.has(id) and roster.row(id)["place"] in ["home", "stay"]:
			_restore_one(id)
			moved.emit()


func _shelter(id: String) -> void:
	_drop(id)
	roster.put(id, "stored")
	notice.emit("%s找不到合適的地方，先安全收好了" % roster.row(id)["name"])


func find_ground(center: Vector3, room: float, near: bool = false) -> Vector3:
	if near:
		for girth: float in [room, minf(room, 0.4)]:
			var here: Vector3 = _stand(center, girth, 0.9)
			if here != Vector3.INF and not _perched(center, here):
				return here
		var filled: Vector3 = _stand(center, room, 3.0)
		if filled != Vector3.INF and not _perched(center, filled):
			return filled
	var back: float = player.visual.global_rotation.y
	for picky: bool in [true, false]:
		for ring: float in ([1.5, 3.0, 5.0] if near else [2.4, 3.4, 4.8]):
			for i: int in 10:
				var turn: float = back + (1.0 if i % 2 == 0 else -1.0) * float((i + 1) / 2) * TAU / 10.0
				var at: Vector3 = center + Vector3(sin(turn), 0.0, cos(turn)) * ring
				var spot: Vector3 = _stand(at, room, 0.9) if near else Vector3.INF
				if spot == Vector3.INF:
					spot = _stand(at, room, 2.5)
				if near and spot != Vector3.INF and _perched(center, spot):
					continue
				if spot == Vector3.INF or absf(spot.y - center.y) > 3.0 or _crowded(spot) or picky and _bushy(spot, room):
					continue
				if not near and not _clear(center + Vector3.UP * 1.1, spot + Vector3.UP * 0.8):
					continue
				return spot
	return Vector3.INF


func _bushy(spot: Vector3, room: float) -> bool:
	if Thicket.bits(spot) != 0:
		return true
	for i: int in 8:
		if Thicket.bits(spot + Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * room) != 0:
			return true
	return false


func _perched(from: Vector3, spot: Vector3) -> bool:
	if spot.y - from.y <= RISE:
		return false
	var hit: Dictionary = _floor(spot + Vector3.UP * 0.1, 0.3)
	return not hit.is_empty() and (hit["collider"] as Node).has_meta("piece")


func make_way() -> void:
	if not is_inside_tree() or not ready_to_live():
		return
	for id: String in bodies.keys():
		var found: Body = bodies.get(id)
		if found == null or found.aloft or id == riding or SpeciesBook.is_fish(found.species):
			continue
		var at: Vector3 = found.animal.at
		if at.distance_to(player.global_position) > AWAKE or _floor(at + Vector3.UP * 0.9, DEEP).is_empty():
			continue
		if _reseat(found) and _pinned(at):
			_step_aside(found)


func _pinned(at: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.25
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.65)
	query.collision_mask = 1
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		if (hit["collider"] as Node).has_meta("piece"):
			return true
	return false


func _step_aside(found: Body) -> void:
	var place: String = roster.row(found.id)["place"]
	var spot: Vector3 = find_ground(found.animal.at, _room(found.species), true)
	if spot == Vector3.INF or spot.distance_to(found.animal.at) < 0.05:
		return
	var anchor: Vector3 = found.anchor
	_make(found.id, spot, found.animal.heading, found.animal.size)
	if place == "stay":
		remember(found.id, "at", spot)
	elif bodies.has(found.id):
		(bodies[found.id] as Body).anchor = anchor
	moved.emit()


func _spread(found: Body) -> void:
	if SpeciesBook.is_fish(found.species) or _elbow(found, found.animal.at) >= 0.0:
		return
	var from: Vector3 = found.animal.at
	for ring: float in [0.8, 1.4, 2.0, 2.8, 3.6]:
		for i: int in 12:
			var turn: float = found.animal.heading + i * TAU / 12.0
			var spot: Vector3 = _stand(from + Vector3(sin(turn), 0.0, cos(turn)) * ring, _room(found.species), 0.9)
			if spot == Vector3.INF or absf(spot.y - from.y) > 1.5 or _perched(from, spot) or _elbow(found, spot) < 0.0:
				continue
			if not _clear(from + Vector3.UP * 0.65, spot + Vector3.UP * 0.65):
				continue
			_make(found.id, spot, found.animal.heading, found.animal.size)
			remember(found.id, "at", spot)
			return


func _elbow(found: Body, at: Vector3) -> float:
	var least: float = INF
	for other: Body in bodies.values():
		if other == found or other.aloft or other.id == riding or SpeciesBook.is_fish(other.species) or absf(other.animal.at.y - at.y) > 1.5:
			continue
		var apart: float = Vector2(other.animal.at.x - at.x, other.animal.at.z - at.z).length()
		if roster.row(other.id)["place"] == "stay":
			apart = minf(apart, Vector2(other.anchor.x - at.x, other.anchor.z - at.z).length())
		least = minf(least, apart - (other.animal.body + found.animal.body) * 0.9)
	return least


func _may_return(found: Body) -> bool:
	var off := Vector2(found.anchor.x - found.animal.at.x, found.anchor.z - found.animal.at.z)
	if off.length() < 0.45 or absf(found.anchor.y - found.animal.at.y) > 2.0:
		return false
	var near := Vector2(found.anchor.x - player.global_position.x, found.anchor.z - player.global_position.z)
	return near.length() > found.animal.body + BERTH + 0.5


func _give_room(found: Body) -> float:
	if player.state != Player.State.GROUND or absf(player.global_position.y - found.animal.at.y) > 1.2:
		return 0.0
	var away := Vector3(found.animal.at.x - player.global_position.x, 0.0, found.animal.at.z - player.global_position.z)
	var gap: float = away.length()
	if gap > found.animal.body + BERTH:
		return 0.0
	var course := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var out: Vector3 = away / gap if gap > 0.05 else player.visual.global_basis.x
	if course.length() > 0.4:
		var side := Vector3(-course.z, 0.0, course.x).normalized()
		out = (out + side * (1.0 if side.dot(out) >= 0.0 else -1.0) * 1.2).normalized()
	found.goal = found.animal.at + out * 1.2
	found.animal.mood = Wildlife.Mood.WALK
	found.clock = maxf(found.clock, 1.0)
	return clampf(player.horizontal_speed() + 0.8, found.animal.speed, 6.0)


func _stand(at: Vector3, room: float, up: float) -> Vector3:
	var hit: Dictionary = _floor(at + Vector3.UP * up, up + 4.0)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.82:
		return Vector3.INF
	var spot: Vector3 = hit["position"]
	if _wet(spot) or not wildlife._open(spot, room):
		return Vector3.INF
	return spot


func _floor(from: Vector3, reach: float) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * reach, 1))


func _clear(from: Vector3, to: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()


func _wet(at: Vector3) -> bool:
	var pool: WaterBody = WaterBody.find(get_tree(), at)
	return pool != null and pool.surface_y() > at.y + 0.2


func _room(species: String) -> float:
	return minf(float(Wildlife.WIDE.get(species, 0.55)), 1.3)


func _air_spot() -> Vector3:
	var turn: Basis = Basis(Vector3.UP, player.visual.global_rotation.y)
	for offset: Vector3 in [Vector3(3.0, 0.8, 1.5), Vector3(-3.0, 0.8, 1.5), Vector3(0.0, 1.5, 4.0), Vector3(0.0, 3.0, 0.0)]:
		var at: Vector3 = player.global_position + turn * offset
		if wildlife._open(at, 0.7) and _clear(player.global_position + Vector3.UP, at + Vector3.UP):
			return at
	return Vector3.INF


func _make(id: String, at: Vector3, heading: float, size: float) -> void:
	var found: Body = bodies.get(id)
	if found == null:
		found = Body.new()
		found.id = id
		found.species = roster.row(id)["species"]
		found.animal = Wildlife.Animal.new()
		found.animal.kind = found.species
		found.animal.index = _free_place()
		var fish: bool = SpeciesBook.is_fish(found.species)
		found.animal.body = 0.2 if fish else wildlife.cast.trait_of(found.species, "radius")
		found.animal.speed = 0.7 if fish else wildlife.cast.trait_of(found.species, "speed")
		found.crowd = wildlife.cast.crowd(self, _fish_mesh(found.species) if fish else wildlife.cast.dress(found.species), 1, AABB(at, Vector3.ONE), Wildlife.GROUND_SEEN, not fish)
		if fish:
			(get_child(get_child_count() - 1) as MultiMeshInstance3D).material_override = _paint()
		if SpeciesBook.can_ride(found.species):
			found.wings = wildlife.cast.crowd(self, wildlife.cast.dress(found.species + "_fly"), 1, AABB(at, Vector3.ONE), Wildlife.GROUND_SEEN, true)
			found.wings.visible_instance_count = 0
		bodies[id] = found
		if not fish:
			wildlife.guests.append(found.animal)
	found.aloft = false
	found.stuck = 0.0
	found.lost = 0.0
	found.speed = 0.0
	found.animal.mood = Wildlife.Mood.STAND
	found.animal.nod = 0.0
	found.animal.at = at
	found.animal.floor_y = at.y
	found.animal.heading = heading
	found.animal.size = size
	found.anchor = at
	found.goal = at
	found.clock = 1.0
	_show(found)


func _free_place() -> int:
	var used: Array = bodies.values().map(func(other: Body) -> int: return other.animal.index)
	var place: int = 0
	while place in used:
		place += 1
	return place


func carry(id: String, shift: Transform3D) -> void:
	var found: Body = bodies[id]
	var animal: Wildlife.Animal = found.animal
	animal.floor_y += (shift * animal.at).y - animal.at.y
	animal.at = shift * animal.at
	animal.heading = wrapf(animal.heading + shift.basis.get_euler().y, -PI, PI)
	found.goal = shift * found.goal
	found.anchor = shift * found.anchor
	if roster.row(id)["place"] == "home":
		remember(id, "home", found.anchor)
	_show(found)


func _reseat(found: Body) -> bool:
	var at: Vector3 = found.animal.at
	var hit: Dictionary = _floor(at + Vector3.UP * 0.9, DEEP)
	if hit.is_empty():
		hit = _floor(at + Vector3.UP * 3.0, DEEP)
	if hit.is_empty():
		found.misses += 1
		if found.misses >= MISSES and roster.row(found.id)["place"] != "follow":
			_shelter(found.id)
			moved.emit()
			return false
		return true
	found.misses = 0
	if _wet(hit["position"]) and roster.row(found.id)["place"] != "follow":
		var dry: Vector3 = find_ground(at, _room(found.species), true)
		if dry == Vector3.INF:
			_shelter(found.id)
		else:
			_make(found.id, dry, found.animal.heading, found.animal.size)
		moved.emit()
		return false
	var level: float = (hit["position"] as Vector3).y
	if level - at.y > RISE and (hit["collider"] as Node).has_meta("piece"):
		_step_aside(found)
		return false
	if absf(level - found.animal.floor_y) > RISE or found.speed < 0.05:
		found.animal.floor_y = level
	return true


func _drop(id: String) -> void:
	var found: Body = bodies.get(id)
	if found == null:
		return
	bodies.erase(id)
	wildlife.guests.erase(found.animal)
	for child: Node in get_children():
		if child is MultiMeshInstance3D and ((child as MultiMeshInstance3D).multimesh == found.crowd or (child as MultiMeshInstance3D).multimesh == found.wings):
			child.queue_free()
	if found.motes != null:
		found.motes.queue_free()


func _paint() -> ShaderMaterial:
	if _fish_paint == null:
		_fish_paint = FishSchool.paint()
	return _fish_paint


func _fish_mesh(species: String) -> ArrayMesh:
	if not _fish_meshes.has(species):
		_fish_meshes[species] = SoftMaterials.new(false, 1.2).load_meshes("res://assets/models/fishing/%s.glb" % species, false)[0]
	return _fish_meshes[species]


func greet(id: String) -> void:
	var found: Body = bodies.get(id)
	if found == null or found.aloft:
		return
	found.animal.mood = Wildlife.Mood.STAND
	found.clock = 4.0
	found.goal = found.animal.at


func nearest(reach: float = REACH) -> String:
	var best: float = reach
	var found: String = ""
	for id: String in bodies:
		var gap: float = (bodies[id] as Body).animal.at.distance_to(player.global_position)
		if gap < best and id != riding:
			best = gap
			found = id
	return found


func ride_reason(id: String) -> String:
	var found: Body = bodies.get(id)
	if found == null or not SpeciesBook.can_ride(found.species):
		return "這位夥伴不能騎乘"
	if riding != "":
		return "已經在背上了"
	if found.animal.at.distance_to(player.global_position) > RIDE_REACH:
		return "靠近一點再騎"
	if player.in_water():
		return "先回到岸上或空中"
	if not _clear(player.global_position + Vector3.UP, found.animal.at + Vector3.UP * 0.8):
		return "中間有東西擋著，繞過去再騎"
	if not wildlife._open(player.global_position + Vector3.UP * 0.5, 1.2):
		return "這裡太窄了，換個開闊的地方"
	return ""


func mount(id: String) -> bool:
	if ride_reason(id) != "":
		return false
	riding = id
	_ride_time = 0.0
	_ride_stroke = 0.72
	_ride_pitch = 0.0
	_ride_bank = 0.0
	_ride_fold = 0.0
	_ride_freq = 1.05
	_ride_yaw = player.visual.global_rotation.y
	_lift(bodies[id])
	if not player.is_flying():
		player.intent.request_takeoff()
	roster.put(id, "ride")
	moved.emit()
	return true


func dismount() -> bool:
	if riding == "":
		return false
	var id: String = riding
	riding = ""
	if player.state == Player.State.OPEN_WING:
		player.intent.request_toggle_wing()
	player.intent.move = Vector2.ZERO
	player.intent.climb = 0.0
	player.intent.thrust = false
	roster.put(id, "follow")
	var found: Body = bodies.get(id)
	if found != null:
		var side: Vector3 = _air_spot()
		if side != Vector3.INF:
			found.animal.at = side
		found.speed = 0.0
		if (not player.is_flying() or side == Vector3.INF) and not _touch_down(found):
			found.lost = 0.0
	moved.emit()
	return true


func _lift(found: Body) -> void:
	found.aloft = true
	found.animal.mood = Wildlife.Mood.FLY
	found.animal.nod = 0.0
	if found.wings != null:
		found.wings.visible_instance_count = 1
	found.crowd.visible_instance_count = 0


func _touch_down(found: Body) -> bool:
	var center: Vector3 = player.global_position if player.state == Player.State.GROUND else found.animal.at
	var at: Vector3 = find_ground(center, _room(found.species))
	if at == Vector3.INF:
		return false
	_make(found.id, at, found.animal.heading, found.animal.size)
	return true


func _physics_process(delta: float) -> void:
	if not ready_to_live():
		return
	_time += delta
	if riding != "":
		_ride_time += delta
		if player.in_water() or (_ride_time > RIDE_GRACE and not player.is_flying()):
			dismount()
	for id: String in bodies.keys():
		var found: Body = bodies.get(id)
		if found == null or id == riding:
			continue
		var place: String = roster.row(id)["place"]
		var gap: float = found.animal.at.distance_to(player.global_position)
		if gap > AWAKE and place != "follow":
			continue
		if SpeciesBook.is_fish(found.species):
			_swim(found, place, delta)
		elif found.aloft:
			_fly(found, delta)
		else:
			_walk(found, place, gap, delta)
		if bodies.has(id):
			_show(found)
	if Engine.get_physics_frames() % 15 == 0:
		_check_hidden()


func _process(_delta: float) -> void:
	if riding == "" or not bodies.has(riding):
		return
	var found: Body = bodies[riding]
	var dt: float = clampf(_delta, 0.001, 0.1)
	var seat: Transform3D = player.visual.get_global_transform_interpolated()
	var yaw: float = player.visual.global_rotation.y
	var turn_rate: float = clampf(wrapf(yaw - _ride_yaw, -PI, PI) / dt, -3.5, 3.5)
	_ride_yaw = yaw
	var speed: float = player.horizontal_speed()
	var vy: float = player.velocity.y
	var climbing: bool = vy > 0.6
	var diving: bool = vy < -1.5 and speed > 4.0
	var target_stroke: float = 1.0 if climbing else (0.32 if diving else lerpf(0.52, 0.78, clampf(speed / 14.0, 0.0, 1.0)))
	var target_freq: float = 1.28 if climbing else (0.62 if diving else lerpf(0.92, 1.15, clampf(speed / 14.0, 0.0, 1.0)))
	var target_fold: float = 0.58 if diving else (0.20 if speed > 10.0 else 0.0)
	var target_pitch: float = clampf(vy * 0.045, -0.34, 0.30)
	var target_bank: float = clampf(-turn_rate * 0.18, -0.36, 0.36)
	var ease: float = 1.0 - exp(-6.5 * dt)
	_ride_stroke = lerpf(_ride_stroke, target_stroke, ease)
	_ride_freq = lerpf(_ride_freq, target_freq, ease)
	_ride_fold = lerpf(_ride_fold, target_fold, 1.0 - exp(-4.8 * dt))
	_ride_pitch = lerpf(_ride_pitch, target_pitch, ease)
	_ride_bank = lerpf(_ride_bank, target_bank, ease)
	found.animal.heading = yaw
	found.animal.at = seat.origin
	found.speed = player.velocity.length()
	found.animal.beat = fposmod(found.animal.beat + dt * wildlife.cast.trait_of("crane_fly", "beat") * _ride_freq * TAU, TAU)
	var bob: float = sin(found.animal.beat - 0.3) * wildlife.cast.trait_of("crane_fly", "flap") * _ride_stroke * 0.045 * RIDE_SIZE
	var facing: Basis = (seat.basis.orthonormalized() * Basis(Vector3.RIGHT, _ride_pitch) * Basis(Vector3.BACK, _ride_bank))
	var pose := Transform3D(facing.scaled(Vector3.ONE * RIDE_SIZE), seat.origin + facing * Vector3(0.0, bob - RIDE_DROP, 0.14))
	_put(found, found.wings, pose, Color(found.animal.beat, _ride_stroke, _ride_fold, 0.0))
	var seen: bool = player.visual.visible
	found.wings.visible_instance_count = 1 if seen else 0
	if found.motes != null:
		found.motes.visible = seen


func _check_hidden() -> void:
	_settle_waiting()
	for id: String in roster.ids():
		var row: Dictionary = roster.row(id)
		if row["place"] != "follow" or bodies.has(id):
			continue
		if SpeciesBook.is_fish(row["species"]):
			_place_fish(id)
		elif _bring(id):
			moved.emit()


func _place_fish(id: String) -> void:
	var at: Vector3 = _water_near()
	if at == Vector3.INF:
		_drop(id)
	else:
		_make(id, at, player.visual.global_rotation.y, float(roster.row(id)["size"]))


func _water_near() -> Vector3:
	var from: Vector3 = player.global_position
	for ring: float in [1.6, 3.2, 5.0]:
		for i: int in 8:
			var at: Vector3 = from + Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * ring
			var pool: WaterBody = WaterBody.find(get_tree(), at + Vector3.DOWN * 0.4)
			if pool != null and absf(pool.surface_y() - from.y) < 4.0:
				at.y = pool.surface_y() - FISH_DEPTH
				if _swims(at):
					return at
	return Vector3.INF


func _swims(at: Vector3) -> bool:
	var pool: WaterBody = WaterBody.find(get_tree(), at + Vector3.DOWN * 0.1)
	if pool == null or pool.depth_at(at) < FISH_DEPTH + 0.35:
		return false
	return _clear(Vector3(at.x, pool.surface_y() + 0.02, at.z), Vector3(at.x, pool.surface_y() - FISH_DEPTH - 0.2, at.z))


func _swim(found: Body, place: String, delta: float) -> void:
	var animal: Wildlife.Animal = found.animal
	found.wait -= delta
	found.clock -= delta
	if place != "follow" and found.wait <= 0.0:
		found.wait = 1.0
		if not _swims(animal.at) and not _pit_unready(animal.at):
			if place != "home" or not _send_home(found.id):
				_shelter(found.id)
				moved.emit()
			return
	if place == "follow":
		if found.wait <= 0.0:
			found.wait = 0.4
			if animal.at.distance_to(player.global_position) > 14.0 or not _swims(animal.at):
				_place_fish(found.id)
				return
		if found.clock <= 0.0:
			found.clock = 0.8
			var by: Vector3 = _water_near()
			if by != Vector3.INF and by.distance_to(animal.at) > 1.2:
				found.goal = by
	elif found.clock <= 0.0:
		found.clock = _random.randf_range(2.0, 5.0)
		var aim: Vector3 = found.anchor + Vector3(_random.randf_range(-1.4, 1.4), 0.0, _random.randf_range(-1.4, 1.4))
		aim.y = animal.at.y
		if _swims(aim):
			found.goal = aim
	var way: Vector3 = found.goal - animal.at
	if way.length() < 0.15:
		found.speed = move_toward(found.speed, 0.0, delta)
	else:
		found.speed = move_toward(found.speed, 3.0 if way.length() > 3.0 else animal.speed, delta * 2.0)
		animal.heading = rotate_toward(animal.heading, atan2(-way.x, -way.z), delta * 3.0)
		var next: Vector3 = animal.at.move_toward(found.goal, found.speed * delta)
		if found.speed > 0.0 and Engine.get_physics_frames() % 6 == 0 and not _swims(next):
			found.goal = animal.at
		else:
			animal.at = next


func _fly(found: Body, delta: float) -> void:
	var animal: Wildlife.Animal = found.animal
	var side: float = 1.0 if animal.index % 2 == 0 else -1.0
	var row: int = animal.index / 2
	var turn := Basis(Vector3.UP, player.visual.global_rotation.y)
	var goal: Vector3 = player.global_position + turn * Vector3(side * (3.2 + row), 1.2, 1.8 + row * 1.6)
	var gap: float = animal.at.distance_to(goal)
	if gap > FLY_FAR:
		var fresh: Vector3 = _air_spot() if player.is_flying() else Vector3.INF
		if fresh != Vector3.INF:
			animal.at = fresh
			gap = animal.at.distance_to(goal)
		elif player.state == Player.State.GROUND and _touch_down(found):
			return
	if player.state == Player.State.GROUND and gap < 8.0:
		found.lost += delta
		if found.lost > 0.6 and _touch_down(found):
			return
		if found.lost > NO_ROOM + 2.0:
			_shelter(found.id)
			moved.emit()
			return
	else:
		found.lost = 0.0
	found.speed = move_toward(found.speed, clampf(gap * 1.4, 0.0, 24.0), delta * 16.0)
	var way: Vector3 = goal - animal.at
	var next: Vector3 = animal.at.move_toward(goal, found.speed * delta)
	if gap > 0.2 and not _clear(animal.at, next + way.normalized() * 0.8):
		next = animal.at + Vector3.UP * 5.0 * delta
	animal.at = next
	var want: float = atan2(-way.x, -way.z) if gap > 2.0 else player.visual.global_rotation.y
	animal.heading = rotate_toward(animal.heading, want, delta * 2.4)
	animal.beat = fposmod(animal.beat + delta * wildlife.cast.trait_of("crane_fly", "beat") * TAU, TAU)


func _walk(found: Body, place: String, gap: float, delta: float) -> void:
	var animal: Wildlife.Animal = found.animal
	if (Engine.get_physics_frames() + animal.index * 7) % 60 == 0 and not _reseat(found):
		return
	found.clock -= delta
	found.wait -= delta
	var follow: bool = place == "follow"
	var high: float = absf(animal.at.y - player.global_position.y)
	if follow and player.state == Player.State.GROUND and (gap > LEAVE or (high > DROP and gap > 4.0) or found.stuck > STUCK):
		if _bring(found.id):
			return
		found.lost += delta
		if found.lost > NO_ROOM:
			_shelter(found.id)
			moved.emit()
			return
	else:
		found.lost = 0.0
	if follow and SpeciesBook.can_ride(found.species) and player.is_flying() and gap > 3.0:
		_lift(found)
		return
	var pace: float = 0.0
	if follow and player.state == Player.State.GROUND:
		if player.horizontal_speed() > 0.4 or gap > HEEL + 4.0:
			found.goal = player.global_position + Basis(Vector3.UP, player.visual.global_rotation.y) * _place_beside(found)
		var away: float = Vector2(found.goal.x - animal.at.x, found.goal.z - animal.at.z).length()
		if away > 1.6 or (animal.mood == Wildlife.Mood.WALK and away > 0.5):
			animal.mood = Wildlife.Mood.WALK
			pace = clampf(animal.speed * 1.2 + away * 0.9, animal.speed, 6.0)
		elif animal.mood == Wildlife.Mood.WALK:
			animal.mood = Wildlife.Mood.STAND
			found.clock = 3.0
	elif place == "home" and found.clock <= 0.0:
		found.clock = _random.randf_range(4.0, 11.0)
		animal.mood = [Wildlife.Mood.STAND, Wildlife.Mood.WALK, Wildlife.Mood.GRAZE, Wildlife.Mood.REST][_random.randi_range(0, 3)]
		if animal.mood == Wildlife.Mood.WALK:
			var turn: float = _random.randf() * TAU
			found.goal = found.anchor + Vector3(cos(turn), 0.0, sin(turn)) * _random.randf_range(1.0, WANDER)
	elif found.clock <= 0.0 and animal.mood != Wildlife.Mood.WALK:
		found.clock = 8.0
		animal.mood = Wildlife.Mood.REST if animal.mood == Wildlife.Mood.STAND and animal.kind != "penguin" else Wildlife.Mood.STAND
	var dodge: float = _give_room(found)
	if dodge > 0.0:
		pace = dodge
	elif place == "stay" and pace == 0.0 and absf(found.anchor.y - animal.floor_y) > 2.0:
		found.anchor = Vector3(animal.at.x, animal.floor_y, animal.at.z)
		remember(found.id, "at", found.anchor)
	elif place == "stay" and _may_return(found):
		found.goal = found.anchor
		animal.mood = Wildlife.Mood.WALK
	if animal.mood == Wildlife.Mood.WALK:
		if pace == 0.0:
			pace = animal.speed
		var way := Vector3(found.goal.x - animal.at.x, 0.0, found.goal.z - animal.at.z)
		if way.length() < 0.4 or animal.nod < -0.12:
			pace = 0.0
			if way.length() < 0.4:
				animal.mood = Wildlife.Mood.STAND
		else:
			pace = _step(found, way.normalized(), pace, delta)
	animal.walk = move_toward(animal.walk, clampf(pace / maxf(animal.speed, 0.1), 0.0, 1.35), delta * 3.0)
	animal.beat = fposmod(animal.beat + pace * delta / (animal.size * wildlife.cast.stride(animal.kind, animal.walk)) * TAU, TAU)
	animal.at.y = lerpf(animal.at.y, animal.floor_y, 1.0 - exp(-9.0 * delta))
	animal.nod = move_toward(animal.nod, Wildlife.POSES[animal.mood], delta)
	var near: Vector3 = player.global_position - animal.at
	var look: float = clampf(angle_difference(animal.heading, atan2(-near.x, -near.z)), -0.9, 0.9) if gap < 7.0 and pace == 0.0 else 0.0
	animal.look = lerpf(animal.look, look, 1.0 - exp(-2.6 * delta))


func _place_beside(found: Body) -> Vector3:
	var order: int = 0
	for id: String in bodies:
		if id == found.id:
			break
		if roster.row(id)["place"] == "follow" and not SpeciesBook.is_fish((bodies[id] as Body).species):
			order += 1
	var side: float = 1.0 if order % 2 == 0 else -1.0
	var line: int = order / 2
	return Vector3(side * (1.9 + found.animal.body * 0.5 + (line % 3) * 0.9), 0.0, 0.8 + line * 1.5)


func _crowded(at: Vector3) -> bool:
	for found: Body in bodies.values():
		if not found.aloft and found.animal.at.distance_squared_to(at) < 1.3:
			return true
	return false


func _step(found: Body, way: Vector3, pace: float, delta: float) -> float:
	var animal: Wildlife.Animal = found.animal
	if found.wait <= 0.0:
		found.wait = THINK
		var open: bool = false
		for turn: float in TURNS:
			var course: Vector3 = way.rotated(Vector3.UP, turn)
			var hit: Dictionary = _probe(animal, course, pace * THINK + 0.15)
			if not hit.is_empty():
				animal.trip = atan2(-course.x, -course.z)
				animal.floor_y = (hit["position"] as Vector3).y
				animal.up = animal.up.lerp(hit["normal"], 0.25).normalized()
				open = turn == 0.0
				animal.stuck = 0
				break
			animal.stuck = 1
		found.stuck = maxf(found.stuck - THINK * 0.5, 0.0) if open else found.stuck + THINK
	if animal.stuck > 0:
		if roster.row(found.id)["place"] != "follow":
			animal.mood = Wildlife.Mood.STAND
			found.stuck = 0.0
		return 0.0
	animal.heading = rotate_toward(animal.heading, animal.trip, delta * 5.0)
	animal.at += Vector3(-sin(animal.trip), 0.0, -cos(animal.trip)) * pace * delta
	return pace


func _probe(animal: Wildlife.Animal, course: Vector3, reach: float) -> Dictionary:
	var hit: Dictionary = _floor(animal.at + course * reach + Vector3.UP * 0.9, 2.0)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.7:
		return {}
	var spot: Vector3 = hit["position"]
	if spot.y - animal.floor_y > RISE or animal.floor_y - spot.y > FALL or _wet(spot):
		return {}
	var facing: float = atan2(-course.x, -course.z)
	var met: int = wildlife.crowding(animal.kind, animal.size, spot, facing)
	if met > 0 and met > wildlife.crowding(animal.kind, animal.size, animal.at, animal.heading):
		return {}
	for other: Body in bodies.values():
		if other.animal == animal or other.aloft or other.id == riding or SpeciesBook.is_fish(other.species) or absf(other.animal.at.y - animal.at.y) > 1.5:
			continue
		var apart := Vector3(other.animal.at.x - animal.at.x, 0.0, other.animal.at.z - animal.at.z)
		if apart.length() < (other.animal.body + animal.body) * 0.9 + reach and apart.dot(course) > 0.0:
			return {}
	var chest: Vector3 = animal.at + Vector3.UP * 0.55
	var ahead: Vector3 = course * (animal.body + reach + 0.1)
	if not _clear(chest, chest + ahead):
		return {}
	for lift: float in SHINS:
		var shin: Vector3 = animal.at + Vector3.UP * lift
		var bar: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(shin, shin + ahead, 1))
		if bar.is_empty() or not (bar["collider"] as Node).has_meta("piece"):
			continue
		var top: Dictionary = _floor(Vector3(bar["position"].x, animal.at.y + 0.9, bar["position"].z) + course * 0.03, 1.4)
		if not top.is_empty() and (top["position"] as Vector3).y - animal.at.y > RISE + 0.05:
			return {}
	return hit


func _show(found: Body) -> void:
	var animal: Wildlife.Animal = found.animal
	if found.aloft:
		if found.wings != null:
			found.wings.visible_instance_count = 1
		if found.motes != null:
			found.motes.visible = true
		var pose := Transform3D(Basis(Vector3.UP, animal.heading).scaled(Vector3.ONE * animal.size), animal.at + Vector3.UP * Wildlife.FLY_LIFT)
		_put(found, found.wings, pose, Color(animal.beat, clampf(found.speed / 6.0, 0.4, 1.0), 0.0, 0.0))
		return
	found.crowd.visible_instance_count = 1
	if found.motes != null:
		found.motes.visible = true
	if found.wings != null:
		found.wings.visible_instance_count = 0
	var tilt: Vector3 = Vector3.UP.lerp(animal.up, Wildlife.LEAN if animal.kind in Wildlife.LONG else 0.6).normalized()
	var turned := Basis(Quaternion(Vector3.UP, tilt)) * Basis(Vector3.UP, animal.heading)
	_put(found, found.crowd, Transform3D(turned.scaled(Vector3.ONE * animal.size), animal.at), Color(animal.beat, animal.walk, animal.nod, animal.look))


func _put(found: Body, crowd: MultiMesh, pose: Transform3D, data: Color) -> void:
	crowd.set_instance_transform(0, pose)
	crowd.set_instance_custom_data(0, data)
	crowd.custom_aabb = AABB(pose.origin - Vector3.ONE * 4.0, Vector3.ONE * 8.0)
	var form: String = roster.row(found.id)["form"]
	if form != found.form:
		found.form = form
		_dress_form(found)
	if found.motes != null:
		_align_form(found, pose)


func _align_form(found: Body, pose: Transform3D) -> void:
	var anchor := Vector3(0.0, 0.085, 0.02)
	var size := 0.43
	var animal := found.animal
	match found.species:
		"penguin":
			anchor = Vector3(0.0, 0.71, -0.018)
			size = 0.79
			pose.basis *= Basis(Vector3.BACK, sin(animal.beat) * wildlife.cast.trait_of(found.species, "waddle") * animal.walk)
		"bear":
			anchor = Vector3(0.0, 1.16, 0.02)
			size = 1.5
		"fox":
			anchor = Vector3(0.0, 0.55, 0.04)
			size = 1.0
		"beetle":
			anchor = Vector3(0.0, 0.17, 0.02)
			size = 0.51
	if not SpeciesBook.is_fish(found.species):
		anchor.y -= wildlife.cast.trait_of(found.species, "drop") * clampf(-animal.nod, 0.0, 1.0)
	var flicker := 1.0 + 0.09 * sin(_time * 9.0 + animal.index) if found.form == "fire" else 1.0
	found.motes.transform = pose * Transform3D(Basis.from_scale(Vector3(1.0, flicker, 1.0) * size), anchor)


func _dress_form(found: Body) -> void:
	if found.motes != null:
		found.motes.queue_free()
		found.motes = null
	if found.form == "":
		return
	var ice := found.form == "ice"
	var ball := SphereMesh.new()
	ball.radius = 0.029
	ball.height = 0.107
	ball.radial_segments = 4
	ball.rings = 1
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color("aeedff") if ice else Color("ffb54b")
	ball.material = paint
	var motes := CPUParticles3D.new()
	motes.amount = 13
	motes.lifetime = 1.25
	motes.local_coords = true
	motes.mesh = ball
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 0.43
	motes.direction = Vector3.UP
	motes.spread = 45.0
	motes.gravity = Vector3(0.0, -0.4 if ice else 0.55, 0.0)
	motes.initial_velocity_max = 0.2
	motes.scale_amount_min = 0.42
	motes.scale_amount_curve = Curve.new()
	motes.scale_amount_curve.add_point(Vector2.ZERO)
	motes.scale_amount_curve.add_point(Vector2(0.32, 1.0))
	motes.scale_amount_curve.add_point(Vector2.RIGHT)
	motes.visibility_range_end = 40.0
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _crests.has(found.form):
		_crests[found.form] = _make_crest(ice)
	var crest := MeshInstance3D.new()
	crest.mesh = _crests[found.form]
	crest.visibility_range_end = 55.0
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.add_child(crest)
	var halo := MeshInstance3D.new()
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/creature_halo.gdshader")
	glow.set_shader_parameter("tint", Vector3(0.19, 0.8, 1.0) if ice else Vector3(1.0, 0.36, 0.08))
	glow.set_shader_parameter("night", 0.95)
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * 1.28
	disc.material = glow
	halo.mesh = disc
	halo.position.y = 0.14
	halo.visibility_range_end = 35.0
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.add_child(halo)
	add_child(motes)
	found.motes = motes


func _make_crest(ice: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [Vector2(0.0, 0.68), Vector2(0.71, 1.0), Vector2(1.0, 0.0)] if ice else [Vector2(0.0, 0.54), Vector2(0.26, 1.0), Vector2(0.56, 0.77), Vector2(0.78, 0.36), Vector2(1.0, 0.0)]
	var colors := [Color("367bc1"), Color("84e5ff"), Color("f2ffff")] if ice else [Color("ffcf45"), Color("fff3a0"), Color("ff9935"), Color("f45c31"), Color("fc8c48")]
	for plume: int in 7:
		var angle := plume * TAU / 6.0
		var side := Vector3(cos(angle), 0.0, sin(angle)) if plume else Vector3.ZERO
		var height := 0.55 if plume == 0 else 0.27 + 0.09 * sin(plume * 2.6)
		var width := 0.105 if plume == 0 else 0.072
		for layer: int in profile.size() - 1:
			for face: int in 6:
				for corner: int in ([0, 1, 2] if layer == profile.size() - 2 else [0, 1, 2, 2, 1, 3]):
					var row := layer + corner / 2
					var ring: Vector2 = profile[row]
					var turn := (face + corner % 2) * TAU / 6.0
					var at := Vector3(cos(turn), 0.0, sin(turn)) * width * ring.y
					at += side * (0.067 + 0.155 * ring.x) + Vector3.UP * height * ring.x
					if not ice:
						at += Vector3(0.048 * sin(ring.x * TAU + angle), 0.0, 0.13 * ring.x * ring.x)
					surface.set_color((colors[row] as Color).darkened(0.085 * (face % 3)).srgb_to_linear())
					surface.add_vertex(at)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(paint)
	return surface.commit()


func keep_spots() -> void:
	for id: String in bodies:
		var found: Body = bodies[id]
		if id != riding and not found.aloft:
			var settled: bool = roster.row(id)["place"] == "stay" and not SpeciesBook.is_fish(found.species)
			remember(id, "at", found.anchor if settled else found.animal.at)
			roster.set_turn(id, found.animal.heading)
