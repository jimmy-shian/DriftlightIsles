class_name LabWorld
extends Node3D

signal island_split(parent_id: String, child_id: String)
signal crumbs_gathered(units: int)
signal recentered(by: Vector3)
signal rider_turned(node: Node3D, by: float)
signal said(text: String)

const VERSION: int = 1
const UNIT: float = 255.0
const LEAST_ISLAND: int = 80
const WATER_EVERY: int = 4
const PART_SPEED: float = 0.5

var space: LabSpace = LabSpace.new()
var islands: Dictionary = {}
var dormant: Dictionary = {}
var children_made: Dictionary = {}
var links_made: int = 0
var store: Dictionary = {}
var bag: Dictionary = {}
var vault: Dictionary = {}
var riders: Array[Dictionary] = []
var links: LabLinks
var helm: LabHelm
var impact: LabImpact
var history: LabHistory
var growth: LabGrowth
var relics: LabRelics
var settle: LabSettle
var sky_body: LabSkyBody
var weather: DayWeather
var fences: Array[Vector4] = []
var bound: float = INF
var pinned: Dictionary = {}
var occupied: Callable
var show_roots: bool = false
var sky_water: int = 0
var running: bool = true
var step_ms: float = 0.0
var edit_ms: float = 0.0
var split_ms: float = 0.0

var _tick: int = 0


func _init() -> void:
	links = LabLinks.new(self)
	helm = LabHelm.new(self)
	impact = LabImpact.new(self)
	history = LabHistory.new(self)
	growth = LabGrowth.new(self)
	relics = LabRelics.new(self)
	settle = LabSettle.new(self)


func _ready() -> void:
	process_physics_priority = -20


func _physics_process(delta: float) -> void:
	if running:
		step(delta)


func island(id: String) -> LabIsland:
	return islands.get(id)


func found(id: String, shape: LabVolume, at: PackedFloat64Array, with_core: bool = true, wet: bool = true) -> LabIsland:
	var made := LabIsland.new()
	made.setup(id, shape)
	made.place = at
	if with_core:
		made.core_id = "core:" + id
		made.managed_by = made.core_id
		made.core_at = Vector3(made.middle.x, shape.top_at(made.middle), made.middle.z)
		made.maturity = 1.0
	_admit(made)
	if wet:
		made.attach_water(LabWater.new())
	links.regroup()
	return made


func _admit(made: LabIsland) -> void:
	islands[made.id] = made
	made.settle_transform(space)
	add_child(made)
	if show_roots and made.origin_id.is_empty():
		LabGrowth.add_core(made)


func fresh_child_id(parent_id: String) -> String:
	children_made[parent_id] = int(children_made.get(parent_id, 0)) + 1
	return "%s/%d" % [parent_id, children_made[parent_id]]


func family(id: String) -> Array[String]:
	var found_ids: Array[String] = [id]
	for other: String in islands:
		if other != id and (islands[other] as LabIsland).lineage.has(id):
			found_ids.append(other)
	return found_ids


func earn(gained: Dictionary) -> void:
	for kind: int in gained:
		store[kind] = int(store.get(kind, 0)) + int(gained[kind])


func can_pay(cost: Dictionary) -> bool:
	for kind: int in cost:
		if int(store.get(kind, 0)) < int(cost[kind]):
			return false
	return true


func pay(cost: Dictionary) -> void:
	for kind: int in cost:
		store[kind] = int(store.get(kind, 0)) - int(cost[kind])


func dig(point: Vector3, radius: float) -> Dictionary:
	var points: Array[Vector3] = [point]
	return dig_many(points, radius)


func sever(land: LabIsland, through: Vector3, along: Vector3) -> Dictionary:
	var local: Vector3 = land.to_island(through)
	var way: Vector3 = Basis(Vector3.UP, -land.yaw) * Vector3(along.x, 0.0, along.z).normalized()
	var points: Array[Vector3] = []
	var span: int = ceili(land.reach * 2.0 / 1.6)
	for step_at: int in range(-span, span + 1):
		var y: float = land.volume.origin.y
		while y < land.volume.origin.y + land.volume.size.y:
			var at := Vector3(local.x, y, local.z) + way * step_at * 1.6
			if land.volume.density(at) > 0.0 or land.volume.density(at + Vector3.UP) > 0.0:
				points.append(land.to_scene(at))
			y += 1.6
	return dig_many(points, 1.7)


func dig_many(points: Array[Vector3], radius: float) -> Dictionary:
	var from: int = Time.get_ticks_usec()
	var total: Dictionary = {}
	var changes: Array[Dictionary] = []
	var born: Array[String] = []
	for id: String in islands.keys():
		var land: LabIsland = islands[id]
		var frozen: LabVolume
		var cut: Dictionary = {}
		for point: Vector3 in points:
			var local: Vector3 = land.to_island(point)
			if local.distance_to(land.middle) > land.reach + radius + 2.0:
				continue
			if frozen == null:
				frozen = land.volume.copy()
			var bite: Dictionary = land.volume.carve(local, radius)
			if not bite["touched"]:
				continue
			if cut.is_empty():
				cut = bite
				continue
			cut["low"] = (cut["low"] as Vector3i).min(bite["low"])
			cut["high"] = (cut["high"] as Vector3i).max(bite["high"])
			for kind: int in bite["gained"]:
				cut["gained"][kind] = int(cut["gained"].get(kind, 0)) + int(bite["gained"][kind])
		if cut.is_empty():
			continue
		var fell: Dictionary = settle.slump(land, frozen, cut["low"], cut["high"], cut["gained"])
		cut["low"] = fell["low"]
		cut["high"] = fell["high"]
		for kind: int in cut["gained"]:
			total[kind] = int(total.get(kind, 0)) + int(cut["gained"][kind])
		var change: Dictionary = {"island": id, "before": frozen.copy_box(cut["low"], cut["high"]), "after": land.volume.copy_box(cut["low"], cut["high"])}
		if land.volume.may_split(cut["low"], cut["high"]):
			var parts: Array[PackedInt32Array] = land.volume.components()
			if parts.size() > 1:
				change = split(land, parts, frozen, total)
				born.append_array(change["children"].keys())
		if not change.has("whole"):
			land.touch(cut["low"], cut["high"])
			var lost: int = 0
			for kind: int in cut["gained"]:
				lost += int(cut["gained"][kind])
			land.stretch(land.middle, 0.0, -lost)
		changes.append(change)
	edit_ms = (Time.get_ticks_usec() - from) / 1000.0
	if changes.is_empty():
		return {}
	earn(total)
	var op: Dictionary = history.record({"kind": "terrain", "changes": changes, "gained": total, "spent": {}})
	for change: Dictionary in changes:
		settle.settle(island(change["island"]), op)
	for id: String in born:
		settle.settle(island(id), op)
	links.check_joins()
	return {"gained": total, "children": born}


func fill(point: Vector3, radius: float, kind: int) -> Dictionary:
	var from: int = Time.get_ticks_usec()
	var chosen: LabIsland
	var nearest: float = radius + 1.5
	for id: String in islands:
		var land: LabIsland = islands[id]
		var gap: float = surface_gap(land, land.to_island(point), nearest)
		if gap < nearest:
			nearest = gap
			chosen = land
	if chosen == null:
		return {}
	var local: Vector3 = chosen.to_island(point)
	make_room(chosen, local, radius)
	var frozen: LabVolume = chosen.volume.copy()
	var laid: Dictionary = chosen.volume.fill(local, radius, kind, int(store.get(kind, 0)))
	edit_ms = (Time.get_ticks_usec() - from) / 1000.0
	if not laid["touched"]:
		return {}
	var spent: Dictionary = {kind: laid["spent"]}
	pay(spent)
	history.record({"kind": "terrain", "changes": [{"island": chosen.id, "before": frozen.copy_box(laid["low"], laid["high"]), "after": chosen.volume.copy_box(laid["low"], laid["high"])}], "gained": {}, "spent": spent})
	chosen.touch(laid["low"], laid["high"])
	chosen.stretch(local, radius, laid["spent"])
	settle.settle(chosen)
	return {"spent": spent, "island": chosen.id}


func surface_gap(land: LabIsland, local: Vector3, limit: float) -> float:
	var best: float = limit
	var center: Vector3i = land.volume.to_cell(local)
	var around: int = ceili(limit)
	for y: int in range(-around, around + 1):
		for z: int in range(-around, around + 1):
			for x: int in range(-around, around + 1):
				var cell: Vector3i = center + Vector3i(x, y, z)
				if land.volume.solid(cell):
					best = minf(best, land.volume.to_point(cell).distance_to(local))
	return best


func make_room(land: LabIsland, local: Vector3, radius: float) -> void:
	var more: Array[Vector3i] = land.volume.room_for(local, radius)
	if more[0] == Vector3i.ZERO and more[1] == Vector3i.ZERO:
		return
	var before: Vector3i = land.volume.size
	land.volume.pad(more[0], more[1])
	if land.water != null:
		land.water.remap(more[0], before)
	land.touch_all()


func split(land: LabIsland, parts: Array[PackedInt32Array], frozen: LabVolume, gained: Dictionary) -> Dictionary:
	var from: int = Time.get_ticks_usec()
	parts.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return LabVolume.run_cells(a) > LabVolume.run_cells(b))
	var keep: int = 0
	if land.core_at.is_finite():
		var root: int = _part_under(land.volume, parts, land.core_at)
		if root >= 0 and LabVolume.run_cells(parts[root]) >= LEAST_ISLAND:
			keep = root
	var record: Dictionary = {"island": land.id, "whole": frozen, "children": {}, "crumbs": 0}
	var made: Array[LabIsland] = []
	var crumbs: int = 0
	for i: int in parts.size():
		if i == keep:
			continue
		var part: Dictionary = land.volume.take_part(parts[i], land.water != null)
		var shape: LabVolume = part["volume"]
		if LabVolume.run_cells(parts[i]) < LEAST_ISLAND:
			for index: int in shape.data.size():
				if shape.data[index] > 0:
					gained[shape.kinds[index]] = int(gained.get(shape.kinds[index], 0)) + shape.data[index]
					crumbs += shape.data[index]
			continue
		var child := LabIsland.new()
		child.setup(fresh_child_id(land.id), shape, parts[i], land.volume)
		child.inherit(land)
		_admit(child)
		if land.water != null:
			child.attach_water(LabWater.new())
			land.water.move_part(child.water, part["low"], part["cells"])
		made.append(child)
		record["children"][child.id] = true
	land.measure(parts[keep])
	land.touch_all()
	if land.water != null:
		land.water.terrain_changed(Vector3i.ZERO, land.volume.size - Vector3i.ONE)
	_share_props(land, made)
	links.share_ends(land, made)
	for child: LabIsland in made:
		var away: Vector3 = Basis(Vector3.UP, land.yaw) * (child.middle - land.middle)
		away.y *= 0.3
		child.drift = land.drift + away.normalized() * PART_SPEED
	links.regroup()
	record["after"] = land.volume.copy()
	record["states"] = {}
	for child: LabIsland in made:
		record["states"][child.id] = {"volume": child.volume.copy()}
		island_split.emit(land.id, child.id)
	record["crumbs"] = crumbs
	if crumbs > 0:
		crumbs_gathered.emit(crumbs)
	split_ms = (Time.get_ticks_usec() - from) / 1000.0
	return record


func _part_under(volume: LabVolume, parts: Array[PackedInt32Array], at: Vector3) -> int:
	var cell: Vector3i = volume.to_cell(at)
	for drop: int in 8:
		var here: Vector3i = cell + Vector3i.DOWN * drop
		if volume.solid(here):
			var index: int = volume.index_of(here)
			for i: int in parts.size():
				for run: int in range(0, parts[i].size(), 2):
					if index >= parts[i][run] and index <= parts[i][run + 1]:
						return i
	return -1


func carries(land: LabIsland, at: Vector3) -> bool:
	for drop: int in 4:
		if land.volume.density(at + Vector3.DOWN * (drop * 0.7 + 0.1)) >= LabVolume.SOLID:
			return true
	return false


func _share_props(land: LabIsland, made: Array[LabIsland]) -> void:
	var groups: Dictionary = {}
	for prop_id: String in land.props:
		var key: String = land.props[prop_id].get("group", prop_id)
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(prop_id)
	for key: String in groups:
		var stay: int = 0
		var best: LabIsland = null
		var most: int = 0
		for prop_id: String in groups[key]:
			if carries(land, land.props[prop_id]["at"]):
				stay += 1
		for child: LabIsland in made:
			var votes: int = 0
			for prop_id: String in groups[key]:
				if carries(child, land.props[prop_id]["at"]):
					votes += 1
			if votes > most:
				most = votes
				best = child
		if best == null or stay >= most:
			continue
		for prop_id: String in groups[key]:
			best.add_prop(prop_id, land.remove_prop(prop_id))


func absorb(child: LabIsland, parent: LabIsland) -> void:
	var shift := Vector3i((child.volume.origin - parent.volume.origin).round())
	if child.water != null and parent.water != null:
		parent.water.take_part_back(child.water, shift)
	for prop_id: String in child.props.keys():
		parent.add_prop(prop_id, child.remove_prop(prop_id))
	for rider: Dictionary in riders:
		var node: Node3D = rider["node"]
		var local: Vector3 = child.to_island(node.global_position)
		if rider["island"] == child.id or (rider["island"] == "" and local.distance_to(child.middle) < child.reach + 3.0):
			node.global_position = lifted(parent, local)
			rider["island"] = parent.id
	links.adopt(child.id, parent.id)
	dormant[child.id] = {"origin_id": child.origin_id, "lineage": child.lineage.duplicate(), "core_id": child.core_id, "merged_into": parent.id}
	islands.erase(child.id)
	child.queue_free()


func lifted(land: LabIsland, local: Vector3) -> Vector3:
	var at: Vector3 = local
	for i: int in 80:
		if land.volume.density(at + Vector3.UP * 0.3) < LabVolume.SOLID and land.volume.density(at + Vector3.UP * 1.5) < LabVolume.SOLID:
			break
		at.y += 0.5
	return land.to_scene(at)


func put_prop(land: LabIsland, prop_id: String, record: Dictionary, noted: bool = true) -> bool:
	if where_is(prop_id) != "":
		return false
	land.add_prop(prop_id, record)
	if noted:
		history.record({"kind": "put", "island": land.id, "prop": prop_id, "record": record.duplicate()})
	return true


func take_prop(prop_id: String, noted: bool = true) -> bool:
	for id: String in islands:
		var land: LabIsland = islands[id]
		if land.props.has(prop_id):
			var record: Dictionary = land.remove_prop(prop_id)
			bag[prop_id] = record
			if noted:
				history.record({"kind": "take", "island": id, "prop": prop_id, "record": record.duplicate()})
			return true
	return false


func where_is(prop_id: String) -> String:
	if bag.has(prop_id):
		return "bag"
	if vault.has(prop_id):
		return "vault"
	for id: String in islands:
		if (islands[id] as LabIsland).props.has(prop_id):
			return id
	return ""


func ride(node: Node3D) -> void:
	riders.append({"node": node, "island": "", "local": Vector3.ZERO})


func is_pinned(group: Dictionary) -> bool:
	return not pinned.is_empty() and (group["members"] as Array).any(func(land: LabIsland) -> bool: return pinned.has(land.id))


func is_occupied(at: Vector3, reach: float) -> bool:
	return occupied.is_valid() and occupied.call(at, reach)


func held_off(group: Dictionary, by: Vector3) -> Vector3:
	if by == Vector3.ZERO or (fences.is_empty() and not is_finite(bound)):
		return by
	for land: LabIsland in group["members"]:
		var at: Vector3 = land.to_scene(land.middle)
		for fence: Vector4 in fences:
			var out: Vector3 = at - Vector3(fence.x, fence.y, fence.z)
			if out.length() < fence.w + land.reach and by.dot(out) < 0.0:
				by -= out.normalized() * by.dot(out.normalized())
		var flat := Vector3(at.x, 0.0, at.z)
		if flat.length() + land.reach > bound and by.dot(flat) > 0.0:
			by -= flat.normalized() * by.dot(flat.normalized())
	return by


func step(delta: float) -> void:
	var from: int = Time.get_ticks_usec()
	_tick += 1
	for rider: Dictionary in riders:
		_seat(rider)
	helm.step(delta)
	links.step(delta)
	impact.step(delta)
	links.move(delta)
	for id: String in islands:
		(islands[id] as LabIsland).settle_transform(space)
	for rider: Dictionary in riders:
		_carry(rider)
	var turn: int = 0
	for id: String in islands:
		var land: LabIsland = islands[id]
		if land.water != null and (_tick + turn) % WATER_EVERY == 0:
			land.water.step()
			land.water.redraw()
			_route_spill(land)
		land.pump()
		turn += 1
	settle.step(delta)
	growth.step(delta)
	links.draw()
	if sky_body != null:
		if weather != null:
			sky_body.set_hour(weather.day_share())
		if not riders.is_empty():
			sky_body.follow((riders[0]["node"] as Node3D).global_position)
	step_ms = (Time.get_ticks_usec() - from) / 1000.0


func _seat(rider: Dictionary) -> void:
	var node: Node3D = rider["node"]
	if node is Player:
		var walker: Player = node
		if walker.is_flying():
			rider["island"] = ""
			return
		if walker.state == Player.State.JUMP and rider["island"] != "" and islands.has(rider["island"]):
			_remember(rider)
			return
	var query := PhysicsRayQueryParameters3D.create(node.global_position + Vector3.UP * 0.6, node.global_position + Vector3.DOWN * 1.2, 1)
	if node is CollisionObject3D:
		query.exclude = [(node as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		if rider["island"] != "" and islands.has(rider["island"]):
			var land: LabIsland = islands[rider["island"]]
			if land.water != null and is_finite(land.water.level_at(land.to_island(node.global_position))):
				_remember(rider)
				return
		rider["island"] = ""
		return
	var owner_node: Node = hit["collider"]
	while owner_node != null and not owner_node is LabIsland:
		owner_node = owner_node.get_parent()
	rider["island"] = (owner_node as LabIsland).id if owner_node != null and islands.get((owner_node as LabIsland).id) == owner_node else _afloat(hit["position"])
	_remember(rider)


func _afloat(at: Vector3) -> String:
	for id: String in islands:
		if on_water(islands[id], (islands[id] as LabIsland).to_island(at)):
			return id
	return ""


func on_water(land: LabIsland, local: Vector3) -> bool:
	if land.water == null:
		return false
	var level: float = land.water.level_at(local)
	return is_finite(level) and absf(level - local.y) < 0.6


func _remember(rider: Dictionary) -> void:
	if rider["island"] == "":
		return
	var land: LabIsland = islands[rider["island"]]
	rider["local"] = land.to_island((rider["node"] as Node3D).global_position)
	rider["yaw"] = land.yaw


func _carry(rider: Dictionary) -> void:
	if rider["island"] == "" or not islands.has(rider["island"]):
		return
	var land: LabIsland = islands[rider["island"]]
	var node: Node3D = rider["node"]
	var target: Vector3 = land.to_scene(rider["local"])
	var shift: Vector3 = target - node.global_position
	if shift == Vector3.ZERO:
		return
	node.global_position = target
	var turned: float = land.yaw - float(rider["yaw"])
	if node is Player:
		var walker: Player = node
		if walker.safe_point.is_finite():
			walker.safe_point += shift
		walker.velocity = walker.velocity.rotated(Vector3.UP, turned)
		if walker.is_climbing():
			var before: Vector3 = target - shift
			for field: String in ["_climb_from", "_climb_to", "_climb_seen"]:
				walker.set(field, target + ((walker.get(field) as Vector3) - before).rotated(Vector3.UP, turned))
		if walker.visual != null:
			walker.visual.rotation.y += turned
	if turned != 0.0:
		rider_turned.emit(node, turned)


func recenter(around: Vector3) -> bool:
	var by: Vector3 = space.recenter(around)
	if by == Vector3.ZERO:
		return false
	for id: String in islands:
		(islands[id] as LabIsland).settle_transform(space)
		(islands[id] as LabIsland).force_update_transform()
		(islands[id] as LabIsland).reset_physics_interpolation()
	for rider: Dictionary in riders:
		var node: Node3D = rider["node"]
		node.global_position -= by
		if node is Player:
			for field: String in ["safe_point", "_hover_anchor", "_climb_from", "_climb_to", "_climb_seen", "_stuck_anchor"]:
				if field in node and node.get(field) is Vector3 and (node.get(field) as Vector3).is_finite():
					node.set(field, (node.get(field) as Vector3) - by)
		node.reset_physics_interpolation()
	if sky_body != null:
		sky_body.shifted(by)
	recentered.emit(by)
	return true


func _route_spill(land: LabIsland) -> void:
	for drop: Dictionary in land.water.take_spill():
		var at: Vector3 = land.to_scene(drop["at"])
		var left: int = drop["amount"]
		for id: String in islands:
			var below: LabIsland = islands[id]
			if below == land or below.water == null or left == 0:
				continue
			var local: Vector3 = below.to_island(at)
			if Vector2(local.x - below.middle.x, local.z - below.middle.z).length() > below.reach or local.y < below.middle.y:
				continue
			var top: float = below.volume.top_at(local)
			if is_nan(top) or top > local.y + 1.0:
				continue
			left -= below.water.pour(below.volume.to_cell(Vector3(local.x, top + 1.0, local.z)), left)
		sky_water += left


func water_total() -> int:
	var total: int = sky_water
	for id: String in islands:
		var land: LabIsland = islands[id]
		if land.water != null:
			total += land.water.total() + land.water.pending_spill()
	return total


func earth_total() -> int:
	var total: int = 0
	for id: String in islands:
		total += (islands[id] as LabIsland).volume.mass()
	for kind: int in store:
		total += int(store[kind])
	return total


func finish_meshes() -> void:
	for id: String in islands:
		(islands[id] as LabIsland).finish_now()


func export_state() -> Dictionary:
	var lands: Array = []
	for id: String in islands:
		lands.append((islands[id] as LabIsland).export_state())
	var seats: Array = []
	for rider: Dictionary in riders:
		_seat(rider)
		var node: Node3D = rider["node"]
		var place: PackedFloat64Array = space.to_place(node.global_position)
		var local: Vector3 = rider["local"]
		seats.append({"island": rider["island"], "local": [local.x, local.y, local.z], "place": Array(place), "turn": (node as Player).visual.rotation.y - _yaw_of(rider["island"]) if node is Player and (node as Player).visual != null else 0.0})
	return {
		"version": VERSION,
		"islands": lands,
		"dormant": dormant.duplicate(true),
		"children_made": children_made.duplicate(),
		"links": links.export_state(),
		"store": store.duplicate(),
		"bag": _pack_all(bag),
		"vault": _pack_all(vault),
		"sky_water": sky_water,
		"helm": helm.export_state(),
		"wounds": impact.export_state(),
		"growth": growth.export_state(),
		"relics": relics.export_state(),
		"snapshots": history.export_state(),
		"center": Array(space.center),
		"riders": seats,
		"sky_body": sky_body.export_state() if sky_body != null else {},
	}


func _yaw_of(id: String) -> float:
	return (islands[id] as LabIsland).yaw if islands.has(id) else 0.0


func _pack_all(things: Dictionary) -> Dictionary:
	var packed: Dictionary = {}
	for key: String in things:
		packed[key] = LabIsland.pack_prop(things[key])
	return packed


func import_state(state: Dictionary) -> bool:
	if int(state.get("version", 0)) != VERSION:
		return false
	for id: String in islands.keys():
		(islands[id] as LabIsland).finish_jobs()
		(islands[id] as LabIsland).free()
	islands.clear()
	space.center = PackedFloat64Array(state["center"])
	for saved: Dictionary in state["islands"]:
		var made := LabIsland.new()
		made.import_state(saved)
		_admit(made)
		if saved["water"] != null:
			made.attach_water(LabWater.new())
			made.water.import_state(saved["water"])
	dormant = (state["dormant"] as Dictionary).duplicate(true)
	children_made = _whole(state["children_made"])
	store = {}
	for kind: Variant in state["store"]:
		store[int(kind)] = int(state["store"][kind])
	bag = _unpack_all(state["bag"])
	vault = _unpack_all(state["vault"])
	sky_water = int(state["sky_water"])
	links.import_state(state["links"])
	helm.import_state(state["helm"])
	impact.import_state(state["wounds"])
	growth.import_state(state["growth"])
	relics.import_state(state["relics"])
	history.import_state(state["snapshots"])
	if sky_body != null and not (state.get("sky_body", {}) as Dictionary).is_empty():
		sky_body.import_state(state["sky_body"])
	settle.settle_all()
	for i: int in mini(riders.size(), (state["riders"] as Array).size()):
		var seat: Dictionary = state["riders"][i]
		var node: Node3D = riders[i]["node"]
		if islands.has(seat["island"]):
			var land: LabIsland = islands[seat["island"]]
			node.global_position = land.to_scene(Vector3(seat["local"][0], seat["local"][1], seat["local"][2]))
			riders[i]["island"] = land.id
			if node is Player and (node as Player).visual != null:
				(node as Player).visual.rotation.y = land.yaw + float(seat["turn"])
		else:
			node.global_position = space.to_scene(PackedFloat64Array(seat["place"]))
			riders[i]["island"] = ""
		node.reset_physics_interpolation()
	return true


static func _whole(source: Dictionary) -> Dictionary:
	var made: Dictionary = {}
	for key: String in source:
		made[key] = int(source[key])
	return made


func _unpack_all(things: Dictionary) -> Dictionary:
	var made: Dictionary = {}
	for key: String in things:
		made[key] = LabIsland.unpack_prop(things[key])
	return made


func save_to(path: String) -> int:
	var packed: PackedByteArray = JSON.stringify(export_state()).to_utf8_buffer()
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null or not file.store_buffer(packed):
		return 0
	file.close()
	if DirAccess.rename_absolute(path + ".tmp", path) != OK:
		return 0
	return packed.size()


func load_from(path: String) -> bool:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed is Dictionary and import_state(parsed)
