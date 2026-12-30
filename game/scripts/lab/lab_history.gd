class_name LabHistory
extends RefCounted

const DEPTH: int = 60
const BYTES_MOST: int = 12582912
const ASIDE_STEP: float = 3.0
const ASIDE_MOST: int = 80

var undo_list: Array[Dictionary] = []
var redo_list: Array[Dictionary] = []
var snapshots: Dictionary = {}
var last_ms: float = 0.0
var byte_limit: int = BYTES_MOST
var aside: Vector3 = Vector3.ZERO

var _world: LabWorld


func _init(world: LabWorld) -> void:
	_world = world


func record(op: Dictionary) -> Dictionary:
	var kept: Dictionary = _shrink(op)
	kept["bytes"] = var_to_bytes(kept).size()
	undo_list.append(kept)
	redo_list.clear()
	while undo_list.size() > DEPTH or (undo_list.size() > 1 and bytes() > byte_limit):
		undo_list.pop_front()
	return kept


func bytes() -> int:
	var total: int = 0
	for op: Dictionary in undo_list + redo_list:
		total += int(op["bytes"])
	return total


func _shrink(op: Dictionary) -> Dictionary:
	if op["kind"] != "terrain":
		return op
	var kept: Dictionary = op.duplicate()
	kept["changes"] = []
	for change: Dictionary in op["changes"]:
		var small: Dictionary = change.duplicate()
		for key: String in ["before", "after", "whole"]:
			if small.get(key) is LabVolume:
				small[key] = (small[key] as LabVolume).pack()
			elif small.has(key):
				small[key] = LabVolume.pack_grid(small[key])
		if small.has("states"):
			small["states"] = {}
			for id: String in change["states"]:
				small["states"][id] = {"volume": (change["states"][id]["volume"] as LabVolume).pack()}
		(kept["changes"] as Array).append(small)
	return kept


func undo() -> String:
	if undo_list.is_empty():
		return "沒有可以復原的操作"
	var from: int = Time.get_ticks_usec()
	var why: String = _play(undo_list.back(), true)
	if why == "":
		redo_list.append(undo_list.pop_back())
	last_ms = (Time.get_ticks_usec() - from) / 1000.0
	return why


func redo() -> String:
	if redo_list.is_empty():
		return "沒有可以重做的操作"
	var from: int = Time.get_ticks_usec()
	var why: String = _play(redo_list.back(), false)
	if why == "":
		undo_list.append(redo_list.pop_back())
	last_ms = (Time.get_ticks_usec() - from) / 1000.0
	return why


func _play(op: Dictionary, back: bool) -> String:
	match op["kind"]:
		"terrain":
			return _play_terrain(op, back)
		"put", "take":
			return _play_prop(op, back)
		"restore":
			if back:
				return _swap(op["scope"], op["before"], "" if op["with_place"] else str(op["root"]))
			return str(restore(op["name"], op["with_place"], false).get("refuse", ""))
	return "這個操作不能復原"


func _play_terrain(op: Dictionary, back: bool) -> String:
	var cost: Dictionary = op["gained"] if back else op["spent"]
	if not _world.can_pay(cost):
		return "挖到的材料已經用掉了，補回來才能復原"
	for change: Dictionary in op["changes"]:
		if not _world.islands.has(change["island"]):
			return "這座島已經改變，請用快照還原"
		if back and change.has("whole"):
			for child_id: String in change["children"]:
				if not _world.islands.has(child_id):
					return "分出去的島已經改變，請用快照還原"
				if _world.island(child_id).core_id != "":
					return "分出去的島已長出自己的核心，請用快照還原"
	_world.pay(cost)
	_world.earn(op["spent"] if back else op["gained"])
	for change: Dictionary in op["changes"]:
		var land: LabIsland = _world.island(change["island"])
		if not change.has("whole"):
			var patch: Dictionary = LabVolume.open_grid(change["before"] if back else change["after"])
			land.volume.paste_box(patch)
			var shift := Vector3i((Vector3(patch["origin"]) - land.volume.origin).round())
			land.touch(patch["low"] + shift, patch["high"] + shift)
			land.stretch(Vector3((patch["low"] + patch["high"]) as Vector3i) * 0.5 + (patch["origin"] as Vector3), Vector3((patch["high"] - patch["low"]) as Vector3i).length() * 0.5, 0)
		elif back:
			for child_id: String in change["children"]:
				_world.absorb(_world.island(child_id), land)
			_shape(land, LabVolume.unpack(change["whole"]))
		else:
			_shape(land, LabVolume.unpack(change["after"]))
			_split_again(land, change)
		if change.has("whole"):
			land.measure()
		_free_riders(land)
	if back:
		_world.settle.lift_back(op)
	for change: Dictionary in op["changes"]:
		_world.settle.settle(_world.island(change["island"]), {} if back else op)
		for child_id: String in change.get("children", {}):
			if _world.islands.has(child_id):
				_world.settle.settle(_world.island(child_id), {} if back else op)
	_world.links.regroup()
	_world.links.check_joins()
	return ""


func _split_again(land: LabIsland, change: Dictionary) -> void:
	var made: Array[LabIsland] = []
	for child_id: String in change["states"]:
		var child: LabIsland = _revive(child_id, LabVolume.unpack(change["states"][child_id]["volume"]), land)
		if land.water != null:
			child.attach_water(LabWater.new())
			var low := Vector3i((child.volume.origin - land.volume.origin).round())
			var cells: Dictionary = {}
			for index: int in child.volume.data.size():
				if child.volume.data[index] > 0:
					cells[land.volume.index_of(child.volume.cell_of(index) + low)] = true
			land.water.move_part(child.water, low, cells)
		made.append(child)
	_world._share_props(land, made)
	_world.links.share_ends(land, made)


func _revive(id: String, shape: LabVolume, land: LabIsland) -> LabIsland:
	var child := LabIsland.new()
	child.setup(id, shape)
	child.inherit(land)
	_world.dormant.erase(id)
	_world._admit(child)
	return child


func _shape(land: LabIsland, shape: LabVolume) -> void:
	if land.volume.size == shape.size and land.volume.origin.is_equal_approx(shape.origin):
		land.volume.data = shape.data.duplicate()
		land.volume.kinds = shape.kinds.duplicate()
	else:
		var low := Vector3i((land.volume.origin - shape.origin).round()).max(Vector3i.ZERO)
		var high := Vector3i((shape.origin + Vector3(shape.size) - land.volume.origin - Vector3(land.volume.size)).round()).max(Vector3i.ZERO)
		if low != Vector3i.ZERO or high != Vector3i.ZERO:
			var before: Vector3i = land.volume.size
			land.volume.pad(low, high)
			if land.water != null:
				land.water.remap(low, before)
		land.volume.data.fill(0)
		land.volume.paste_box(shape.copy_box(Vector3i.ZERO, shape.size - Vector3i.ONE))
	land.touch_all()
	if land.water != null:
		land.water.terrain_changed(Vector3i.ZERO, land.volume.size - Vector3i.ONE)


func _free_riders(land: LabIsland) -> void:
	for rider: Dictionary in _world.riders:
		var node: Node3D = rider["node"]
		var local: Vector3 = land.to_island(node.global_position)
		if local.distance_to(land.middle) < land.reach + 3.0 and land.volume.density(local + Vector3.UP * 0.5) >= LabVolume.SOLID:
			node.global_position = _world.lifted(land, local)


func _play_prop(op: Dictionary, back: bool) -> String:
	var placing: bool = (op["kind"] == "put") != back
	var prop_id: String = op["prop"]
	var where: String = _world.where_is(prop_id)
	if placing:
		if where != "bag" or not _world.islands.has(op["island"]):
			return "這件東西已經不在背包裡"
		_world.bag.erase(prop_id)
		_world.island(op["island"]).add_prop(prop_id, (op["record"] as Dictionary).duplicate())
		return ""
	if where == "" or where == "bag" or where == "vault":
		return "這件東西已經被移走"
	_world.take_prop(prop_id, false)
	return ""


func take(title: String, root: String) -> bool:
	if not _world.islands.has(root) or title.strip_edges() == "":
		return false
	var saved: Dictionary = {}
	for id: String in _world.family(root):
		var state: Dictionary = _world.island(id).export_state()
		state["water"] = null
		saved[id] = state
	snapshots[title] = {"root": root, "islands": saved, "links": _world.links.export_state()["links"]}
	return true


func preview(title: String, with_place: bool = false) -> Dictionary:
	if not snapshots.has(title):
		return {"refuse": "找不到這份快照"}
	var from: int = Time.get_ticks_usec()
	var shot: Dictionary = snapshots[title]
	var plan: Dictionary = {"refuse": "", "islands": {}, "absorb": [], "keep": [], "revive": [], "props_back": [], "props_kept": [], "props_gone": [], "props_new": [], "in_the_way": [], "links": 0, "moves": 0.0, "water": 0, "blocked_by": [], "aside": Vector3.ZERO}
	for id: String in _world.family(shot["root"]):
		if shot["islands"].has(id):
			continue
		if _world.island(id).core_id == "":
			(plan["absorb"] as Array).append(id)
		else:
			(plan["keep"] as Array).append(id)
	for id: String in shot["islands"]:
		for prop_id: String in shot["islands"][id]["props"]:
			var where: String = _world.where_is(prop_id)
			if where == "":
				(plan["props_gone"] as Array).append(prop_id)
			elif _is_first(prop_id) or (not shot["islands"].has(where) and where not in plan["absorb"]):
				(plan["props_kept"] as Array).append(prop_id)
			else:
				(plan["props_back"] as Array).append(prop_id)
		if not _world.islands.has(id):
			(plan["revive"] as Array).append(id)
			continue
		var land: LabIsland = _world.island(id)
		var target: LabVolume = _fitted(LabVolume.from_state(shot["islands"][id]["terrain"]), land.volume)
		var gain: int = 0
		var loss: int = 0
		var low := Vector3i.ONE * 100000
		var high := -Vector3i.ONE
		for index: int in land.volume.data.size():
			var off: int = target.data[index] - land.volume.data[index]
			if off == 0:
				continue
			if off > 0:
				gain += off
			else:
				loss -= off
			var cell: Vector3i = land.volume.cell_of(index)
			low = low.min(cell)
			high = high.max(cell)
			if land.water != null and off > 0 and target.data[index] >= LabVolume.SOLID:
				plan["water"] = int(plan["water"]) + land.water.cells[index]
		plan["islands"][id] = {"gain": gain / LabWorld.UNIT, "loss": loss / LabWorld.UNIT, "low": low, "high": high}
		var saved_place := PackedFloat64Array(shot["islands"][id]["place"])
		plan["moves"] = maxf(plan["moves"], LabSpace.distance(saved_place, land.place) if with_place else 0.0)
		for rider: Dictionary in _world.riders:
			var feet: Vector3i = land.volume.to_cell(land.to_island((rider["node"] as Node3D).global_position))
			if gain + loss > 0 and feet.clamp(low - Vector3i.ONE * 2, high + Vector3i.ONE * 2) == feet:
				(plan["in_the_way"] as Array).append(str((rider["node"] as Node).name))
	for id: String in shot["islands"].keys() + plan["absorb"]:
		if _world.islands.has(id):
			for prop_id: String in _world.island(id).props:
				if not _in_shot(shot, prop_id):
					(plan["props_new"] as Array).append(prop_id)
	for link_id: String in _world.links.links:
		var link: Dictionary = _world.links.links[link_id]
		if link["a"] in plan["absorb"] or link["b"] in plan["absorb"]:
			plan["links"] = int(plan["links"]) + 1
		elif with_place and (shot["islands"].has(link["a"]) or shot["islands"].has(link["b"])) and not shot["links"].has(link_id):
			plan["links"] = int(plan["links"]) + 1
	if not with_place and _world.islands.has(shot["root"]):
		plan.merge(_give_way(shot["islands"].keys(), plan["absorb"], shot), true)
		plan["moves"] = (plan["aside"] as Vector3).length()
	if with_place:
		var bodies: Array[Dictionary] = []
		for id: String in shot["islands"]:
			var saved: Dictionary = shot["islands"][id]
			bodies.append({"volume": LabVolume.from_state(saved["terrain"]), "place": PackedFloat64Array(saved["place"]), "yaw": float(saved["yaw"])})
		plan.merge(_aside(bodies, _outsiders(shot["islands"].keys() + plan["absorb"], shot["links"])), true)
		for link_id: String in shot["links"]:
			var link: Dictionary = shot["links"][link_id]
			if not _world.links.links.has(link_id) and (shot["islands"].has(link["a"]) or shot["islands"].has(link["b"])):
				plan["links"] = int(plan["links"]) + 1
	last_ms = (Time.get_ticks_usec() - from) / 1000.0
	return plan


func _give_way(ids: Array, absorbed: Array, shot: Dictionary) -> Dictionary:
	var bodies: Array[Dictionary] = []
	for id: String in ids:
		var here: LabIsland = _world.island(id) if _world.islands.has(id) else _world.island(shot["root"])
		bodies.append({"volume": LabVolume.from_state(shot["islands"][id]["terrain"]), "place": here.place, "yaw": here.yaw})
	return _clear_of(bodies, _outsiders(ids + absorbed, _world.links.links), _bodies_now(ids + absorbed))


func _bodies_now(ids: Array) -> Array[Dictionary]:
	var bodies: Array[Dictionary] = []
	for id: String in ids:
		if _world.islands.has(id):
			var land: LabIsland = _world.island(id)
			bodies.append({"volume": land.volume, "place": land.place, "yaw": land.yaw})
	return bodies


func _clear_of(bodies: Array[Dictionary], others: Array[LabIsland], now: Array[Dictionary]) -> Dictionary:
	var already: Array[LabIsland] = _met(now, others, Vector3.ZERO)
	var fresh: Array[LabIsland] = others.filter(func(land: LabIsland) -> bool: return not already.has(land))
	return _aside(bodies, fresh)


func _in_shot(shot: Dictionary, prop_id: String) -> bool:
	for id: String in shot["islands"]:
		if (shot["islands"][id]["props"] as Dictionary).has(prop_id):
			return true
	return false


func _is_first(prop_id: String) -> bool:
	for origin: String in _world.relics.slots:
		if _world.relics.slots[origin]["s0"] == prop_id:
			return true
	return false


func _fitted(shape: LabVolume, like: LabVolume) -> LabVolume:
	if shape.size == like.size and shape.origin.is_equal_approx(like.origin):
		return shape
	var made: LabVolume = LabVolume.blank(like.size, like.origin)
	made.paste_box(shape.copy_box(Vector3i.ZERO, shape.size - Vector3i.ONE))
	return made


func restore(title: String, with_place: bool = false, noted: bool = true, expected: Dictionary = {}) -> Dictionary:
	var plan: Dictionary = preview(title, with_place)
	if plan["refuse"] != "":
		return plan
	if not expected.is_empty() and plan != expected:
		return {"refuse": "還原範圍有變化，請重新預覽"}
	var from: int = Time.get_ticks_usec()
	var shot: Dictionary = snapshots[title]
	var scope: Dictionary = {}
	for id: String in shot["islands"].keys() + plan["absorb"]:
		scope[id] = true
	var before: Dictionary = _memento(scope)
	for id: String in plan["absorb"]:
		_world.absorb(_world.island(id), _keeper(id, shot))
	var aboard: Array[Dictionary] = _hold_riders(scope)
	for id: String in plan["revive"]:
		var saved: Dictionary = shot["islands"][id]
		var made := LabIsland.new()
		made.import_state(saved)
		var root: LabIsland = _world.island(shot["root"])
		if not with_place and root != null:
			made.place = root.place.duplicate()
			made.yaw = root.yaw
		for prop_id: String in made.props.keys():
			made.remove_prop(prop_id)
		_world.dormant.erase(id)
		_world._admit(made)
		made.attach_water(LabWater.new())
	for id: String in shot["islands"]:
		var land: LabIsland = _world.island(id)
		var saved: Dictionary = shot["islands"][id]
		_shape(land, LabVolume.from_state(saved["terrain"]))
		land.measure()
		if with_place:
			land.place = LabSpace.moved(PackedFloat64Array(saved["place"]), plan["aside"])
			land.yaw = saved["yaw"]
			land.drift = Vector3.ZERO
			land.spin = 0.0
		elif plan["aside"] != Vector3.ZERO:
			land.place = LabSpace.moved(land.place, plan["aside"])
		for prop_id: String in saved["props"]:
			if not (plan["props_back"] as Array).has(prop_id):
				continue
			_world.relics.drop(prop_id)
			land.add_prop(prop_id, LabIsland.unpack_prop(saved["props"][prop_id]))
	var moved: Array[String] = []
	var stored: Array[String] = []
	for prop_id: String in plan["props_new"]:
		var where: String = _world.where_is(prop_id)
		if not _world.islands.has(where):
			continue
		var land: LabIsland = _world.island(where)
		var thing: Dictionary = land.props[prop_id]
		if land.prop_supported(thing) and not _crowded(land, prop_id, thing["at"]):
			continue
		var spot: Vector3 = _open_spot(land, prop_id, thing)
		var taken: Dictionary = land.remove_prop(prop_id)
		if spot.is_finite():
			taken["at"] = spot
			land.add_prop(prop_id, taken)
			moved.append(prop_id)
		else:
			_world.vault[prop_id] = taken
			stored.append(prop_id)
	if with_place:
		if scope.has(_world.helm.home):
			_world.helm.cancel()
		_world.links.restore_scope(shot["links"], scope)
	_world.links.regroup()
	for id: String in shot["islands"]:
		_world.island(id).settle_transform(_world.space)
	if not with_place and plan["aside"] != Vector3.ZERO:
		_world.links.refit(scope)
	for rider: Dictionary in aboard:
		if _world.islands.has(rider["island"]):
			_world.island(rider["island"]).finish_now()
	_seat_riders(aboard)
	for id: String in shot["islands"]:
		_free_riders(_world.island(id))
	for id: String in shot["islands"]:
		_world.settle.settle(_world.island(id))
	plan["moved"] = moved
	plan["vault"] = stored
	if noted:
		record({"kind": "restore", "name": title, "with_place": with_place, "root": shot["root"], "scope": scope, "before": before})
	last_ms = (Time.get_ticks_usec() - from) / 1000.0
	return plan


func _keeper(id: String, shot: Dictionary) -> LabIsland:
	var line: Array[String] = _world.island(id).lineage
	for i: int in range(line.size() - 1, -1, -1):
		if shot["islands"].has(line[i]) and _world.islands.has(line[i]):
			return _world.island(line[i])
	return _world.island(shot["root"])


func _crowded(land: LabIsland, prop_id: String, at: Vector3) -> bool:
	var mine: Vector3 = land.props[prop_id].get("size", Vector3.ONE)
	for other: String in land.props:
		if other == prop_id:
			continue
		var theirs: Vector3 = land.props[other].get("size", Vector3.ONE)
		var off: Vector3 = (land.props[other]["at"] as Vector3) - at
		if absf(off.x) < (mine.x + theirs.x) * 0.5 and absf(off.z) < (mine.z + theirs.z) * 0.5 and absf(off.y) < maxf(mine.y, theirs.y):
			return true
	return false


func _open_spot(land: LabIsland, prop_id: String, thing: Dictionary) -> Vector3:
	var at: Vector3 = thing["at"]
	for i: int in 90:
		var out: float = sqrt(i) * 1.3
		var spot: Vector3 = at + Vector3(cos(i * 2.399), 0.0, sin(i * 2.399)) * out
		var top: float = land.volume.top_at(spot)
		if is_nan(top):
			continue
		spot.y = top
		if land.volume.density(spot + Vector3.UP * 0.8) < LabVolume.SOLID and not _crowded(land, prop_id, spot):
			return spot
	return Vector3.INF


func _memento(scope: Dictionary) -> Dictionary:
	var lands: Array = []
	for id: String in scope:
		if _world.islands.has(id):
			lands.append(_world.island(id).export_state())
	return {"lands": lands, "bag": _world.bag.duplicate(true), "vault": _world.vault.duplicate(true), "dormant": _world.dormant.duplicate(true), "links": _world.links.export_state(), "sky": _world.sky_water, "relics": _world.relics.export_state()}


func _hold_riders(scope: Dictionary) -> Array[Dictionary]:
	var aboard: Array[Dictionary] = []
	for rider: Dictionary in _world.riders:
		var node: Node3D = rider["node"]
		if not scope.has(rider["island"]) or not _world.islands.has(rider["island"]) or (node is Player and (node as Player).is_flying()):
			continue
		_world._remember(rider)
		aboard.append(rider)
	return aboard


func _seat_riders(aboard: Array[Dictionary]) -> void:
	for rider: Dictionary in aboard:
		_world._carry(rider)
		(rider["node"] as Node3D).reset_physics_interpolation()


func _outsiders(inside: Array, saved_links: Dictionary) -> Array[LabIsland]:
	var others: Array[LabIsland] = []
	for id: String in _world.islands:
		if inside.has(id):
			continue
		var fused: bool = false
		for link: Dictionary in saved_links.values():
			if link["kind"] == LabLinks.FUSED and (link["a"] == id or link["b"] == id):
				fused = true
		if not fused:
			others.append(_world.island(id))
	return others


func _aside(bodies: Array[Dictionary], others: Array[LabIsland]) -> Dictionary:
	var first: Array[LabIsland] = _met(bodies, others, Vector3.ZERO)
	if first.is_empty():
		return {}
	var names: Array[String] = []
	var away := Vector3.ZERO
	for land: LabIsland in first:
		names.append(land.id)
		for body: Dictionary in bodies:
			away += LabSpace.between(land.place, body["place"])
	away.y = 0.0
	away = away.normalized() if away.length() > 0.5 else Vector3.LEFT
	for i: int in range(1, ASIDE_MOST + 1):
		for way: Vector3 in [away, Vector3.UP]:
			if _met(bodies, others, way * ASIDE_STEP * i).is_empty() and _met(bodies, others, way * ASIDE_STEP * (i + 1)).is_empty():
				return {"blocked_by": names, "aside": way * ASIDE_STEP * (i + 1)}
	return {"blocked_by": names, "refuse": "原位附近沒有空位，請先移開其他島"}


func _met(bodies: Array[Dictionary], others: Array[LabIsland], by: Vector3) -> Array[LabIsland]:
	var met: Array[LabIsland] = []
	for land: LabIsland in others:
		for body: Dictionary in bodies:
			var shape: LabVolume = body["volume"]
			var at := Transform3D(Basis(Vector3.UP, body["yaw"]), _world.space.to_scene(body["place"]) + by)
			if (at * (shape.origin + Vector3(shape.size) * 0.5)).distance_to(land.to_scene(land.middle)) > Vector3(shape.size).length() * 0.5 + land.reach + 1.0:
				continue
			if LabImpact.overlap(shape, at, land.volume, land.transform).is_finite():
				met.append(land)
				break
	return met


func _swap(scope: Dictionary, before: Dictionary, stay: String = "") -> String:
	aside = Vector3.ZERO
	var way: Dictionary = _clear_of(_bodies_before(before["lands"], stay), _outsiders(scope.keys(), before["links"]["links"]), _bodies_now(scope.keys()))
	if way.has("refuse"):
		return way["refuse"]
	aside = way.get("aside", Vector3.ZERO)
	var water: int = _world.water_total()
	var aboard: Array[Dictionary] = _hold_riders(scope)
	var here: LabIsland = _world.island(stay)
	var anchor: PackedFloat64Array = here.place.duplicate() if here != null else PackedFloat64Array()
	var heading: float = here.yaw if here != null else 0.0
	var drift: Vector3 = here.drift if here != null else Vector3.ZERO
	var spin: float = here.spin if here != null else 0.0
	var old_place := PackedFloat64Array()
	for id: String in scope:
		if _world.islands.has(id):
			var old: LabIsland = _world.island(id)
			_world.islands.erase(id)
			old.finish_jobs()
			old.free()
	for saved: Dictionary in before["lands"]:
		var made := LabIsland.new()
		made.import_state(saved)
		_world._admit(made)
		if made.id == stay and not anchor.is_empty():
			heading -= made.yaw
			old_place = made.place.duplicate()
		if saved["water"] != null:
			made.attach_water(LabWater.new())
			made.water.import_state(saved["water"])
	_world.bag = (before["bag"] as Dictionary).duplicate(true)
	_world.vault = (before["vault"] as Dictionary).duplicate(true)
	_world.dormant = (before["dormant"] as Dictionary).duplicate(true)
	_world.sky_water += water - _world.water_total()
	if not old_place.is_empty():
		for saved: Dictionary in before["lands"]:
			var land: LabIsland = _world.island(saved["id"])
			land.place = LabSpace.moved(anchor, LabSpace.between(old_place, land.place).rotated(Vector3.UP, heading))
			land.yaw = wrapf(land.yaw + heading, -PI, PI)
			land.drift = drift
			land.spin = spin
			land.settle_transform(_world.space)
	if aside != Vector3.ZERO:
		for saved: Dictionary in before["lands"]:
			var land: LabIsland = _world.island(saved["id"])
			land.place = LabSpace.moved(land.place, aside)
			land.settle_transform(_world.space)
	_world.links.restore_scope(before["links"]["links"], scope)
	_world.relics.import_state(before["relics"])
	for rider: Dictionary in aboard:
		if _world.islands.has(rider["island"]):
			_world.island(rider["island"]).finish_now()
	_seat_riders(aboard)
	for id: String in scope:
		if _world.islands.has(id):
			_free_riders(_world.island(id))
	_world.settle.settle_all()
	return ""


func _bodies_before(lands: Array, stay: String) -> Array[Dictionary]:
	var here: LabIsland = _world.island(stay)
	var root := PackedFloat64Array()
	var heading: float = 0.0
	for saved: Dictionary in lands:
		if here != null and saved["id"] == stay:
			root = PackedFloat64Array(saved["place"])
			heading = here.yaw - float(saved["yaw"])
	var bodies: Array[Dictionary] = []
	for saved: Dictionary in lands:
		var at := PackedFloat64Array(saved["place"])
		if not root.is_empty():
			at = LabSpace.moved(here.place, LabSpace.between(root, at).rotated(Vector3.UP, heading))
		bodies.append({"volume": LabVolume.from_state(saved["terrain"]), "place": at, "yaw": float(saved["yaw"]) + heading})
	return bodies


func export_state() -> Dictionary:
	return snapshots.duplicate(true)


func import_state(state: Dictionary) -> void:
	snapshots = state.duplicate(true)
	undo_list.clear()
	redo_list.clear()
