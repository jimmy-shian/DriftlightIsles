class_name LabLinks
extends RefCounted

const BRIDGE: String = "bridge"
const ROPE: String = "rope"
const FUSED: String = "fused"
const PULL: float = 2.4
const DAMP: float = 1.6
const STRETCH: float = 1.12
const DRAG: float = 0.35
const SETTLE: float = 0.02
const Joinery := preload("res://scripts/lab/lab_joinery.gd")


class TowLine extends MultiMeshInstance3D:
	static var _braid: ArrayMesh
	static var _bollard: ArrayMesh
	var _end_post: MeshInstance3D
	var _span: Vector3 = Vector3.INF
	var _sag: float = -1.0

	func _init(length: float) -> void:
		if _braid == null:
			_braid = Joinery.new().hawser()
			_bollard = Joinery.new().bollard()
		for i: int in 2:
			var post := MeshInstance3D.new()
			post.mesh = _bollard
			post.material_override = LabIsland.materials().craft
			add_child(post)
			_end_post = post
		multimesh = MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = _braid
		multimesh.instance_count = clampi(ceili(length / 0.66), 12, 128)
		material_override = LabIsland.materials().craft
		for i: int in multimesh.instance_count:
			var edge: int = mini(i, multimesh.instance_count - i - 1)
			multimesh.set_instance_color(i, Color(0.17, 0.68, 0.81) if edge == 1 else Color.WHITE)

	func draw_span(start: Vector3, end: Vector3, sag: float) -> void:
		position = start
		var span: Vector3 = end - start
		if _span.is_equal_approx(span) and is_equal_approx(_sag, sag):
			return
		_span = span
		_sag = sag
		_end_post.position = span
		var side: Vector3 = span.cross(Vector3.UP).normalized()
		if side.is_zero_approx():
			side = Vector3.RIGHT
		var prev := Vector3.ZERO
		var count: int = multimesh.instance_count
		var curve := clampf(4.0 * sag / maxf(Vector2(span.x, span.z).length(), 0.01), 0.08, 2.0)
		var depth := sag / (cosh(curve) - 1.0)
		var incline := span.y / maxf(2.0 * depth * sinh(curve), 0.0001)
		var skew := signf(incline) * log(absf(incline) + sqrt(1.0 + incline * incline))
		var base := cosh(skew - curve)
		for i: int in count:
			var t: float = float(i + 1) / count
			var next := span * t
			if depth > 0.001 and i + 1 < count:
				next.y = depth * (cosh(skew + curve * (2.0 * t - 1.0)) - base)
			var axis: Vector3 = prev.direction_to(next)
			if axis.is_zero_approx():
				axis = Vector3.UP
			var radius: float = 1.26 if i == 1 or i == count - 2 else 1.0
			var frame := Basis(side * radius, axis.cross(side) * radius, axis * (prev.distance_to(next) + 0.025))
			multimesh.set_instance_transform(i, Transform3D(frame, prev - axis * 0.0125))
			prev = next


var links: Dictionary = {}
var groups: Array[Dictionary] = []

var _world: LabWorld
var _views: Dictionary = {}


func _init(world: LabWorld) -> void:
	_world = world


func tie(kind: String, a: String, at_a: Vector3, b: String, at_b: Vector3, length: float = 0.0) -> String:
	if a == b or not _world.islands.has(a) or not _world.islands.has(b):
		return ""
	var same: String = between(kind, a, b)
	if same != "":
		return same
	_world.links_made += 1
	var id: String = "%s:%d" % [kind, _world.links_made]
	var gap: float = _world.island(a).to_scene(at_a).distance_to(_world.island(b).to_scene(at_b))
	links[id] = {"kind": kind, "a": a, "at_a": at_a, "b": b, "at_b": at_b, "length": length if length > 0.0 else gap}
	regroup()
	_show(id)
	return id


func between(kind: String, a: String, b: String) -> String:
	for id: String in links:
		var link: Dictionary = links[id]
		if link["kind"] == kind and (link["a"] == a and link["b"] == b or link["a"] == b and link["b"] == a):
			return id
	return ""


func untie(id: String) -> void:
	links.erase(id)
	_clear_view(id)
	regroup()


func regroup() -> void:
	groups.clear()
	var seen: Dictionary = {}
	for id: String in _world.islands:
		if seen.has(id):
			continue
		var members: Array[LabIsland] = []
		var queue: Array[String] = [id]
		seen[id] = true
		while not queue.is_empty():
			var here: String = queue.pop_back()
			members.append(_world.island(here))
			for link: Dictionary in links.values():
				if link["kind"] == ROPE:
					continue
				for pair: Array in [[link["a"], link["b"]], [link["b"], link["a"]]]:
					if pair[0] == here and not seen.has(pair[1]) and _world.islands.has(pair[1]):
						seen[pair[1]] = true
						queue.append(pair[1])
		var mass: float = 0.0
		var drift := Vector3.ZERO
		var spin: float = 0.0
		var lead: LabIsland = members[0]
		for land: LabIsland in members:
			mass += land.solid_units
			drift += land.drift * land.solid_units
			spin += land.spin * land.solid_units
			if land.id == _world.helm.home or (lead.id != _world.helm.home and land.solid_units > lead.solid_units):
				lead = land
		mass = maxf(mass, 1.0)
		groups.append({"members": members, "lead": lead, "mass": mass, "drift": drift / mass, "spin": spin / mass})


func group_of(id: String) -> Dictionary:
	for group: Dictionary in groups:
		for land: LabIsland in group["members"]:
			if land.id == id:
				return group
	return {}


func pivot(group: Dictionary) -> Vector3:
	var lead: LabIsland = group["lead"]
	return lead.to_scene(lead.middle)


func speed_at(group: Dictionary, point: Vector3) -> Vector3:
	return (group["drift"] as Vector3) + Vector3.UP.cross(point - pivot(group)) * float(group["spin"])


func step(delta: float) -> void:
	for group: Dictionary in groups:
		if (group["lead"] as LabIsland).id == _world.helm.home:
			continue
		var fade: float = exp(-DRAG * delta)
		group["drift"] = (group["drift"] as Vector3) * fade
		group["spin"] = float(group["spin"]) * fade
		if (group["drift"] as Vector3).length() < SETTLE and absf(group["spin"]) < 0.002:
			group["drift"] = Vector3.ZERO
			group["spin"] = 0.0
	for link: Dictionary in links.values():
		if link["kind"] == ROPE:
			_pull(link, delta)


func _pull(link: Dictionary, delta: float) -> void:
	var one: Dictionary = group_of(link["a"])
	var two: Dictionary = group_of(link["b"])
	if one.is_empty() or two.is_empty() or one["lead"] == two["lead"]:
		return
	var one_pinned: bool = _world.is_pinned(one)
	var two_pinned: bool = _world.is_pinned(two)
	if one_pinned and two_pinned:
		return
	var from: Vector3 = _world.island(link["a"]).to_scene(link["at_a"])
	var to: Vector3 = _world.island(link["b"]).to_scene(link["at_b"])
	var gap: float = from.distance_to(to)
	var over: float = gap - float(link["length"])
	if over <= 0.0:
		return
	var way: Vector3 = (to - from) / gap
	var apart: float = (speed_at(two, to) - speed_at(one, from)).dot(way)
	var push: float = maxf(over * PULL + apart * DAMP, 0.0) * delta
	var steered: bool = one_pinned or two_pinned or (one["lead"] as LabIsland).id == _world.helm.home or (two["lead"] as LabIsland).id == _world.helm.home
	var share: float = float(two["mass"]) / (float(one["mass"]) + float(two["mass"]))
	if steered:
		share = 0.0 if one_pinned or (not two_pinned and (one["lead"] as LabIsland).id == _world.helm.home) else 1.0
	if not one_pinned:
		_nudge(one, from, way * push * share)
	if not two_pinned:
		_nudge(two, to, -way * push * (1.0 - share))
	var worst: float = float(link["length"]) * STRETCH
	if gap > worst:
		if not one_pinned:
			_slide(one, way * (gap - worst) * share)
		if not two_pinned:
			_slide(two, -way * (gap - worst) * (1.0 - share))


func _nudge(group: Dictionary, point: Vector3, by: Vector3) -> void:
	group["drift"] = (group["drift"] as Vector3) + by
	var arm: Vector3 = point - pivot(group)
	var size: float = maxf((group["lead"] as LabIsland).reach, 6.0)
	group["spin"] = clampf(float(group["spin"]) + arm.cross(by).y / (size * size) * 0.6, -0.25, 0.25)


func _slide(group: Dictionary, by: Vector3) -> void:
	for land: LabIsland in group["members"]:
		land.place = LabSpace.moved(land.place, by)


func move(delta: float) -> void:
	for group: Dictionary in groups:
		if _world.is_pinned(group):
			group["drift"] = Vector3.ZERO
			group["spin"] = 0.0
		var turn: float = float(group["spin"]) * delta
		var by: Vector3 = _world.held_off(group, (group["drift"] as Vector3) * delta)
		if delta > 0.0:
			group["drift"] = by / delta
		var lead: LabIsland = group["lead"]
		var hub: Vector3 = Basis(Vector3.UP, lead.yaw) * lead.middle
		var hub_place: PackedFloat64Array = LabSpace.moved(lead.place, hub)
		for land: LabIsland in group["members"]:
			land.drift = group["drift"]
			land.spin = group["spin"]
			if turn != 0.0:
				var arm: Vector3 = LabSpace.between(hub_place, land.place)
				land.place = LabSpace.moved(land.place, arm.rotated(Vector3.UP, turn) - arm)
				land.yaw = wrapf(land.yaw + turn, -PI, PI)
			if by != Vector3.ZERO:
				land.place = LabSpace.moved(land.place, by)


func share_ends(land: LabIsland, made: Array[LabIsland]) -> void:
	for link: Dictionary in links.values():
		for side: String in ["a", "b"]:
			if link[side] != land.id or _world.carries(land, link["at_" + side]):
				continue
			for child: LabIsland in made:
				if _world.carries(child, link["at_" + side]):
					link[side] = child.id
	for id: String in links.keys():
		if links[id]["a"] == links[id]["b"]:
			untie(id)
		else:
			_show(id)


func adopt(child_id: String, parent_id: String) -> void:
	for id: String in links.keys():
		var link: Dictionary = links[id]
		if link["a"] != child_id and link["b"] != child_id:
			continue
		var a: String = parent_id if link["a"] == child_id else link["a"]
		var b: String = parent_id if link["b"] == child_id else link["b"]
		if a == b or between(link["kind"], a, b) != "":
			links.erase(id)
			_clear_view(id)
			continue
		link["a"] = a
		link["b"] = b
		var gap: float = _world.island(a).to_scene(link["at_a"]).distance_to(_world.island(b).to_scene(link["at_b"]))
		link["length"] = maxf(float(link["length"]), gap)
		_show(id)


func refit(scope: Dictionary) -> void:
	for id: String in links:
		var link: Dictionary = links[id]
		if not scope.has(link["a"]) and not scope.has(link["b"]):
			continue
		link["length"] = maxf(link["length"], _world.island(link["a"]).to_scene(link["at_a"]).distance_to(_world.island(link["b"]).to_scene(link["at_b"])))
		_show(id)


func check_joins() -> void:
	for id: String in links.keys():
		var link: Dictionary = links[id]
		if link["kind"] == FUSED and not _world.growth.touching(link["a"], link["b"]):
			untie(id)
			_world.said.emit("兩座島分開了")


func _clear_view(id: String) -> void:
	if is_instance_valid(_views.get(id)):
		(_views[id] as Node).queue_free()
	_views.erase(id)


func _berth(land: LabIsland, at: Vector3, toward: Vector3) -> float:
	var axis := at.direction_to(toward)
	var side := axis.cross(Vector3.UP).normalized() * 1.12
	var limit := minf(5.0, at.distance_to(toward) * 0.4)
	var step := -0.42
	while step < limit:
		var deck := at + axis * step + Vector3.UP * 0.09
		if land.volume.density(deck) < LabVolume.SOLID and land.volume.density(deck - side) < LabVolume.SOLID and land.volume.density(deck + side) < LabVolume.SOLID:
			break
		step += 0.12
	return minf(step + 0.42, limit)


func _mooring(land: LabIsland, at: Vector3) -> Vector3:
	var inward := land.middle - at
	inward.y = 0.0
	var foot := at + inward.normalized() * 0.33
	if land._grove != null:
		foot = land._grove.clear_mooring(foot, inward.normalized())
	var level := land.volume.top_at(foot)
	if is_finite(level):
		foot.y = level
	else:
		foot = at
	return land.to_scene(foot + Vector3.UP * 1.06)


func _show(id: String) -> void:
	_clear_view(id)
	var link: Dictionary = links[id]
	if link["kind"] == FUSED:
		return
	var one: LabIsland = _world.island(link["a"])
	var from: Vector3 = link["at_a"]
	var to: Vector3 = one.to_island(_world.island(link["b"]).to_scene(link["at_b"]))
	if link["kind"] == ROPE:
		var tow := TowLine.new(link["length"])
		_views[id] = tow
		_world.add_child(tow)
		return
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 0.3, from.distance_to(to) + 1.0)
	var two: LabIsland = _world.island(link["b"])
	var start := _berth(one, from, to)
	var finish := _berth(two, link["at_b"], two.to_island(one.to_scene(from)))
	var look := MeshInstance3D.new()
	look.mesh = Joinery.new().bridge(shape.size.z - start - finish)
	look.position.z = (finish - start) * 0.5
	look.material_override = LabIsland.materials().craft
	var hull := CollisionShape3D.new()
	hull.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(look)
	body.add_child(hull)
	one.add_child(body)
	body.transform = Transform3D(Basis.looking_at(to - from), (from + to) * 0.5)
	_views[id] = body


func draw() -> void:
	for id: String in _views:
		var link: Dictionary = links[id]
		if link["kind"] != ROPE:
			continue
		var from := _mooring(_world.island(link["a"]), link["at_a"])
		var to := _mooring(_world.island(link["b"]), link["at_b"])
		var slack: float = maxf(float(link["length"]) - from.distance_to(to), 0.0)
		var span := Vector2(to.x - from.x, to.z - from.z).length()
		var sag := minf(span * 0.18, minf(8.0, span * 0.068 + sqrt(slack * float(link["length"])) * 0.48))
		(_views[id] as TowLine).draw_span(from, to, sag)


func export_state() -> Dictionary:
	var packed: Dictionary = {}
	for id: String in links:
		var link: Dictionary = links[id].duplicate()
		for key: String in ["at_a", "at_b"]:
			link[key] = [link[key].x, link[key].y, link[key].z]
		packed[id] = link
	return {"made": _world.links_made, "links": packed}


func restore_scope(saved: Dictionary, scope: Dictionary) -> void:
	for id: String in links.keys():
		if scope.has(links[id]["a"]) or scope.has(links[id]["b"]):
			untie(id)
	for id: String in saved:
		var link: Dictionary = (saved[id] as Dictionary).duplicate()
		if not (scope.has(link["a"]) or scope.has(link["b"])) or not _world.islands.has(link["a"]) or not _world.islands.has(link["b"]):
			continue
		for key: String in ["at_a", "at_b"]:
			link[key] = Vector3(link[key][0], link[key][1], link[key][2])
		links[id] = link
		_show(id)
	regroup()


func import_state(state: Dictionary) -> void:
	for id: String in _views:
		if is_instance_valid(_views[id]):
			(_views[id] as Node).queue_free()
	_views.clear()
	links.clear()
	_world.links_made = int(state["made"])
	for id: String in state["links"]:
		var link: Dictionary = (state["links"][id] as Dictionary).duplicate()
		for key: String in ["at_a", "at_b"]:
			link[key] = Vector3(link[key][0], link[key][1], link[key][2])
		links[id] = link
	regroup()
	for id: String in links:
		_show(id)
