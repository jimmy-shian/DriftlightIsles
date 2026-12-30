class_name Wildlife
extends Node3D

enum Mood { STAND, GRAZE, WALK, AWAY, REST, SLEEP, FLY }

const THINK: float = 0.12
const AWAKE: float = 130.0
const CLOSE: float = 25.0
const MIDDLE: float = 50.0
const MIDDLE_SKIP: int = 2
const FAR_SKIP: int = 3
const SLOW_FRAME: float = 0.025
const INK_SEEN: float = 30.0
const TIDY: int = 20
const POSES: Array[float] = [0.0, 1.0, 0.0, 0.0, -1.0, -2.0, 0.0]
const HIDDEN_SKIP: int = 6
const GROUND_SEEN: float = 150.0
const SMALL_SEEN: float = 45.0
const MAX_STEP: float = 0.34
const FLAT: float = 0.8
const FOLLOWERS: Array[String] = ["sheep", "deer"]
const FOLLOW_REACH: float = 5.0
const QUEUE_GAP: float = 0.85
const ELBOW: float = 0.75
const TOUCH: float = 0.42
const TRAIL_STEP: float = 0.15
const TRAIL_MAX: int = 60
const FLY_SPEED: float = 7.0
const FLY_LIFT: float = 0.7
const SPARE: float = 1.5
const QUIET_GAP: float = 40.0
const WIDE: Dictionary[String, float] = {"bear": 2.0, "deer": 1.3}
const DARK: Dictionary[String, float] = {"dawn": 0.3, "day": 0.0, "dusk": 0.4, "night": 1.0}
const HERDS: Array[Dictionary] = [
	{"kind": "sheep", "at": Vector3(12, 3, 31), "reach": 17.0, "count": 5, "low": 0.5},
	{"kind": "sheep", "at": Vector3(52, 4, 38), "reach": 16.0, "count": 3, "low": 0.5},
	{"kind": "deer", "at": Vector3(-44, 4, 4), "reach": 18.0, "count": 3, "low": 0.5},
	{"kind": "deer", "at": Vector3(-26, 3, 62), "reach": 16.0, "count": 2, "low": 0.5},
	{"kind": "crane", "at": Vector3(-28, 2, -10), "reach": 13.0, "count": 2, "low": 0.3},
	{"kind": "deer", "isle": "home_isle", "at": Vector3(8, 4, 8), "reach": 26.0, "count": 2, "low": 0.5},
	{"kind": "sheep", "isle": "home_isle", "at": Vector3(30, 3, 4), "reach": 18.0, "count": 3, "low": 0.5},
	{"kind": "crane", "isle": "wetland", "at": Vector3(-14, 2, -10), "reach": 26.0, "count": 5, "low": 0.25, "lake": 18.0},
	{"kind": "sheep", "isle": "windland", "at": Vector3(4, 2, 14), "reach": 22.0, "count": 4, "low": -4.0},
	{"kind": "deer", "isle": "caveland", "at": Vector3(0, 2, 26), "reach": 16.0, "count": 2, "low": -2.0},
	{"kind": "penguin", "isle": "coldland", "at": Vector3(4, 2, 8), "reach": 15.0, "count": 6, "low": -1.0},
	{"kind": "bear", "isle": "coldland", "at": Vector3(-14, 2, -6), "reach": 18.0, "count": 2, "low": -1.0},
	{"kind": "fox", "isle": "coldland", "at": Vector3(-6, 2, 18), "reach": 18.0, "count": 2, "low": -1.0},
	{"kind": "beetle", "at": Vector3(28, 3, 58), "reach": 6.0, "count": 5, "low": 0.5},
	{"kind": "beetle", "isle": "home_isle", "at": Vector3(-14, 4, -16), "reach": 7.0, "count": 5, "low": 0.5},
	{"kind": "beetle", "isle": "caveland", "at": Vector3(10, 2, 24), "reach": 7.0, "count": 4, "low": -2.0},
]
const SWARMS: Array[Dictionary] = [
	{"at": Vector3(22, 3, 22), "count": 6}, {"at": Vector3(-42, 5, -20), "count": 7}, {"at": Vector3(-6, 3, 36), "count": 5}, {"at": Vector3(50, 5, -8), "count": 5},
	{"isle": "home_isle", "at": Vector3(26, 4, 4), "count": 6}, {"isle": "wetland", "at": Vector3(-24, 3, -8), "count": 6}, {"isle": "caveland", "at": Vector3(4, 3, 30), "count": 5},
]


const RECHECK_REACH: float = 60.0
const LONG: Array[String] = ["sheep", "deer", "bear", "fox"]
const TINY: Array[String] = ["beetle", "penguin"]
const LEAN: float = 0.94
const WING: float = 1.3
const REFUGE_SPEED: float = 4.0


class Animal:
	var kind: String = ""
	var body: float = 0.0
	var speed: float = 0.0
	var herd: int = 0
	var index: int = 0
	var at: Vector3 = Vector3.ZERO
	var floor_y: float = 0.0
	var refuge: Vector3 = Vector3.INF
	var heading: float = 0.0
	var goal: Vector3 = Vector3.ZERO
	var up: Vector3 = Vector3.UP
	var size: float = 1.0
	var mood: int = Mood.STAND
	var clock: float = 0.0
	var beat: float = 0.0
	var walk: float = 0.0
	var nod: float = 0.0
	var look: float = 0.0
	var wait: float = 0.0
	var hold: float = 0.0
	var stuck: int = 0
	var owed: float = 0.0
	var trip: float = 0.0
	var takeoff: Vector3 = Vector3.ZERO
	var course: float = 0.0
	var side: float = 1.0
	var ring: float = 12.0
	var high: float = 9.0
	var pinned: bool = false


var animals: Array[Animal] = []
var guests: Array[Animal] = []
var cast := WildlifeCast.new()
var sky_life: WildlifeSky
var owls: WildlifeOwls
var dark: float = 0.0

var _world: IslandWorld
var _grove: Grove
var _player: Player
var _sky: DayWeather
var _crowds: Array[MultiMesh] = []
var _members: Array[Array] = []
var _nearest: Array[float] = []
var _wings: Dictionary[int, MultiMesh] = {}
var _halos: Dictionary[int, MultiMesh] = {}
var _canopies: Dictionary[int, Array] = {}
var _lift: Dictionary[int, float] = {}
var _heads: Array[Animal] = []
var _homes: Array[Vector3] = []
var _trails: Array[PackedVector3Array] = []
var _time: float = 0.0
var _frame: int = 0
var _ready_to_roam: bool = false
var _forms: Dictionary[String, AABB] = {}
var _random := RandomNumberGenerator.new()


func setup(world: IslandWorld, player: Player, sky: DayWeather) -> void:
	_world = world
	_player = player
	_sky = sky


func _ready() -> void:
	_random.seed = 1225
	if cast.traits.is_empty():
		set_process(false)
		return
	sky_life = WildlifeSky.new()
	sky_life.name = "Sky"
	add_child(sky_life)
	sky_life.setup(cast)
	owls = WildlifeOwls.new()
	owls.name = "Owls"
	add_child(owls)
	_populate.call_deferred()


func roaming() -> bool:
	return _ready_to_roam


func kind_of(animal: Animal) -> String:
	return animal.kind


func night() -> bool:
	return _sky != null and _sky.phase() == "night"


func rain() -> bool:
	return _sky != null and _sky.weather == "rain"


func _origin(row: Dictionary) -> Vector3:
	if not row.has("isle"):
		return Vector3.ZERO
	if row["isle"] == "home_isle":
		return _world.point("isle_center")
	return _world.isles.center(row["isle"])


func _populate() -> void:
	_grove = get_node_or_null("../Flora/Grove") as Grove
	for i: int in 3:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	for i: int in HERDS.size():
		_make_herd(i)
	for row: Dictionary in SWARMS:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		var hit: Dictionary = earth_at(_origin(row) + (row["at"] as Vector3) + Vector3.UP * 12.0, 26.0)
		if not hit.is_empty():
			sky_life.add_swarm(hit["position"], row["count"], moth_floors(hit["position"]))
	owls.setup(cast, _world)
	_ready_to_roam = true


func _make_herd(index: int) -> void:
	var herd: Dictionary = HERDS[index]
	var kind: String = herd["kind"]
	var count: int = herd["count"]
	var slots: int = ceili(count * SPARE)
	var home: Vector3 = _origin(herd) + (herd["at"] as Vector3)
	_homes.append(home)
	_heads.append(null)
	_trails.append(PackedVector3Array())
	var members: Array[Animal] = []
	_members.append(members)
	_nearest.append(0.0)
	var reach: float = float(herd["reach"]) + 6.0
	var box := AABB(home - Vector3(reach, 14.0, reach), Vector3(reach * 2.0, 30.0, reach * 2.0))
	var small: bool = kind == "beetle"
	_crowds.append(cast.crowd(self, cast.dress(kind), slots, box, SMALL_SEEN if small else GROUND_SEEN, true))
	if small:
		_halos[index] = cast.crowd(self, cast.halo(1.1), slots, box, SMALL_SEEN, false)
		_halos[index].visible_instance_count = 0
	if kind == "crane":
		_wings[index] = cast.crowd(self, cast.dress("crane_fly"), slots, box.grow(36.0), GROUND_SEEN, true)
		_wings[index].visible_instance_count = 0
		_canopies[index] = _tree_tops(herd, box.grow(30.0))
		_lift[index] = _random.randf_range(8.0, 20.0)
	for i: int in count:
		if not _join(index, i == count - 1 and i > 0):
			push_warning("no ground for " + kind)
	_crowds[index].visible_instance_count = members.size()


func _join(index: int, young: bool) -> bool:
	var herd: Dictionary = HERDS[index]
	var kind: String = herd["kind"]
	var members: Array[Animal] = _members[index]
	var animal := Animal.new()
	animal.herd = index
	animal.index = members.size()
	animal.kind = kind
	animal.body = cast.trait_of(kind, "radius")
	animal.speed = cast.trait_of(kind, "speed")
	var spot: Vector3 = Vector3.INF
	if not members.is_empty() and (kind in FOLLOWERS or kind == "penguin"):
		spot = _pick(index, _heads[index].at, FOLLOW_REACH)
	if spot == Vector3.INF:
		spot = _pick(index, _homes[index], float(herd["reach"]) * 0.75)
	if spot == Vector3.INF:
		return false
	if members.is_empty():
		_heads[index] = animal
	animal.at = spot
	animal.floor_y = spot.y
	animal.up = ground_at(spot + Vector3.UP * 0.5, 1.0).get("normal", Vector3.UP)
	animal.goal = spot
	animal.heading = _random.randf() * TAU
	animal.size = _random.randf_range(0.86, 1.08) * (0.68 if young else 1.0)
	animal.clock = _random.randf_range(0.5, 5.0)
	animal.beat = _random.randf() * TAU
	animal.wait = _random.randf() * THINK
	animals.append(animal)
	members.append(animal)
	_show(animal)
	return true


func detach(animal: Animal) -> bool:
	if animal.mood == Mood.FLY or animal not in animals:
		return false
	var index: int = animal.herd
	var members: Array[Animal] = _members[index]
	members.erase(animal)
	animals.erase(animal)
	if not members.is_empty() and _heads[index] == animal:
		_heads[index] = members[0]
	_trails[index] = PackedVector3Array()
	for i: int in members.size():
		members[i].index = i
		_show(members[i])
	_crowds[index].visible_instance_count = members.size()
	for group: Dictionary[int, MultiMesh] in [_halos, _wings]:
		if group.has(index):
			for i: int in range(members.size(), group[index].instance_count):
				group[index].set_instance_transform(i, WildlifeCast.hidden(animal.at))
	return true


func herd_size(index: int) -> int:
	return _members[index].size() if index < _members.size() else 0


func herd_room(index: int) -> int:
	return _crowds[index].instance_count if index < _crowds.size() else 0


func settle(index: int, wanted: int, watched: bool = true) -> bool:
	if not _ready_to_roam or index >= _members.size():
		return false
	var members: Array[Animal] = _members[index]
	var goal: int = clampi(wanted, 0, herd_room(index))
	var visitor: Vector3 = _player.global_position if _player != null else Vector3.INF
	if members.size() < goal:
		if watched and _homes[index].distance_to(visitor) < QUIET_GAP + float(HERDS[index]["reach"]):
			return false
		if not _join(index, watched):
			return false
		_crowds[index].visible_instance_count = members.size()
		return true
	if members.size() > goal:
		for i: int in range(members.size() - 1, -1, -1):
			var animal: Animal = members[i]
			if animal.mood != Mood.FLY and (not watched or animal.at.distance_to(visitor) > QUIET_GAP):
				return detach(animal)
	return false


func _tree_tops(herd: Dictionary, box: AABB) -> Array:
	var tops: Array = []
	var holder: Node = _world.isles.get_node(str(herd["isle"])) if herd.has("isle") else _world.get_node("clutter_near")
	for piece: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		if herd.has("isle") and (piece.visibility_range_begin > 0.0 or str(piece.name).contains("turf") or str(piece.name).contains("fall") or str(piece.name).contains("ground") or str(piece.name).to_lower().contains("water")):
			continue
		if (piece.global_transform * piece.mesh.get_aabb()).intersects(box):
			tops.append({"shape": piece.mesh.generate_triangle_mesh(), "into": piece.global_transform.affine_inverse(), "box": piece.global_transform * piece.mesh.get_aabb()})
	var made: Dictionary[String, TriangleMesh] = {}
	for sector: Grove.Sector in _grove.sectors if _grove != null else []:
		for crop: Grove.Crop in sector.crops:
			if crop.group == "cover":
				continue
			for row: Array in crop.spots:
				var pose := Transform3D(Basis(Vector3.UP, float(row[3])).scaled(Vector3.ONE * float(row[4])), Vector3(row[0], row[1], row[2]))
				if not box.has_point(pose.origin):
					continue
				if not made.has(crop.kind):
					made[crop.kind] = _grove.shape_of(crop.kind)
				tops.append({"shape": made[crop.kind], "into": pose.affine_inverse(), "box": pose * _grove.box_of(crop.kind)})
	return tops


func ground_at(from: Vector3, drop: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * drop, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not _world.is_ancestor_of(hit["collider"]):
		return {}
	return hit


func earth_at(from: Vector3, drop: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * drop, 1)
	var passed: Array[RID] = []
	for i: int in 24:
		query.exclude = passed
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or _world.is_ancestor_of(hit["collider"]):
			return hit
		passed.append(hit["rid"])
	return {}


func moth_floors(home: Vector3) -> PackedFloat32Array:
	var floors := PackedFloat32Array()
	var half: int = WildlifeSky.MOTH_GRID / 2
	for z: int in range(-half, half + 1):
		for x: int in range(-half, half + 1):
			var hit: Dictionary = earth_at(home + Vector3(x, 0.0, z) * WildlifeSky.MOTH_CELL + Vector3.UP * 5.0, 12.0)
			floors.append(home.y - 6.0 if hit.is_empty() else (hit["position"] as Vector3).y)
	return floors


func dry(herd_index: int, at: Vector3) -> bool:
	var herd: Dictionary = HERDS[herd_index]
	var origin: Vector3 = _origin(herd)
	if herd["kind"] in ["crane", "deer", "fox"]:
		if _world.pond != null and _world.pond.covers(at):
			return false
	if at.y < origin.y + float(herd["low"]):
		return false
	if herd.has("lake") and Vector2(at.x - origin.x, at.z - origin.z).length() < float(herd["lake"]):
		return false
	return true


func _clear_step(herd_index: int, at: Vector3) -> bool:
	if not dry(herd_index, at):
		return false
	return spacious(HERDS[herd_index]["kind"], at)


func form(kind: String) -> AABB:
	if not _forms.has(kind):
		_forms[kind] = cast.dress(kind).get_aabb()
	return _forms[kind]


func spacious(kind: String, at: Vector3) -> bool:
	var mask: int = Thicket.LOW if kind in TINY else Thicket.BOTH
	var box: AABB = form(kind)
	var reach: float = maxf(-box.position.z, box.end.z) + 0.2
	if Thicket.bits(at) & mask != 0:
		return false
	for ring: float in [reach * 0.5, reach]:
		for i: int in 12:
			var turn: float = i * TAU / 12.0
			if Thicket.bits(at + Vector3(cos(turn), 0.0, sin(turn)) * ring) & mask != 0:
				return false
	return true


func crowding(kind: String, size: float, at: Vector3, heading: float) -> int:
	var box: AABB = form(kind)
	var ahead := Vector2(-sin(heading), -cos(heading))
	var aside := Vector2(-ahead.y, ahead.x) * box.size.x * 0.55 * size
	return Thicket.along(Vector2(at.x, at.z) - ahead * box.end.z * size, ahead * box.size.z * size, aside, Thicket.LOW if kind in TINY else Thicket.BOTH)


func _can_enter(animal: Animal, spot: Vector3) -> bool:
	if not dry(animal.herd, spot):
		return false
	var met: int = crowding(animal.kind, animal.size, spot, animal.heading)
	if met > 0 and met > crowding(animal.kind, animal.size, animal.at, animal.heading):
		return false
	var caught: int = snagged(animal.kind, animal.size, spot, animal.heading)
	return caught == 0 or caught <= snagged(animal.kind, animal.size, animal.at, animal.heading)


func _sweeps(animal: Animal, heading: float) -> bool:
	if animal.kind in TINY:
		return false
	var after: int = crowding(animal.kind, animal.size, animal.at, heading) + snagged(animal.kind, animal.size, animal.at, heading)
	return after > 0 and after > crowding(animal.kind, animal.size, animal.at, animal.heading) + snagged(animal.kind, animal.size, animal.at, animal.heading)


func snagged(kind: String, size: float, at: Vector3, heading: float) -> int:
	if kind in TINY:
		return 0
	var box: AABB = form(kind)
	var turned := Basis(Vector3.UP, heading)
	var met: int = 0
	for corner: Vector3 in [Vector3(0.0, 0.0, box.end.z), Vector3(box.position.x, 0.0, box.end.z * 0.35), Vector3(box.end.x, 0.0, box.end.z * 0.35)]:
		var spot: Vector3 = at + turned * corner * size
		var hit: Dictionary = ground_at(spot + Vector3.UP * 1.4, 1.4)
		if not hit.is_empty() and (hit["position"] as Vector3).y > at.y + 0.12 + corner.length() * 0.42 * size:
			met += 1
	return met


func _pick(herd_index: int, around: Vector3, reach: float) -> Vector3:
	var home: Vector3 = _homes[herd_index]
	for i: int in 40:
		var turn: float = _random.randf() * TAU
		var out: float = sqrt(_random.randf()) * reach
		var at := Vector3(around.x + cos(turn) * out, home.y + 13.0, around.z + sin(turn) * out)
		if Vector2(at.x - home.x, at.z - home.z).length() > float(HERDS[herd_index]["reach"]):
			continue
		var hit: Dictionary = ground_at(at, 26.0)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.93 or Thicket.bits(hit["position"]) & (Thicket.LOW if HERDS[herd_index]["kind"] in TINY else Thicket.BOTH) != 0 or not _apart(herd_index, hit["position"]) or not _clear_step(herd_index, hit["position"]):
			continue
		if _open(hit["position"], _room(herd_index)) and _under_sky(hit["position"]) and _level(HERDS[herd_index]["kind"], hit["position"]):
			return hit["position"]
	return Vector3.INF


func _under_sky(at: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 14.0, at + Vector3.UP * 0.2, 1)).is_empty()


func _apart(herd_index: int, at: Vector3) -> bool:
	var kind: String = HERDS[herd_index]["kind"]
	if kind == "penguin":
		return true
	var length: float = form(kind).size.z
	for other: Animal in _members[herd_index]:
		if other.mood != Mood.FLY and (other.goal if other.mood == Mood.WALK else other.at).distance_to(at) < length * 1.1:
			return false
	return true


func _level(kind: String, at: Vector3) -> bool:
	var box: AABB = form(kind)
	var reach: float = maxf(-box.position.z, box.end.z)
	for i: int in 12:
		var turn: float = i * TAU / 12.0
		var out: float = reach if i % 3 != 0 else reach * 0.55
		var hit: Dictionary = ground_at(at + Vector3(cos(turn), 0.0, sin(turn)) * out + Vector3.UP * 1.4, 2.8)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - at.y) > 0.1 + out * 0.38:
			return false
	return true


func _open(at: Vector3, room: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = room
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * (room * 1.1 + 0.35))
	query.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _room(herd_index: int) -> float:
	return WIDE.get(HERDS[herd_index]["kind"], 0.55)


func _process(delta: float) -> void:
	_time += delta
	_frame += 1
	var is_night: bool = night()
	var is_rain: bool = rain()
	dark = move_toward(dark, float(DARK[_sky.phase()]) if _sky != null else 0.0, delta * 0.25)
	cast.set_night(dark)
	var camera: Camera3D = get_viewport().get_camera_3d()
	cast.watch_from(camera)
	var eye: Vector3 = cast.eye
	var visitor: Vector3 = _player.global_position if _player != null else Vector3.INF
	sky_life.tick(delta, eye, visitor, is_rain, is_night)
	if not _ready_to_roam:
		return
	owls.tick(delta, eye, visitor, is_night, is_rain)
	for animal: Animal in animals:
		if animal.mood == Mood.FLY:
			_soar(animal, delta)
			_show(animal)
			continue
		var far: float = animal.at.distance_squared_to(eye)
		if far > AWAKE * AWAKE:
			continue
		animal.owed += delta
		var skip: int = 1
		if cast.unseen(animal.at, 10.0):
			skip = HIDDEN_SKIP
		elif far > MIDDLE * MIDDLE or animal.mood == Mood.SLEEP and animal.nod <= -2.0:
			skip = FAR_SKIP
		elif far > CLOSE * CLOSE:
			skip = MIDDLE_SKIP
		if delta > SLOW_FRAME:
			skip = mini(skip, 2)
		if (_frame + animal.index + animal.herd) % skip != 0:
			continue
		_live(animal, minf(animal.owed, 0.2), is_night)
		animal.owed = 0.0
		_show(animal)
	for index: int in _lift:
		if _homes[index].distance_squared_to(eye) < AWAKE * AWAKE:
			_lift[index] -= delta
			if _lift[index] <= 0.0:
				_lift[index] = _random.randf_range(20.0, 45.0) if _send_up(index, is_night or is_rain) else 5.0
	if _frame % TIDY < HERDS.size():
		_tidy(_frame % TIDY, eye)
	for index: int in _halos:
		_halos[index].visible_instance_count = -1 if dark > 0.05 else 0


func _tidy(index: int, eye: Vector3) -> void:
	var box := AABB()
	var near: float = INF
	for animal: Animal in _members[index]:
		near = minf(near, animal.at.distance_to(eye))
		if animal.mood != Mood.FLY:
			box = AABB(animal.at, Vector3.ZERO) if box.position == Vector3.ZERO else box.expand(animal.at)
	if near < AWAKE and box.position != Vector3.ZERO:
		_crowds[index].custom_aabb = box.grow(3.0)
	_nearest[index] = near
	var kind: String = HERDS[index]["kind"]
	var inked: bool = false
	for i: int in HERDS.size():
		inked = inked or _nearest[i] < INK_SEEN and HERDS[i]["kind"] == kind
	cast.show_ink(kind, inked)
	if kind == "crane":
		cast.show_ink("crane_fly", inked)


func recheck() -> void:
	if _player == null:
		return
	for members: Array[Animal] in _members:
		for animal: Animal in members:
			if animal.mood == Mood.FLY or animal.refuge.is_finite() or animal.at.distance_to(_player.global_position) > RECHECK_REACH:
				continue
			var hit: Dictionary = ground_at(animal.at + Vector3.UP * 1.1, 2.2)
			if hit.is_empty() or absf((hit["position"] as Vector3).y - animal.floor_y) > MAX_STEP:
				animal.refuge = _pick(animal.herd, animal.at, 8.0)


func _flee_to_refuge(animal: Animal, delta: float) -> void:
	var way: Vector3 = animal.refuge - animal.at
	animal.at = animal.at.move_toward(animal.refuge, REFUGE_SPEED * delta)
	animal.floor_y = animal.at.y
	animal.heading = rotate_toward(animal.heading, atan2(-way.x, -way.z), delta * 6.0)
	animal.walk = move_toward(animal.walk, 1.0, delta * 2.6)
	animal.beat = fposmod(animal.beat + REFUGE_SPEED * delta / (animal.size * cast.stride(animal.kind, animal.walk)) * TAU, TAU)
	if animal.at.distance_to(animal.refuge) < 0.05:
		animal.goal = animal.refuge
		animal.floor_y = animal.refuge.y
		animal.refuge = Vector3.INF
		animal.mood = Mood.STAND
		animal.clock = 2.0
		animal.stuck = 0


func _live(animal: Animal, delta: float, is_night: bool) -> void:
	if animal.refuge.is_finite():
		_flee_to_refuge(animal, delta)
		return
	var kind: String = animal.kind
	var body: float = animal.body
	animal.clock -= delta
	animal.wait -= delta
	animal.hold -= delta
	var near: Vector3 = _player.global_position - animal.at if _player != null else Vector3.ONE * 999.0
	var gap: float = near.length()
	var rush: bool = _player != null and _player.velocity.length() > 5.5
	if kind == "beetle":
		if gap < 1.6:
			animal.mood = Mood.REST
			animal.clock = maxf(animal.clock, 1.5)
	elif animal.mood != Mood.AWAY and (gap < body + 0.8 or gap < 5.0 and rush):
		if kind != "crane" or not rush or animal.nod < -0.2 or not launch(animal):
			_shy(animal, near)
	elif animal.mood == Mood.SLEEP and gap < 3.0:
		animal.mood = Mood.REST
		animal.clock = 4.0
	if animal.mood == Mood.FLY:
		return
	if animal.mood == Mood.SLEEP and not is_night and animal.clock > 8.0:
		animal.clock = _random.randf_range(1.0, 8.0)
	var pace: float = animal.speed * (2.1 if animal.mood == Mood.AWAY else 1.0)
	var queued: bool = kind == "penguin" and animal.index > 0
	if queued:
		pace *= _queue(animal)
	elif kind == "penguin":
		_leave_trail(animal)
	if animal.clock <= 0.0:
		_choose(animal, is_night)
	var moving: bool = animal.mood == Mood.WALK or animal.mood == Mood.AWAY
	if animal.nod < -0.12:
		moving = false
	if moving:
		var way: Vector3 = animal.goal - animal.at
		way.y = 0.0
		if way.length() < (0.12 if queued else 0.4):
			animal.clock = 0.0
			moving = false
			if queued:
				animal.mood = Mood.STAND
				animal.clock = _random.randf_range(3.0, 7.0)
		else:
			if kind == "penguin":
				way = _around(animal, way)
			var want: float = atan2(-way.x, -way.z)
			if absf(angle_difference(animal.heading, want)) < 0.06:
				animal.pinned = false
			elif animal.wait <= 0.0:
				animal.pinned = _sweeps(animal, rotate_toward(animal.heading, want, 0.32))
			if not animal.pinned:
				animal.heading = rotate_toward(animal.heading, want, delta * 1.7)
			if absf(angle_difference(animal.heading, want)) > 1.2:
				pace *= 0.35
	animal.walk = move_toward(animal.walk, (1.0 if animal.mood != Mood.AWAY else 1.35) if moving else 0.0, delta * 2.6)
	if moving and animal.walk > 0.01:
		var ahead := Vector3(-sin(animal.heading), 0.0, -cos(animal.heading))
		var step: float = pace * minf(animal.walk, 1.0) * delta
		if animal.wait <= 0.0:
			animal.wait = THINK
			if not _probe(animal, ahead, pace * THINK + 0.05, body):
				if kind == "penguin" or animal.mood == Mood.AWAY or animal.pinned or _faces_goal(animal):
					_turn_back(animal)
				step = 0.0
		animal.at += ahead * step
		animal.beat = fposmod(animal.beat + step / (animal.size * cast.stride(kind, animal.walk)) * TAU, TAU)
	animal.at.y = lerpf(animal.at.y, animal.floor_y, 1.0 - exp(-9.0 * delta))
	var pose: float = POSES[animal.mood]
	animal.nod = move_toward(animal.nod, pose, delta * (0.75 if animal.nod < 0.0 or pose < 0.0 else 1.1))
	var look_goal: float = 0.0
	if gap < 7.0 and animal.mood in [Mood.STAND, Mood.REST] and kind != "beetle":
		look_goal = clampf(angle_difference(animal.heading, atan2(-near.x, -near.z)), -0.9, 0.9)
	elif animal.mood == Mood.STAND or animal.mood == Mood.REST:
		look_goal = sin(_time * 0.45 + animal.index * 2.4 + animal.herd) * 0.55
	animal.look = lerpf(animal.look, look_goal, 1.0 - exp(-2.6 * delta))


func _leave_trail(animal: Animal) -> void:
	var trail: PackedVector3Array = _trails[animal.herd]
	if trail.is_empty() or trail[trail.size() - 1].distance_to(animal.at) > TRAIL_STEP:
		trail.append(animal.at)
		if trail.size() > TRAIL_MAX:
			trail.remove_at(0)
		_trails[animal.herd] = trail


func slot(herd_index: int, place: int) -> Vector3:
	var trail: PackedVector3Array = _trails[herd_index]
	var back: int = trail.size() - 1 - roundi(place * QUEUE_GAP / TRAIL_STEP)
	return trail[back] if back >= 0 else Vector3.INF


func _queue(animal: Animal) -> float:
	if animal.mood in [Mood.AWAY, Mood.SLEEP, Mood.REST] or animal.hold > 0.0:
		return 1.0
	var place: Vector3 = slot(animal.herd, animal.index)
	if place == Vector3.INF:
		if animal.mood == Mood.WALK:
			animal.mood = Mood.STAND
		return 1.0
	var gap: float = Vector2(place.x - animal.at.x, place.z - animal.at.z).length()
	if gap > (0.12 if animal.mood == Mood.WALK else 0.4):
		animal.mood = Mood.WALK
		animal.goal = place
		animal.clock = 6.0
	return 1.0 + clampf((gap - 0.35) * 0.7, 0.0, 0.8)


func _around(animal: Animal, way: Vector3) -> Vector3:
	var course: Vector3 = way.normalized()
	var aside := Vector3.ZERO
	for other: Animal in _members[animal.herd]:
		var away := Vector3(animal.at.x - other.at.x, 0.0, animal.at.z - other.at.z)
		var gap: float = away.length()
		if other == animal or gap > ELBOW or gap < 0.01 or gap > way.length() + 0.2 or away.dot(course) > 0.0:
			continue
		var side: float = 1.0 if away.cross(course).y >= 0.0 else -1.0
		var tight: float = 1.0 - gap / ELBOW
		aside += Vector3(-course.z, 0.0, course.x) * side * (0.6 + tight) + away / gap * tight * 1.5
	return course + aside


func _probe(animal: Animal, ahead: Vector3, reach: float, body: float) -> bool:
	var hit: Dictionary = ground_at(animal.at + ahead * reach + Vector3.UP * 1.1, 2.2)
	if hit.is_empty():
		return false
	var spot: Vector3 = hit["position"]
	if absf(spot.y - animal.floor_y) > MAX_STEP or (hit["normal"] as Vector3).y < FLAT or not _can_enter(animal, spot):
		return false
	var front: Dictionary = ground_at(animal.at + ahead * (body * 1.5 + 0.35) + Vector3.UP * 1.1, 2.2)
	if front.is_empty() or absf((front["position"] as Vector3).y - animal.floor_y) > MAX_STEP * 2.0 or not dry(animal.herd, front["position"]):
		return false
	var chest: Vector3 = animal.at + Vector3.UP * 0.55
	var wall := PhysicsRayQueryParameters3D.create(chest, chest + ahead * (body * 1.5 + 0.5), 3)
	if _player != null:
		wall.exclude = [_player.get_rid()]
	if not get_world_3d().direct_space_state.intersect_ray(wall).is_empty():
		return false
	var supple: bool = animal.kind == "penguin"
	for other: Animal in _members[animal.herd]:
		if other != animal and other.mood != Mood.FLY:
			var away: Vector3 = other.at - animal.at
			if away.length() < (TOUCH if supple else maxf(body * 2.2, form(animal.kind).size.z * (animal.size + other.size) * 0.56)) and away.dot(ahead) > 0.0:
				return false
	if WIDE.has(animal.kind):
		var room: float = _room(animal.herd)
		if not _open(spot, room) and _open(animal.at, room):
			return false
	animal.floor_y = spot.y
	animal.up = animal.up.lerp(hit["normal"], 0.25).normalized()
	animal.stuck = 0
	return true


func _faces_goal(animal: Animal) -> bool:
	var way: Vector3 = animal.goal - animal.at
	return absf(angle_difference(animal.heading, atan2(-way.x, -way.z))) < 0.25


func _turn_back(animal: Animal) -> void:
	animal.stuck += 1
	if animal.mood == Mood.AWAY or animal.stuck > 3:
		animal.mood = Mood.STAND
		animal.clock = _random.randf_range(1.0, 3.0)
		animal.hold = 1.0
		animal.stuck = 0
		return
	var turn: float = animal.heading + _random.randf_range(1.6, 4.6)
	animal.goal = animal.at + Vector3(-sin(turn), 0.0, -cos(turn)) * _random.randf_range(2.0, 5.0)
	animal.hold = 1.2


func _shy(animal: Animal, near: Vector3) -> void:
	var away := Vector3(-near.x, 0.0, -near.z).normalized().rotated(Vector3.UP, _random.randf_range(-0.6, 0.6))
	animal.mood = Mood.AWAY
	animal.goal = animal.at + away * _random.randf_range(3.0, 5.5)
	animal.clock = 3.2


func _choose(animal: Animal, is_night: bool) -> void:
	var kind: String = animal.kind
	var head: Animal = _heads[animal.herd]
	var roll: float = _random.randf()
	var grazes: bool = cast.trait_of(kind, "graze") > 0.3
	if kind == "beetle":
		if roll < (0.75 if is_night else 0.4) and _walk_to(animal, animal.at, 3.5):
			return
		animal.mood = Mood.STAND if is_night else Mood.REST
		animal.clock = _random.randf_range(2.0, 5.0) if is_night else _random.randf_range(8.0, 18.0)
		return
	if kind in FOLLOWERS and animal != head:
		var behind: bool = animal.at.distance_to(head.at) > FOLLOW_REACH
		if (behind or head.mood == Mood.WALK) and _walk_to(animal, head.goal if head.mood == Mood.WALK else head.at, 3.2):
			return
	if is_night and roll < 0.85:
		animal.mood = Mood.SLEEP
		animal.clock = _random.randf_range(24.0, 50.0)
		return
	var settled: bool = kind in FOLLOWERS and animal != head and head.mood == Mood.REST
	if roll < (0.6 if settled else 0.16) and animal.mood != Mood.REST and kind != "penguin":
		animal.mood = Mood.REST
		animal.clock = _random.randf_range(12.0, 24.0)
		return
	var strays: bool = kind not in FOLLOWERS or animal == head
	if animal.mood != Mood.WALK and _random.randf() < (0.62 if strays else 0.25) and (kind != "penguin" or animal == head):
		if _walk_to(animal, animal.at, 9.0 if strays else 3.0):
			if kind in FOLLOWERS and animal == head:
				_call(animal)
			return
	animal.mood = Mood.GRAZE if grazes and _random.randf() > 0.35 else Mood.STAND
	animal.clock = _random.randf_range(4.0, 9.0)


func _walk_to(animal: Animal, around: Vector3, reach: float) -> bool:
	var goal: Vector3 = _pick(animal.herd, around, reach)
	if goal == Vector3.INF:
		return false
	animal.mood = Mood.WALK
	animal.goal = goal
	animal.clock = 16.0
	return true


func _call(head: Animal) -> void:
	for other: Animal in _members[head.herd]:
		if other != head and other.mood not in [Mood.SLEEP, Mood.AWAY]:
			other.clock = minf(other.clock, _random.randf_range(0.3, 2.4))


func _send_up(herd_index: int, grounded: bool) -> bool:
	if grounded:
		return false
	var able: Array[Animal] = []
	for animal: Animal in _members[herd_index]:
		if animal.mood == Mood.FLY:
			return false
		if animal.mood in [Mood.STAND, Mood.GRAZE, Mood.WALK] and animal.nod > -0.1:
			able.append(animal)
	return not able.is_empty() and launch(able[_random.randi_range(0, able.size() - 1)])


func launch(animal: Animal) -> bool:
	if not _wings.has(animal.herd):
		return false
	var first: float = 1.0 if _random.randf() < 0.5 else -1.0
	for ring: float in [15.0, 11.0]:
		for side: float in [first, -first]:
			if _sky_clear(animal, side, ring, 10.0):
				animal.takeoff = Vector3(animal.at.x, animal.floor_y, animal.at.z)
				animal.course = animal.heading
				animal.side = side
				animal.ring = ring
				animal.high = 10.0
				animal.trip = 0.0
				animal.nod = 0.0
				animal.walk = 0.0
				animal.look = 0.0
				animal.mood = Mood.FLY
				return true
	return false


func _sky_clear(animal: Animal, side: float, ring: float, high: float) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var last: Vector3 = animal.at + Vector3.UP * 0.8
	var middle: Vector3 = animal.at + Basis(Vector3.UP, animal.heading) * Vector3(side * ring, 0.0, 0.0)
	var tops: Array = []
	for top: Dictionary in _canopies[animal.herd]:
		var room: AABB = (top["box"] as AABB).grow(WING * animal.size)
		if room.end.y < animal.at.y + 0.5 or room.position.y > animal.at.y + high + 1.0:
			continue
		var close := Vector2(clampf(middle.x, room.position.x, room.end.x) - middle.x, clampf(middle.z, room.position.z, room.end.z) - middle.z)
		var far := Vector2(maxf(absf(room.position.x - middle.x), absf(room.end.x - middle.x)), maxf(absf(room.position.z - middle.z), absf(room.end.z - middle.z)))
		if close.length() < ring and far.length() > ring:
			tops.append([top["shape"], top["into"], room])
	for i: int in range(1, 33):
		var next: Vector3 = WildlifePath.loop_point(animal.at, animal.heading, side, ring, high, i / 32.0) + Vector3.UP * 0.8
		var wing: Vector3 = (next - last).cross(Vector3.UP).normalized() * WING * animal.size
		for out: Vector3 in [Vector3.ZERO, wing, -wing]:
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(last + out, next + out, 1)).is_empty():
				return false
		for top: Array in tops:
			if (top[2] as AABB).intersects_segment(last, next) == null:
				continue
			var into: Transform3D = top[1]
			for out: Vector3 in [Vector3.ZERO, wing, -wing]:
				if not (top[0] as TriangleMesh).intersect_segment(into * (last + out), into * (next + out)).is_empty():
					return false
		last = next
	return true


func _soar(animal: Animal, delta: float) -> void:
	animal.trip += delta * FLY_SPEED * WildlifePath.pace(animal.trip) / (TAU * animal.ring)
	animal.beat = fposmod(animal.beat + delta * cast.trait_of("crane_fly", "beat") * TAU, TAU)
	if animal.trip >= 1.0:
		animal.at = animal.takeoff
		animal.heading = animal.course
		animal.mood = Mood.STAND
		animal.clock = _random.randf_range(3.0, 6.0)
		return
	animal.at = WildlifePath.loop_point(animal.takeoff, animal.course, animal.side, animal.ring, animal.high, animal.trip)
	animal.heading = animal.course - animal.side * animal.trip * TAU


func lean(animal: Animal) -> float:
	if animal.kind == "beetle":
		return 1.0
	return maxf(LEAN if animal.kind in LONG else 0.6, clampf(0.6 - minf(animal.nod, 0.0) * 0.35, 0.6, 0.95))


func _show(animal: Animal) -> void:
	var crowd: MultiMesh = _crowds[animal.herd]
	if animal.mood == Mood.FLY:
		_show_flight(animal)
		return
	var flat: float = lean(animal)
	var tilt: Vector3 = Vector3.UP.lerp(animal.up, flat).normalized()
	var turned := Basis(Quaternion(Vector3.UP, tilt)) * Basis(Vector3.UP, animal.heading)
	crowd.set_instance_transform(animal.index, Transform3D(turned.scaled(Vector3.ONE * animal.size), animal.at))
	crowd.set_instance_custom_data(animal.index, Color(animal.beat, animal.walk, animal.nod, animal.look))
	if _halos.has(animal.herd) and dark > 0.05:
		_halos[animal.herd].set_instance_transform(animal.index, Transform3D(Basis.from_scale(Vector3.ONE * animal.size), animal.at + Vector3.UP * 0.12))
	if _wings.has(animal.herd) and _wings[animal.herd].visible_instance_count != 0:
		_wings[animal.herd].set_instance_transform(animal.index, WildlifeCast.hidden(animal.at))
		if not _any_aloft(animal.herd):
			_wings[animal.herd].visible_instance_count = 0


func _any_aloft(herd_index: int) -> bool:
	for animal: Animal in _members[herd_index]:
		if animal.mood == Mood.FLY:
			return true
	return false


func _show_flight(animal: Animal) -> void:
	_crowds[animal.herd].set_instance_transform(animal.index, WildlifeCast.hidden(animal.at))
	var wings: MultiMesh = _wings[animal.herd]
	wings.visible_instance_count = -1
	var t: float = animal.trip
	var gear: float = 1.0 - minf(smoothstep(0.0, 0.06, t), 1.0 - smoothstep(0.93, 1.0, t))
	var ahead: Vector3 = WildlifePath.loop_point(animal.takeoff, animal.course, animal.side, animal.ring, animal.high, minf(t + 0.01, 1.0))
	var rise: Vector3 = ahead - animal.at
	var pitch: float = atan2(rise.y, maxf(Vector2(rise.x, rise.z).length(), 0.05)) * 0.55 + gear * 0.35
	var bank: float = -animal.side * 0.32 * (1.0 - gear)
	var turned := Basis(Vector3.UP, animal.heading) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, bank)
	var effort: float = maxf(gear, maxf(1.0 - smoothstep(0.25, 0.4, t), 0.3 + 0.7 * smoothstep(0.0, 0.6, sin(_time * 0.9))))
	wings.set_instance_transform(animal.index, Transform3D(turned.scaled(Vector3.ONE * animal.size), animal.at + Vector3.UP * FLY_LIFT * animal.size))
	wings.set_instance_custom_data(animal.index, Color(animal.beat, effort, gear, 0.0))
