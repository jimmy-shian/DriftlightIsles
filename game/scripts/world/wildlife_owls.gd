class_name WildlifeOwls
extends Node3D

enum Mood { DOZE, WATCH, FLY }

const SEEN: float = 150.0
const AWAKE: float = 130.0
const SPEED: float = 6.5
const BODY_LIFT: float = 0.1
const SHY: float = 3.2
const TREE_REACH: float = 3.5
const LAMP_REACH: float = 1.0
const ROOSTS: Array[Dictionary] = [
	{"spots": [{"from": "lanterns", "at": Vector2(17.131, 25.999)}, {"from": "clutter_near", "at": Vector2(27.6, 60.0)}, {"from": "lanterns", "at": Vector2(38.961, -6.444)}]},
	{"spots": [{"from": "lanterns", "at": Vector2(-37.372, -20.985)}, {"from": "lanterns", "at": Vector2(-48.37, -18.222)}, {"from": "clutter_near", "at": Vector2(-56.4, -9.2)}]},
	{"spots": [{"from": "lanterns", "at": Vector2(-30.884, 44.061)}, {"from": "lanterns", "at": Vector2(-9.87, 37.999)}, {"from": "clutter_near", "at": Vector2(-41.4, 54.5)}]},
	{"lift": 7.5, "spots": [{"from": "lanterns", "at": Vector2(-351.946, -113.522)}, {"from": "lanterns", "at": Vector2(-355.319, -125.685)}, {"from": "clutter_near", "at": Vector2(-374.8, -118.4)}]},
]


class Owl:
	var perches: Array[Dictionary] = []
	var lift: float = 0.0
	var here: int = 0
	var there: int = 0
	var at: Vector3 = Vector3.ZERO
	var heading: float = 0.0
	var size: float = 1.0
	var mood: int = Mood.DOZE
	var clock: float = 0.0
	var trip: float = 0.0
	var span: float = 1.0
	var beat: float = 0.0
	var look: float = 0.0
	var gaze: float = 0.0
	var lid: float = 0.0
	var shown: Color = Color(9.0, 9.0, 9.0, 9.0)
	var sat: MultiMesh
	var flying: MultiMesh


var owls: Array[Owl] = []

var _cast: WildlifeCast
var _random := RandomNumberGenerator.new()


func setup(cast: WildlifeCast, world: IslandWorld) -> void:
	_cast = cast
	_random.seed = 404
	for row: Dictionary in ROOSTS:
		var owl := Owl.new()
		owl.lift = row.get("lift", 0.0)
		for spot: Dictionary in row["spots"]:
			var perch: Dictionary = _perch(world, spot)
			if not perch.is_empty():
				owl.perches.append(perch)
		if owl.perches.is_empty():
			push_warning("no perch for owl")
			continue
		owl.at = owl.perches[0]["at"]
		owl.heading = _random.randf() * TAU
		owl.size = _random.randf_range(0.95, 1.12)
		owl.clock = _random.randf_range(2.0, 9.0)
		var box := AABB(owl.at, Vector3.ZERO)
		for perch: Dictionary in owl.perches:
			box = box.expand(perch["at"])
		box = box.grow(8.0)
		owl.sat = _cast.crowd(self, _cast.dress("owl"), 1, box, SEEN, true)
		owl.flying = _cast.crowd(self, _cast.dress("owl_fly"), 1, box, SEEN, true)
		owls.append(owl)
		_show(owls.size() - 1)


func _perch(world: IslandWorld, spot: Dictionary) -> Dictionary:
	var flat: Vector2 = spot["at"]
	var tree: bool = spot["from"] == "clutter_near"
	var reach: float = TREE_REACH if tree else LAMP_REACH
	var best: Dictionary = {}
	for piece: MeshInstance3D in world.get_node(str(spot["from"])).find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (piece.global_transform * piece.mesh.get_aabb()).grow(reach)
		if flat.x < box.position.x or flat.x > box.end.x or flat.y < box.position.z or flat.y > box.end.z:
			continue
		for i: int in piece.mesh.get_surface_count():
			var arrays: Array = piece.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			for k: int in points.size():
				var at: Vector3 = piece.global_transform * points[k]
				if Vector2(at.x - flat.x, at.z - flat.y).length_squared() < reach * reach and (best.is_empty() or at.y > (best["at"] as Vector3).y):
					best = {"at": at, "sway": 1.0 - colors[k].a if tree and k < colors.size() else 0.0}
	return best


func tick(delta: float, eye: Vector3, visitor: Vector3, night: bool, rain: bool) -> void:
	for i: int in owls.size():
		var owl: Owl = owls[i]
		if owl.mood != Mood.FLY and owl.at.distance_squared_to(eye) > AWAKE * AWAKE:
			continue
		_live(owl, delta, visitor, night, rain)
		_show(i)


func _live(owl: Owl, delta: float, visitor: Vector3, night: bool, rain: bool) -> void:
	owl.clock -= delta
	if owl.mood == Mood.FLY:
		var way: Vector3 = _course(owl, owl.trip + 0.02) - _course(owl, owl.trip)
		owl.trip += delta * SPEED * WildlifePath.pace(owl.trip) / owl.span
		owl.beat = fposmod(owl.beat + delta * 13.0, TAU)
		if way.length_squared() > 0.000001:
			owl.heading = rotate_toward(owl.heading, atan2(-way.x, -way.z), delta * 4.0)
		owl.at = _course(owl, minf(owl.trip, 1.0))
		owl.look = lerpf(owl.look, 0.0, 1.0 - exp(-6.0 * delta))
		if owl.trip >= 1.0:
			owl.here = owl.there
			owl.at = owl.perches[owl.here]["at"]
			owl.mood = Mood.WATCH
			owl.clock = _random.randf_range(14.0, 30.0)
		return
	var gap: float = visitor.distance_to(owl.at)
	if gap < SHY and take_off(owl):
		return
	if owl.clock <= 0.0:
		if night and not rain and owl.mood == Mood.WATCH and _random.randf() < 0.45 and take_off(owl):
			return
		owl.mood = Mood.WATCH if night else (Mood.DOZE if _random.randf() < 0.7 else Mood.WATCH)
		owl.clock = _random.randf_range(2.2, 5.5) if owl.mood == Mood.WATCH else _random.randf_range(7.0, 14.0)
		owl.gaze = _random.randf_range(-1.45, 1.45) if owl.mood == Mood.WATCH else 0.0
	if gap < 9.0:
		owl.gaze = clampf(angle_difference(owl.heading, atan2(owl.at.x - visitor.x, owl.at.z - visitor.z)), -1.45, 1.45)
		owl.mood = Mood.WATCH
	owl.look = move_toward(owl.look, owl.gaze, delta * (2.6 if owl.mood == Mood.WATCH else 0.8))
	owl.lid = move_toward(owl.lid, 0.8 if owl.mood == Mood.DOZE else 0.0, delta * 1.5)


func take_off(owl: Owl) -> bool:
	if owl.perches.size() < 2:
		return false
	var next: int = (owl.here + _random.randi_range(1, owl.perches.size() - 1)) % owl.perches.size()
	owl.there = next
	owl.span = maxf((owl.perches[next]["at"] as Vector3).distance_to(owl.at) * 1.1, 4.0)
	owl.trip = 0.0
	owl.lid = 0.0
	owl.mood = Mood.FLY
	var way: Vector3 = (owl.perches[next]["at"] as Vector3) - owl.at
	owl.heading = atan2(-way.x, -way.z)
	return true


func _course(owl: Owl, t: float) -> Vector3:
	var from: Vector3 = owl.perches[owl.here]["at"]
	var to: Vector3 = owl.perches[owl.there]["at"]
	return WildlifePath.hop_point(from, to, maxf(clampf(owl.span * 0.09, 1.6, 5.0), owl.lift), t)


func _show(index: int) -> void:
	var owl: Owl = owls[index]
	var turned := Basis(Vector3.UP, owl.heading)
	var aloft: bool = owl.mood == Mood.FLY
	var pose := Color(9.0, 9.0, 9.0, 9.0) if aloft else Color(0.0, 0.0, -2.25 * owl.lid, owl.look)
	if not aloft and pose == owl.shown:
		return
	owl.shown = pose
	owl.sat.visible_instance_count = 0 if aloft else 1
	owl.flying.visible_instance_count = 1 if aloft else 0
	if not aloft:
		owl.sat.set_instance_transform(0, Transform3D(turned.scaled(Vector3.ONE * owl.size), owl.at))
		owl.sat.set_instance_color(0, Color(1.0, 1.0, 1.0, 1.0 - float(owl.perches[owl.here]["sway"])))
		owl.sat.set_instance_custom_data(0, pose)
		return
	var near: float = 1.0 - minf(smoothstep(0.0, 0.07, owl.trip), 1.0 - smoothstep(0.92, 1.0, owl.trip))
	var way: Vector3 = _course(owl, owl.trip + 0.02) - _course(owl, owl.trip)
	var rise: float = atan2(way.y, Vector2(way.x, way.z).length()) * 0.6 + near * 0.8
	var effort: float = maxf(near, 0.3 + 0.7 * smoothstep(-0.1, 0.5, sin(owl.trip * owl.span * 0.5)))
	owl.flying.set_instance_transform(0, Transform3D((turned * Basis(Vector3.RIGHT, rise)).scaled(Vector3.ONE * owl.size), owl.at + Vector3.UP * BODY_LIFT))
	owl.flying.set_instance_custom_data(0, Color(owl.beat, effort, near, 0.0))
