class_name LabHelm
extends RefCounted

signal arrived
signal stopped

const TOP_SPEED: float = 6.0
const CLIMB_SPEED: float = 2.5
const TURN_SPEED: float = 0.14
const THRUST: float = 1.4
const TURN_PUSH: float = 0.09
const NEAR: float = 2.0
const CLEARANCE: float = 6.0

var home: String = ""
var throttle: float = 0.0
var turn: float = 0.0
var climb: float = 0.0
var target: PackedFloat64Array = PackedFloat64Array()
var target_island: String = ""
var dodging: bool = false

var _world: LabWorld


func _init(world: LabWorld) -> void:
	_world = world


func take(island_id: String) -> void:
	home = island_id
	_world.links.regroup()


func release() -> void:
	cancel()
	home = ""
	_world.links.regroup()


func sail_to(place: PackedFloat64Array) -> void:
	target = place
	target_island = ""


func sail_to_island(id: String) -> bool:
	if not _world.islands.has(home) or not _world.islands.has(id) or convoy().has(id):
		return false
	target_island = id
	target = _world.island(id).place
	return true


func is_sailing() -> bool:
	return not target.is_empty()


func cancel() -> void:
	dodging = false
	if is_sailing():
		target = PackedFloat64Array()
		target_island = ""
		stopped.emit()
	throttle = 0.0
	turn = 0.0
	climb = 0.0


func step(delta: float) -> void:
	if home == "" or not _world.islands.has(home):
		return
	var group: Dictionary = _world.links.group_of(home)
	var lead: LabIsland = group["lead"]
	if is_sailing():
		_steer(group, lead)
	var ahead: Vector3 = Basis(Vector3.UP, lead.yaw) * Vector3.FORWARD
	var wish: Vector3 = ahead * throttle * TOP_SPEED + Vector3.UP * climb * CLIMB_SPEED
	group["drift"] = (group["drift"] as Vector3).move_toward(wish, THRUST * delta)
	group["spin"] = move_toward(group["spin"], -turn * TURN_SPEED, TURN_PUSH * delta)


func _group_reach(group: Dictionary, lead: LabIsland) -> float:
	var hub: Vector3 = lead.to_scene(lead.middle)
	var far: float = 0.0
	for land: LabIsland in group["members"]:
		far = maxf(far, hub.distance_to(land.to_scene(land.middle)) + land.reach)
	return far


func _steer(group: Dictionary, lead: LabIsland) -> void:
	var together: Dictionary = convoy()
	if target_island != "":
		if not _world.islands.has(target_island) or together.has(target_island):
			cancel()
			return
		target = LabSpace.moved(_world.island(target_island).place, _world.island(target_island).basis * _world.island(target_island).middle)
	var hub: PackedFloat64Array = LabSpace.moved(lead.place, Basis(Vector3.UP, lead.yaw) * lead.middle)
	var way: Vector3 = LabSpace.between(hub, target)
	var flat := Vector3(way.x, 0.0, way.z)
	var left: float = flat.length()
	var mine: float = _group_reach(group, lead)
	if target_island != "":
		left = maxf(left - mine - _world.island(target_island).reach - CLEARANCE, 0.0)
	var rise: float = way.y
	dodging = false
	for id: String in _world.islands:
		var land: LabIsland = _world.islands[id]
		if together.has(id) or id == target_island:
			continue
		var other: Vector3 = land.to_scene(land.middle) - lead.to_scene(lead.middle)
		var along: float = other.dot(flat.normalized()) if left > 0.1 else 0.0
		var aside: float = (Vector3(other.x, 0.0, other.z) - flat.normalized() * along).length()
		if along > 0.0 and along < left + land.reach and aside < mine + land.reach + CLEARANCE and along < mine + land.reach + 60.0:
			var need: float = other.y + land.reach + mine * 0.5 + CLEARANCE
			if need > 0.0 and absf(other.y) < land.reach + mine:
				rise = maxf(rise, need)
				dodging = true
	if left < NEAR and absf(rise) < NEAR and (group["drift"] as Vector3).length() < 0.6:
		target = PackedFloat64Array()
		target_island = ""
		throttle = 0.0
		turn = 0.0
		climb = 0.0
		arrived.emit()
		return
	var off: float = 0.0
	if left > NEAR:
		var wish: float = atan2(-flat.x, -flat.z)
		off = wrapf(wish - lead.yaw, -PI, PI)
	turn = clampf(-off * 2.0 + float(group["spin"]) * 4.0, -1.0, 1.0)
	var brake: float = sqrt(2.0 * THRUST * 0.6 * left) / TOP_SPEED
	throttle = clampf(brake, 0.0, 1.0) * clampf(1.0 - absf(off) / 0.6, 0.0, 1.0)
	climb = clampf(rise * 0.5, -1.0, 1.0)
	if dodging and rise > 8.0:
		throttle *= 0.25


func convoy() -> Dictionary:
	var together: Dictionary = {}
	var pending: Array[String] = [home]
	while not pending.is_empty():
		var here: String = pending.pop_back()
		if together.has(here):
			continue
		together[here] = true
		for link: Dictionary in _world.links.links.values():
			if link["a"] == here:
				pending.append(link["b"])
			elif link["b"] == here:
				pending.append(link["a"])
	return together


func _tied_to(id: String, group: Dictionary) -> bool:
	for link: Dictionary in _world.links.links.values():
		if link["a"] == id and (group["members"] as Array).has(_world.island(link["b"])) or link["b"] == id and (group["members"] as Array).has(_world.island(link["a"])):
			return true
	return false


func export_state() -> Dictionary:
	return {"home": home, "target": Array(target), "target_island": target_island}


func import_state(state: Dictionary) -> void:
	home = state["home"]
	target = PackedFloat64Array(state["target"])
	target_island = state["target_island"]
	throttle = 0.0
	turn = 0.0
	climb = 0.0
	_world.links.regroup()
