class_name BuildSystem
extends Node3D

signal changed
signal laid
signal preview_changed
signal placed_piece
signal removed_piece
signal undone
signal rotation_blocked(message: String)
signal aim_missed
signal noticed(message: String)
signal landed(group: int)
signal cut_done(kind: String, removed: int)
signal cut_started(at: Vector3)

const FEET_REACH: float = 12.0
const ROUGH_TEXT: String = "這裡有石頭或樹，換個平一點的地方"
const WORLD_LAYER: int = 1
const PIECE_LAYER: int = 4
const CELL: float = 2.0
const HISTORY_LIMIT: int = 30
const PIECE_REACH: float = 3.5
const TEMPLATE_REACH: float = 6.5
const AIR_REACH: float = 30.0
const PLAYER_RADIUS: float = 0.38
const PLAYER_HEIGHT: float = 1.7
const LIFT_STEP: float = 0.5
const LIFT_LIMIT: int = 12
const ALIGN_REACH: float = 2.3
const ALIGN_HEIGHT: float = 0.6
const GHOST_RESPONSE: float = 18.0
const BATCH_CELL: float = 24.0
const BLOCKS: Array[String] = ["block", "log", "gem"]
const TIER: float = 0.5
const SINK: float = 0.08
const POKE: float = 0.05
const INDOOR: float = 1.6
const ROUGH_MS: int = 250
const TOUCH: float = 0.06
const VOID_LIMIT: int = 128
const SOIL_REACH: float = 1.6
const NEAR_CELL: float = 4.0
const FALL_SPEED: float = 0.8
const FALL_LIMIT: float = 20.0
const FALL_DELAY: float = 0.4
const BESIDE_DROP: float = 2.5
const FAR: float = 1.0e6
const GROUND_BAND: float = 3.0
const KNOWN: Array[String] = ["id", "x", "y", "z", "turn", "group", "mats", "adrift"]

var player: Player
var active: bool = false
var current: String = ""
var turn: int = 0
var valid: bool = false
var aligned: bool = false
var selected_group: int = 0
var selected_piece: Dictionary = {}
var gluing: bool = false
var inventory: Inventory
var plans := BuildPlans.new()
var cutter := BuildCutter.new()

var _materials: SoftMaterials
var _meshes: Dictionary = {}
var _shapes: Dictionary = {}
var _entries: Array[Dictionary] = []
var _history: Array[Array] = []
var _next_group: int = 1
var _ghost: Node3D
var _ghost_parts: Array[Dictionary] = []
var _anchor: Vector3 = Vector3.ZERO
var _fixed: bool = false
var _fixed_point: Vector3 = Vector3.ZERO
var _moving: Array = []
var _moving_slots: Array[int] = []
var _pivot: Vector3 = Vector3.INF
var _pivot_spots: Array = []
var _moving_group: int = 0
var _moving_boxes: Array[AABB] = []
var _strange: Array = []
var _falls: Array[Dictionary] = []
var _lost: Array[AABB] = []
var _voids: Array[AABB] = []
var pits: DigPits
var _on_piece: bool = false
var _rough_key: Array = []
var _rough_at: int = 0
var _rough_found: bool = false
var _reason: String = ""
var _ghost_good := ShaderMaterial.new()
var _ghost_bad := ShaderMaterial.new()
var _guide := preload("res://scripts/gameplay/build_guide.gd").new()
var _highlight := StandardMaterial3D.new()
var _shown_material: Material
var _batches: Dictionary = {}
var _footings: Dictionary[String, MultiMeshInstance3D] = {}
var _soles: Dictionary[String, AABB] = {}
var _dirty: Dictionary = {}


func _ready() -> void:
	_materials = SoftMaterials.new(false, 1.2)
	_prepare(_ghost_good, Color("80d7be"), Color("ffe7ab"))
	_prepare(_ghost_bad, Color("ef8567"), Color("ffc2a9"))
	_highlight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_highlight.albedo_color = Color(1.0, 0.9, 0.62, 0.32)
	_highlight.grow = true
	_highlight.grow_amount = 0.008
	_ghost = Node3D.new()
	_ghost.name = "Ghost"
	_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_ghost)
	add_child(_guide)
	add_child(plans)
	cutter.build = self
	cutter.name = "Cutter"
	add_child(cutter)
	cutter.changed.connect(preview_changed.emit)
	plans.changed.connect(preview_changed.emit)


func _prepare(material: ShaderMaterial, tint: Color, rim: Color) -> void:
	material.shader = preload("res://shaders/build_preview.gdshader")
	material.set_shader_parameter("grain", preload("res://assets/textures/soft_grain.png"))
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("rim", rim)


func _process(delta: float) -> void:
	if active and current != "":
		var shown: Vector3 = _ghost.position
		var fresh: bool = _ghost.get_child_count() == 0
		_update_ghost()
		if not _fixed and not fresh and shown.distance_to(_anchor) < CELL * 3.0:
			_ghost.position = shown.lerp(_anchor, 1.0 - exp(-GHOST_RESPONSE * delta))


func focus_point() -> Vector3:
	if current != "":
		return _anchor
	if selected_group != 0:
		var members: Array[Dictionary] = _group(selected_group)
		if not members.is_empty():
			return _group_origin(members)
	return Vector3.INF


func _align_height(at: Vector3, height: float, kind: String) -> float:
	aligned = false
	if kind in ["free", "template", "pile"]:
		return height
	if kind in BLOCKS:
		return _align_tier(at, height)
	var best: float = ALIGN_HEIGHT
	var result: float = height
	for entry: Dictionary in _entries:
		if BuildCatalog.snap_kind(entry["id"]) != kind:
			continue
		var other: Vector3 = entry["position"]
		if Vector2(other.x - at.x, other.z - at.z).length() > ALIGN_REACH:
			continue
		var gap: float = absf(other.y - height)
		if gap <= best:
			best = gap
			result = other.y
			aligned = true
	return result


func _align_tier(at: Vector3, height: float) -> float:
	if _on_piece:
		return height
	var near: float = 1.5
	var result: float = height
	for entry: Dictionary in _entries:
		var other: Vector3 = entry["position"]
		var gap: float = Vector2(other.x - at.x, other.z - at.z).length()
		if gap < near and absf(other.y - height) < 2.0 and BuildCatalog.snap_kind(entry["id"]) in BLOCKS:
			near = gap
			result = other.y + floorf((height - other.y) / TIER + 0.35) * TIER
			aligned = true
	return result


func set_active(value: bool) -> void:
	if active == value:
		return
	if not value:
		cancel()
		select_group(0)
	active = value
	preview_changed.emit()


func can_cut() -> bool:
	return not _cut_target().is_empty()


func _cut_target() -> Dictionary:
	if selected_group == 0 or current != "":
		return {}
	var members: Array[Dictionary] = _group(selected_group)
	if members.size() != 1 or not BuildCatalog.is_raw(members[0]["id"]) or (members[0]["mats"] as Array).is_empty():
		return {}
	return members[0] if BuildCutter.limit(members[0]) > 0 else {}


func cut_material() -> Material:
	return _ghost_bad


func start_cut() -> bool:
	if _still_falling([selected_group]):
		return false
	gluing = false
	var ready: bool = cutter.start(_cut_target())
	if not ready:
		noticed.emit("先選一塊原料")
	else:
		cut_started.emit((cutter.entry["box"] as AABB).get_center())
	preview_changed.emit()
	return ready


func confirm_cut() -> bool:
	var entry: Dictionary = cutter.entry
	var next: Array = cutter.plan()
	if entry.is_empty() or next.is_empty() or not _entries.has(entry):
		return false
	var id: String = entry["id"]
	var kind: String = BuildCatalog.PIECES[id]["raw"]
	var left: int = BuildCut.shares(id, next)
	var group: int = entry["group"]
	var boxes: Array[AABB] = _boxes([entry])
	var mats: Array = (entry["mats"] as Array).duplicate(true)
	select_group(0)
	_push_history()
	if mats.size() == 1:
		var batch: Dictionary = Inventory.split_row(mats[0])
		mats = batch["pieces"]
		_history[-1][1] = [{"cut": batch}]
	var spare: Array = mats.slice(left)
	var extra: Dictionary = (entry["extra"] as Dictionary).duplicate(true)
	extra["cut"] = next
	_drop(entry)
	_add_entry(id, entry["position"], entry["turn"], group, mats.slice(0, left), extra)
	if inventory != null:
		inventory.put(spare)
	_check_support(boxes)
	select_group(group)
	cut_done.emit(kind, spare.size())
	changed.emit()
	return true


func _rejoin(step: Array) -> bool:
	for made: Dictionary in (step[1] as Array).filter(func(row: Dictionary) -> bool: return row.has("cut")):
		var batch: Dictionary = made["cut"]
		var holder: Dictionary = {}
		var held: Dictionary = {}
		for entry: Dictionary in _entries:
			for mat: Dictionary in entry["mats"]:
				if mat["id"] in batch["to"]:
					if not holder.is_empty() and not is_same(holder, entry):
						return false
					holder = entry
					held[mat["id"]] = true
		for id: String in batch["to"]:
			if not held.has(id) and (inventory == null or not inventory.has(id)):
				return false
		if holder.is_empty():
			if inventory != null:
				inventory.revert(batch)
			continue
		for id: String in batch["to"]:
			if not held.has(id):
				inventory.take_id(id)
		if inventory != null:
			inventory.put((holder["mats"] as Array).filter(func(mat: Dictionary) -> bool: return not held.has(mat["id"])))
		holder["mats"] = [batch["from"]]
	return true


func begin(id: String) -> void:
	cancel()
	select_group(0)
	if id == "":
		return
	var list: Array[Dictionary] = plans.parts(id) if id.begins_with(BuildPlans.PREFIX) else BuildCatalog.parts(id)
	if list.is_empty():
		return
	current = id
	_fixed = false
	_ghost_parts = list
	_build_ghost()
	preview_changed.emit()


func rotate_step() -> void:
	if current != "":
		turn = (turn + 1) % 4
		_update_ghost()
		return
	if selected_group == 0:
		return
	var members: Array[Dictionary] = _group(selected_group)
	if members.is_empty() or _held_fast():
		return
	var center: Vector3 = _pivot if _spots(members) == _pivot_spots else _group_origin(members)
	var parts: Array[Dictionary] = _parts_from(members, center)
	var reason := _obstruction(parts, center, 1, selected_group)
	if reason == "" and _roofed(parts):
		var before: Dictionary = _piercings(parts, center, 0)
		for key: String in _piercings(parts, center, 1):
			if not before.has(key):
				reason = ROUGH_TEXT
	if reason == "" and _in_soil(members, center):
		reason = "這裡轉不開，先移到寬一點的地方"
	if reason != "":
		rotation_blocked.emit(reason)
		return
	var old_boxes: Array[AABB] = _boxes(members)
	_push_history()
	for entry: Dictionary in members:
		var offset: Vector3 = (entry["position"] as Vector3) - center
		entry["position"] = center + offset.rotated(Vector3.UP, PI * 0.5)
		entry["turn"] = (int(entry["turn"]) + 1) % 4
		_apply_transform(entry)
	_pivot = center
	_pivot_spots = _spots(members)
	cutter._refresh()
	_check_support(old_boxes + _boxes(members))
	changed.emit()


func _roofed(parts: Array[Dictionary]) -> bool:
	return parts.any(func(part: Dictionary) -> bool: return BuildCatalog.snap_kind(part["id"]) == "roof")


func _in_soil(members: Array[Dictionary], center: Vector3) -> bool:
	var skip: Array[RID] = _ground_query().exclude
	var spin := Transform3D(Basis(Vector3.UP, PI * 0.5), center) * Transform3D(Basis.IDENTITY, -center)
	for entry: Dictionary in members:
		var box: AABB = spin * (entry["box"] as AABB)
		var top := Vector3(box.get_center().x, box.end.y + 0.02, box.get_center().z)
		var query := PhysicsRayQueryParameters3D.create(top + Vector3.UP * SOIL_REACH, top, WORLD_LAYER, skip)
		query.hit_back_faces = false
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.2:
			return true
	return false


func _spots(members: Array[Dictionary]) -> Array:
	return members.map(func(entry: Dictionary) -> Array: return [entry["group"], entry["position"], entry["turn"]])


func _parts_from(members: Array[Dictionary], center: Vector3) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Dictionary in members:
		var offset: Vector3 = (entry["position"] as Vector3) - center
		var item: Dictionary = BuildCatalog.part(entry["id"], offset.x, offset.y, offset.z, entry["turn"])
		item["mats"] = entry["mats"]
		item["extra"] = entry["extra"]
		list.append(item)
	return list


func aim_at(screen_point: Vector2) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var origin: Vector3 = camera.project_ray_origin(screen_point)
	var end: Vector3 = origin + camera.project_ray_normal(screen_point) * 80.0
	var mask: int = PIECE_LAYER if current == "" else WORLD_LAYER
	var hit: Dictionary = _ray(origin, end, mask)
	if current == "":
		_tap_piece(hit.get("collider"))
		return
	if hit.is_empty():
		aim_missed.emit()
		return
	_fixed = true
	_fixed_point = hit["position"]
	if _ghost_kind() in BLOCKS:
		_fixed_point += (hit["normal"] as Vector3) * 0.05
	_update_ghost()


func _tap_piece(body: Object) -> void:
	var entry: Dictionary = {}
	for row: Dictionary in _entries:
		if row["node"] == body:
			entry = row
			break
	var group: int = int(entry.get("group", 0))
	if gluing:
		if group == 0:
			gluing = false
			preview_changed.emit()
		elif group != selected_group:
			glue_with(group)
		return
	if group == 0 or group != selected_group or _group(group).size() < 2:
		select_group(group)
		return
	var again: bool = not selected_piece.is_empty() and selected_piece["node"] == body
	select_group(group)
	if not again:
		_tint(group, null)
		selected_piece = entry
		_tint_entry(entry, _highlight)
		preview_changed.emit()


func start_glue() -> void:
	if selected_group == 0:
		return
	if gluing:
		gluing = false
	else:
		select_group(selected_group)
		gluing = true
		noticed.emit("點旁邊要黏上的東西")
	preview_changed.emit()


func glue_with(group: int) -> bool:
	if selected_group == 0 or group == selected_group or _still_falling([group, selected_group]):
		return false
	var others: Array[Dictionary] = _group(group)
	var boxes: Array[AABB] = _boxes(_group(selected_group))
	if others.is_empty() or not _touching(boxes).has(group):
		noticed.emit("要靠在一起才黏得住")
		return false
	_push_history()
	for entry: Dictionary in others:
		_regroup(entry, selected_group)
	_tint(selected_group, _highlight)
	changed.emit()
	preview_changed.emit()
	return true


func split_selected() -> void:
	var members: Array[Dictionary] = _group(selected_group)
	if selected_group == 0 or members.size() < 2 or _still_falling([selected_group]):
		return
	_push_history()
	var kept: Dictionary = selected_piece
	select_group(0)
	if kept.is_empty():
		for i: int in range(1, members.size()):
			_regroup(members[i], _next_group)
			_next_group += 1
	else:
		_regroup(kept, _next_group)
		_next_group += 1
		select_group(int(kept["group"]))
	_check_support(_boxes(members))
	changed.emit()
	preview_changed.emit()


func save_plan() -> String:
	var members: Array[Dictionary] = _group(selected_group)
	if selected_group == 0 or members.is_empty():
		return ""
	var had: int = plans.ids().size()
	var id: String = plans.store(_parts_from(members, _group_origin(members)))
	if id == "":
		noticed.emit("藍圖夾滿了，先刪掉一張")
	elif plans.ids().size() > had:
		changed.emit()
	return id


func erase_plan(id: String) -> void:
	if current == id:
		cancel()
	if plans.erase(id):
		changed.emit()


func selected_size() -> int:
	return _group(selected_group).size() if selected_group != 0 else 0


func _regroup(entry: Dictionary, group: int) -> void:
	entry["group"] = group
	(entry["node"] as Node).set_meta("group", group)


func _still_falling(groups: Array) -> bool:
	for fall: Dictionary in _falls:
		for group: int in groups:
			if (fall["groups"] as Array).has(group):
				noticed.emit("等它停下來再動手")
				return true
	return false


func _held_fast() -> bool:
	if selected_piece.is_empty():
		return false
	noticed.emit("這一件還黏著，先拆開")
	return true


func placement_hint() -> String:
	if _reason != "":
		return _reason
	var lack: String = shortage_text()
	return lack if lack != "" else "這裡放不下，換個位置看看"


func needs() -> Dictionary:
	return {} if current == "" or not _moving.is_empty() or inventory == null else BuildCatalog.total_cost(_ghost_parts)


func shortage() -> Dictionary:
	return _budget()["short"]


func shortage_text() -> String:
	var lack: Dictionary = shortage()
	var words: PackedStringArray = []
	for kind: String in lack:
		words.append("%s×%d" % [ItemCatalog.label(kind), lack[kind]])
	return "還缺" + "、".join(words) if not words.is_empty() else ""


func _budget() -> Dictionary:
	var need: Dictionary = needs()
	var lack: Dictionary = {}
	var turns: Dictionary = {}
	for kind: String in need:
		var short: int = int(need[kind]) - inventory.supply(kind)
		for source: String in ItemCatalog.AUTO_SOURCES.get(kind, []):
			if short <= 0:
				break
			var each: int = ItemCatalog.CONVERT[source][1]
			var used: int = mini(ceili(float(short) / each), maxi(inventory.supply(source) - int(need.get(source, 0)), 0))
			if used > 0:
				turns[source] = used
				short -= used * each
		if short > 0:
			lack[kind] = short
	return {"need": need, "short": lack, "convert": turns}


func _spend(budget: Dictionary) -> Array:
	var made: Array = []
	for source: String in budget["convert"]:
		for i: int in int(budget["convert"][source]):
			if inventory.count(source) < 1:
				var mended: Dictionary = inventory.mend(source)
				if not mended.is_empty():
					made.append(mended)
			made.append(inventory.convert(source))
	var stock: Dictionary = {}
	for kind: String in budget["need"]:
		while inventory.count(kind) < int(budget["need"][kind]):
			var batch: Dictionary = inventory.mend(kind)
			if batch.is_empty():
				break
			made.append(batch)
		stock[kind] = inventory.take_many(kind, budget["need"][kind])
	for item: Dictionary in _ghost_parts:
		var mats: Array = []
		var cost: Dictionary = BuildCatalog.cost(item["id"]) if inventory != null else {}
		for kind: String in cost:
			for i: int in int(cost[kind]):
				mats.append((stock[kind] as Array).pop_back())
		var cuts: Variant = (item.get("extra", {}) as Dictionary).get("cut", [])
		if cuts is Array and not cuts.is_empty() and mats.size() == 1:
			var batch: Dictionary = Inventory.split_row(mats[0])
			var left: int = BuildCut.shares(item["id"], cuts)
			mats = (batch["pieces"] as Array).slice(0, left)
			inventory.put((batch["pieces"] as Array).slice(left))
			made.append({"from": batch["from"], "to": batch["to"]})
		item["mats"] = mats
	return made


func confirm() -> bool:
	if current == "" or not valid:
		return false
	# 地形可能剛好在兩幀間更新。只提交畫面上已預覽過的落點。
	var shown := _anchor
	_rough_key = []
	_update_ghost()
	if not valid:
		return false
	if not shown.is_equal_approx(_anchor):
		_reason = "落點變了，再確認一次"
		return false
	var budget: Dictionary = _budget()
	if not (budget["short"] as Dictionary).is_empty():
		return false
	valid = false
	var group: int = _moving_group
	var made: Array = []
	_push_history()
	if _moving.is_empty():
		group = _next_group
		_next_group += 1
		if inventory != null:
			inventory.begin_batch()
		made = _spend(budget)
		_history[-1][1] = made
	for item: Dictionary in _ghost_parts:
		var offset: Vector3 = (item["offset"] as Vector3).rotated(Vector3.UP, turn * PI * 0.5)
		_add_entry(item["id"], _anchor + offset, (int(item["turn"]) + turn) % 4, group, item.get("mats", []), item.get("extra", {}))
	if _moving.is_empty() and inventory != null:
		inventory.end_batch()
	var laid_boxes: Array[AABB] = _boxes(_group(group))
	if _ghost_kind() == "pile" or _touching(laid_boxes).any(_is_falling):
		_check_support(laid_boxes)
	_fixed = _fixed and _ghost_kind() in BLOCKS and _moving.is_empty()
	if not _moving.is_empty():
		_moving = []
		_moving_group = 0
		_check_support(_moving_boxes)
		current = ""
		_clear_ghost()
		select_group(group)
	placed_piece.emit()
	changed.emit()
	preview_changed.emit()
	return true


func cancel() -> void:
	if not _moving.is_empty():
		_restore(export_state())
		_lost.append_array(_voids)
		_moving = []
		_moving_group = 0
	current = ""
	turn = 0
	_fixed = false
	_clear_ghost()
	preview_changed.emit()


func remove_selected() -> void:
	if selected_group == 0 or _held_fast():
		return
	_push_history()
	var members: Array[Dictionary] = _group(selected_group)
	var boxes: Array[AABB] = _boxes(members)
	var mats: Array = []
	var free: bool = false
	select_group(0)
	for entry: Dictionary in members:
		mats.append_array(entry["mats"])
		free = free or (entry["mats"] as Array).is_empty()
		_drop(entry)
	if inventory != null:
		inventory.put(mats)
		if free:
			noticed.emit("早先免費蓋的部分沒有材料可退")
	_check_support(boxes)
	removed_piece.emit()
	changed.emit()
	preview_changed.emit()


func move_selected() -> void:
	if selected_group == 0 or _held_fast():
		return
	var members: Array[Dictionary] = _group(selected_group)
	if members.is_empty():
		return
	gluing = false
	cutter.stop()
	_moving_boxes = _boxes(members)
	# 搬移中的快照也是背景存檔的唯一來源，落位成功才占一筆復原紀錄。
	var rows: Array = export_state()
	_moving_slots.clear()
	for i: int in _entries.size():
		if _entries[i]["group"] == selected_group:
			_moving_slots.append(i)
	_moving = _moving_slots.map(func(i: int) -> Dictionary: return rows[i])
	_moving_group = selected_group
	_ghost_parts = _parts_from(members, _group_origin(members))
	for entry: Dictionary in members:
		_drop(entry)
	for fall: Dictionary in _falls:
		(fall["groups"] as Array).erase(selected_group)
	selected_group = 0
	selected_piece = {}
	current = "moving"
	turn = 0
	_fixed = false
	_build_ghost()
	preview_changed.emit()


func undo() -> void:
	if current != "":
		cancel()
		return
	if _history.is_empty():
		return
	var step: Array = _history[-1]
	if inventory != null:
		inventory.begin_batch()
	var target: Array = _settle(step[0]) if _rejoin(step) else []
	if target.is_empty() and not (step[0] as Array).is_empty():
		if inventory != null:
			inventory.end_batch()
		noticed.emit("材料已經用掉了，先補回來才能復原")
		return
	_history.pop_back()
	selected_group = 0
	selected_piece = {}
	gluing = false
	_restore(target)
	_lost.append_array(_voids)
	if inventory != null:
		var made: Array = step[1]
		for i: int in range(made.size() - 1, -1, -1):
			if not made[i].has("cut"):
				inventory.revert(made[i])
		inventory.end_batch()
	undone.emit()
	changed.emit()
	preview_changed.emit()


func _settle(state: Array) -> Array:
	var target: Array = state.duplicate(true)
	if inventory == null:
		return target
	var pool: Dictionary = {}
	for entry: Dictionary in _entries:
		for mat: Dictionary in entry["mats"]:
			pool[mat["id"]] = mat
	var wanted: Array[Array] = []
	var drawn: Dictionary = {}
	for row: Variant in target:
		if not _knows(row):
			continue
		var mats: Array = row.get("mats", [])
		for i: int in mats.size():
			var id: String = mats[i]["id"]
			if pool.has(id) and pool[id]["kind"] == mats[i]["kind"]:
				mats[i] = pool[id]
				pool.erase(id)
			elif inventory.has(id, mats[i]["kind"]) and not drawn.has(id):
				drawn[id] = true
			else:
				wanted.append([mats, i])
	for slot: Array in wanted:
		var kind: String = slot[0][slot[1]]["kind"]
		var found: String = ""
		for id: String in pool:
			if pool[id]["kind"] == kind:
				found = id
				break
		if found != "":
			slot[0][slot[1]] = pool[found]
			pool.erase(found)
			continue
		found = inventory.spare(kind, drawn)
		if found == "":
			return []
		drawn[found] = true
		slot[0][slot[1]] = {"id": found, "kind": kind}
	var rows: Dictionary = {}
	for id: String in drawn:
		rows[id] = inventory.take_id(id)
	for row: Variant in target:
		var mats: Array = row.get("mats", []) if _knows(row) else []
		for i: int in mats.size():
			if rows.has(mats[i]["id"]):
				mats[i] = rows[mats[i]["id"]]
	inventory.put(pool.values())
	return target


func ground_changed(at: Vector3, reach: float, band: float = GROUND_BAND) -> void:
	if _history.is_empty():
		return
	var standing: Dictionary = {}
	for entry: Dictionary in _entries:
		standing[[entry["form"], entry["position"], posmod(int(entry["turn"]), 4)]] = true
	var wide: float = reach
	for sole: AABB in _soles.values():
		wide = maxf(wide, reach + sole.position.abs().max(sole.end.abs()).length())
	for i: int in range(_history.size() - 1, -1, -1):
		for row: Variant in _history[i][0]:
			if not row is Dictionary or absf(row.get("x", INF) - at.x) > wide or absf(row.get("z", INF) - at.z) > wide or not _knows(row):
				continue
			var form: String = BuildCut.form(row["id"], row)
			var spot := Vector3(row["x"], row["y"], row["z"])
			var facing: int = posmod(int(row["turn"]), 4)
			if standing.has([form, spot, facing]):
				continue
			_load(form)
			var box: AABB = Transform3D(Basis(Vector3.UP, facing * PI * 0.5), spot) * _soles[form]
			var gap: Vector3 = at - at.clamp(box.position, box.end)
			if absf(gap.y) < band and Vector2(gap.x, gap.z).length() < reach:
				_history = _history.slice(i + 1)
				return


func can_undo() -> bool:
	return not _moving.is_empty() or not _history.is_empty()


func footprints(eye: Vector3, reach: float, limit: int) -> Array[Dictionary]:
	var spots: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		if spots.size() >= limit:
			break
		var id: String = entry["id"]
		if id.begins_with("roof") or (entry["position"] as Vector3).distance_squared_to(eye) > reach * reach:
			continue
		var sole: AABB = _soles[entry["form"]]
		var body: Transform3D = (entry["node"] as Node3D).transform
		var middle: Vector3 = sole.get_center()
		middle.y = sole.position.y
		if not entry.has("lean"):
			var ray := PhysicsRayQueryParameters3D.create(body * middle + Vector3.UP * 0.4, body * middle + Vector3.DOWN * 0.6, WORLD_LAYER)
			ray.exclude = [(entry["node"] as StaticBody3D).get_rid()]
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
			entry["lean"] = hit["normal"] if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.6 else Vector3.UP
		spots.append({"up": entry["lean"], "at": body * middle, "wide": Vector2(sole.size.x * 0.5 + 0.28, sole.size.z * 0.5 + 0.28), "turn": body.basis.get_euler().y})
	return spots


func boxes() -> Array[AABB]:
	var found: Array[AABB] = []
	for entry: Dictionary in _entries:
		if not (entry["id"] as String).begins_with("roof"):
			found.append(entry["box"])
	return found


func count() -> int:
	return _entries.size()


func select_group(group: int) -> void:
	cutter.stop()
	if selected_group != 0:
		_tint(selected_group, null)
	selected_group = group
	selected_piece = {}
	gluing = false
	if selected_group != 0:
		_tint(selected_group, _highlight)
	preview_changed.emit()


func export_state() -> Array:
	var state: Array = []
	var adrift: Dictionary = {}
	for fall: Dictionary in _falls:
		for group: int in fall["groups"]:
			adrift[group] = fall["fell"]
	for entry: Dictionary in _entries:
		var at: Vector3 = entry["position"]
		var row: Dictionary = {"id": entry["id"], "x": at.x, "y": at.y, "z": at.z, "turn": entry["turn"], "group": entry["group"]}
		row.merge((entry["extra"] as Dictionary).duplicate(true))
		if not (entry["mats"] as Array).is_empty():
			row["mats"] = (entry["mats"] as Array).duplicate(true)
		if adrift.has(entry["group"]):
			row["adrift"] = adrift[entry["group"]]
		state.append(row)
	for i: int in _moving.size():
		state.insert(mini(_moving_slots[i], state.size()), (_moving[i] as Dictionary).duplicate(true))
	state.append_array(_strange.duplicate(true))
	return state


func import_state(state: Array) -> void:
	_moving = []
	_moving_group = 0
	selected_group = 0
	selected_piece = {}
	gluing = false
	current = ""
	turn = 0
	_fixed = false
	_clear_ghost()
	_history.clear()
	_voids.clear()
	_restore(state)
	preview_changed.emit()


func _restore(state: Array) -> void:
	cutter.stop()
	for entry: Dictionary in _entries.duplicate():
		_drop(entry)
	_strange.clear()
	_falls.clear()
	var adrift: Dictionary = {}
	var rows: Array[Dictionary] = []
	for item: Variant in state:
		if not item is Dictionary:
			_strange.append(item)
			continue
		var row: Dictionary = _clean(item)
		if not row.is_empty():
			rows.append(row)
			_next_group = maxi(_next_group, int(row.get("group", 0)) + 1)
	for row: Dictionary in rows:
		if not _knows(row):
			_strange.append(row)
			continue
		var data: Dictionary = row
		var at := Vector3(float(data.get("x", 0.0)), float(data.get("y", 0.0)), float(data.get("z", 0.0)))
		var group: int = int(data.get("group", 0))
		if group <= 0:
			group = _next_group
			_next_group += 1
		var mats: Array = []
		for mat: Dictionary in data.get("mats", []):
			var kept: Dictionary = mat.duplicate(true)
			if not kept.has("category"):
				kept["category"] = ItemCatalog.category(kept["kind"])
			if not kept.get("meta") is Dictionary:
				kept["meta"] = {}
			mats.append(kept)
		var extra: Dictionary = data.duplicate(true)
		for key: String in KNOWN:
			extra.erase(key)
		_add_entry(str(data["id"]), at, int(data.get("turn", 0)), group, mats, extra)
		if data.has("adrift"):
			adrift[group] = float(data["adrift"])
	while not adrift.is_empty():
		var groups: Array[int] = _cluster(adrift.keys()[0], func(group: int) -> bool: return adrift.has(group))
		var fell: float = adrift[adrift.keys()[0]]
		for group: int in groups:
			adrift.erase(group)
		_falls.append({"groups": groups, "fell": fell, "wait": FALL_DELAY})
	_free_player.call_deferred()


static func _clean(item: Dictionary) -> Dictionary:
	if not item.get("id") is String or item["id"] == "":
		return {}
	var row: Dictionary = item.duplicate()
	for key: String in ["x", "y", "z", "turn", "group", "adrift"]:
		if row.has(key) and not absf(Garden.number(row[key], INF)) < FAR:
			if key in ["x", "y", "z"]:
				return {}
			row.erase(key)
	if row.has("mats"):
		row["mats"] = (row["mats"] as Array).filter(func(mat: Variant) -> bool: return mat is Dictionary and mat.get("id") is String and mat["id"] != "" and mat.get("kind") is String and mat["kind"] != "") if row["mats"] is Array else []
	return row


func _knows(row: Variant) -> bool:
	if not row is Dictionary:
		return false
	var id: String = str((row as Dictionary).get("id", ""))
	return BuildCatalog.PIECES.has(id) and BuildCatalog.available(id) and BuildCut.valid(id, row, (row as Dictionary).get("mats"))


func _free_player() -> void:
	if not is_inside_tree():
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	if player == null or _entries.is_empty():
		return
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = PIECE_LAYER
	for step: int in LIFT_LIMIT:
		var at: Vector3 = player.global_position + Vector3.UP * (step * LIFT_STEP)
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.9)
		if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			if step > 0:
				player.velocity = Vector3.ZERO
				player.global_position = at
				player.reset_physics_interpolation()
			return


func _push_history() -> void:
	_history.append([export_state(), []])
	if _history.size() > HISTORY_LIMIT:
		_history.pop_front()


func _load(id: String) -> Array:
	if not _meshes.has(id):
		var plain: String = BuildCut.base(id)
		var raw: bool = BuildCatalog.is_raw(plain)
		_meshes[id] = [BuildRaw.mesh(BuildCatalog.PIECES[id]["raw"]) if plain == id else BuildCut.mesh(id)] if raw else _materials.load_meshes(BuildCatalog.path(id), false)
		var shapes: Array = []
		var box := AABB()
		for mesh: ArrayMesh in _meshes[id]:
			box = mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(mesh.get_aabb())
			if raw:
				shapes.append(mesh.create_convex_shape())
				continue
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(mesh.get_faces())
			shapes.append(shape)
		_shapes[id] = shapes
		_soles[id] = box
	return _meshes[id]


func _add_entry(id: String, at: Vector3, piece_turn: int, group: int, mats: Array = [], extra: Dictionary = {}) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD_LAYER | PIECE_LAYER
	body.collision_mask = 0
	body.set_meta("group", group)
	body.set_meta("piece", id)
	body.add_to_group(&"build_piece")
	var form: String = BuildCut.form(id, extra)
	_load(form)
	for shape: Shape3D in _shapes[form]:
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
	body.transform = Transform3D(Basis(Vector3.UP, piece_turn * PI * 0.5), at)
	add_child(body)
	var entry: Dictionary = {"id": id, "form": form, "position": at, "turn": piece_turn, "group": group, "node": body, "batch": "", "mats": mats, "extra": extra}
	_entries.append(entry)
	_apply_transform(entry)


func _apply_transform(entry: Dictionary) -> void:
	var body: Node3D = entry["node"]
	body.transform = Transform3D(Basis(Vector3.UP, int(entry["turn"]) * PI * 0.5), entry["position"])
	entry["box"] = body.transform * _soles[entry["form"]]
	_mark(entry["batch"])
	entry.erase("lean")
	var at: Vector3 = entry["position"]
	entry["batch"] = "%s;%d;%d" % [entry["form"], floori(at.x / BATCH_CELL), floori(at.z / BATCH_CELL)]
	_mark(entry["batch"])


func _mark(batch: String) -> void:
	if batch == "":
		return
	if _dirty.is_empty():
		_flush.call_deferred()
	_dirty[batch] = true


func _flush() -> void:
	var places: Dictionary = {}
	for batch: String in _dirty:
		places[batch] = []
	for entry: Dictionary in _entries:
		if places.has(entry["batch"]):
			(places[entry["batch"]] as Array).append((entry["node"] as Node3D).transform)
	_dirty.clear()
	for batch: String in places:
		_fill(batch, places[batch])
		if batch.get_slice(";", 0) in ["floor_wood", "floor_stone"]:
			_fit_feet(batch, places[batch])
	laid.emit()


func refit_feet() -> void:
	var at: Vector3 = pits.settled_at
	for i: int in 2:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	var places: Dictionary = {}
	for entry: Dictionary in _entries:
		if entry["form"] in ["floor_wood", "floor_stone"] and (entry["position"] as Vector3).distance_to(at) < FEET_REACH:
			places[entry["batch"]] = []
	if places.is_empty():
		return
	for entry: Dictionary in _entries:
		if places.has(entry["batch"]):
			(places[entry["batch"]] as Array).append((entry["node"] as Node3D).transform)
	for batch: String in places:
		_fit_feet(batch, places[batch])


func _fit_feet(batch: String, places: Array) -> void:
	var feet: Array[Transform3D] = []
	var sole: AABB = _soles[batch.get_slice(";", 0)]
	for pose: Transform3D in places:
		for x: float in [-0.38, 0.38]:
			for z: float in [-0.38, 0.38]:
				var top := pose * Vector3(sole.size.x * x, sole.position.y, sole.size.z * z)
				var hit := _ray(top + Vector3.DOWN * 0.015, top + Vector3.DOWN * 1.35, WORLD_LAYER)
				if hit.is_empty() or (hit["collider"] as Node).has_meta("piece") or (hit["normal"] as Vector3).y < 0.52:
					continue
				var bottom: Vector3 = hit["position"]
				if top.y - bottom.y < 0.065:
					continue
				var size := Vector3(0.32, (top.y - bottom.y + 0.11) / BuildRaw.HEIGHT, 0.32)
				feet.append(Transform3D(Basis.from_scale(size), bottom + Vector3.DOWN * 0.08))
	if feet.is_empty():
		if _footings.has(batch):
			_footings[batch].queue_free()
			_footings.erase(batch)
		return
	if not _footings.has(batch):
		var view := MultiMeshInstance3D.new()
		view.multimesh = MultiMesh.new()
		view.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		view.multimesh.mesh = BuildRaw.mesh("stone")
		view.visibility_range_end = 80.0
		add_child(view)
		_footings[batch] = view
	var posts := _footings[batch].multimesh
	posts.instance_count = feet.size()
	for i: int in feet.size():
		posts.set_instance_transform(i, feet[i])


func _fill(batch: String, places: Array) -> void:
	if not _batches.has(batch):
		if places.is_empty():
			return
		var views: Array[MultiMeshInstance3D] = []
		for mesh: ArrayMesh in _load(batch.get_slice(";", 0)):
			var made := MultiMesh.new()
			made.transform_format = MultiMesh.TRANSFORM_3D
			made.mesh = mesh
			var view := MultiMeshInstance3D.new()
			view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			view.multimesh = made
			add_child(view)
			views.append(view)
		_batches[batch] = views
	if places.is_empty():
		for view: MultiMeshInstance3D in _batches[batch]:
			view.queue_free()
		_batches.erase(batch)
		return
	for view: MultiMeshInstance3D in _batches[batch]:
		view.multimesh.instance_count = places.size()
		for i: int in places.size():
			view.multimesh.set_instance_transform(i, places[i])


func _drop(entry: Dictionary) -> void:
	_mark(entry["batch"])
	var body: Node = entry["node"]
	remove_child(body)
	body.queue_free()
	_entries.erase(entry)


func _group(group: int) -> Array[Dictionary]:
	var members: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		if int(entry["group"]) == group:
			members.append(entry)
	return members


func _group_origin(members: Array[Dictionary]) -> Vector3:
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for entry: Dictionary in members:
		var at: Vector3 = entry["position"]
		low = low.min(at)
		high = high.max(at)
	if members.size() == 1:
		return members[0]["position"]
	var center: Vector3 = (low + high) * 0.5
	return Vector3(snappedf(center.x - 1.0, CELL) + 1.0, low.y, snappedf(center.z - 1.0, CELL) + 1.0)


func _tint(group: int, material: Material) -> void:
	for entry: Dictionary in _group(group):
		_tint_entry(entry, material)


func _tint_entry(entry: Dictionary, material: Material) -> void:
	var body: Node = entry["node"]
	for child: Node in body.get_children():
		if child is MeshInstance3D:
			body.remove_child(child)
			child.queue_free()
	if material == null:
		return
	for mesh: ArrayMesh in _load(entry["form"]):
		var view := MeshInstance3D.new()
		view.mesh = mesh
		view.material_override = material
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(view)


func _build_ghost() -> void:
	_clear_ghost()
	_shown_material = _ghost_good
	var bounds := AABB()
	var opening := Vector3.ZERO
	var front := Vector3.BACK
	var raised := false
	for item: Dictionary in _ghost_parts:
		var holder := Node3D.new()
		holder.transform = Transform3D(Basis(Vector3.UP, int(item["turn"]) * PI * 0.5), item["offset"])
		for mesh: ArrayMesh in _load(BuildCut.form(item["id"], item.get("extra", {}))):
			var view := MeshInstance3D.new()
			view.mesh = mesh
			view.material_override = _ghost_good
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(view)
		_ghost.add_child(holder)
		var kind := BuildCatalog.snap_kind(item["id"])
		if kind != "roof" or _ghost_parts.size() == 1:
			var box: AABB = holder.transform * _soles[BuildCut.form(item["id"], item.get("extra", {}))]
			bounds = box if bounds.size == Vector3.ZERO else bounds.merge(box)
		if item["id"] == "wall_door":
			front = -holder.basis.z
			opening = holder.position
		elif _ghost_parts.size() == 1:
			front = holder.basis.z
		raised = raised or kind == "floor"
	_guide.prepare(bounds, front, opening, raised)
	_update_ghost()


func _clear_ghost() -> void:
	_guide.hide()
	_reason = ""
	_ghost_parts = _ghost_parts if current != "" else ([] as Array[Dictionary])
	for child: Node in _ghost.get_children():
		_ghost.remove_child(child)
		child.queue_free()
	valid = false


func _update_ghost() -> void:
	if player == null or _ghost.get_child_count() == 0:
		return
	var single: bool = _ghost_parts.size() == 1
	var kind: String = _ghost_kind()
	var facing: int = (turn + int(_ghost_parts[0]["turn"])) % 4 if single else turn
	var forward := Vector3(0.0, 0.0, -1.0).rotated(Vector3.UP, player.camera_yaw)
	var reach: float = PIECE_REACH if single else TEMPLATE_REACH
	var aim: Vector3 = _fixed_point if _fixed else player.global_position + forward * reach
	var at: Vector3 = _snap(aim, kind, facing)
	var level: float = aim.y
	if not _fixed and player.is_flying():
		var below: Dictionary = _ray(at + Vector3.UP * 0.2, at + Vector3.DOWN * AIR_REACH, WORLD_LAYER)
		if not below.is_empty():
			level = (below["position"] as Vector3).y
	var found: float = _height(at, kind, facing, level)
	if not _fixed:
		found = _hover(at, kind, found)
	valid = found > -INF
	aligned = false
	if valid:
		at.y = _align_height(at, found, kind)
		_reason = _obstruction(_ghost_parts, at, turn)
		if _reason == "" and kind == "template" and _rough(at):
			_reason = ROUGH_TEXT
		valid = _reason == ""
	else:
		at.y = player.global_position.y
		_reason = "找不到支點，點一下地面或平台"
	_anchor = at
	_ghost.transform = Transform3D(Basis(Vector3.UP, turn * PI * 0.5), at)
	_guide.update_pose(_ghost.transform, valid)
	var material: Material = _ghost_good if valid else _ghost_bad
	if material == _shown_material:
		return
	_shown_material = material
	for holder: Node in _ghost.get_children():
		for view: Node in holder.get_children():
			(view as MeshInstance3D).material_override = material


func _ghost_kind() -> String:
	if _ghost_parts.size() == 1:
		return BuildCatalog.snap_kind(_ghost_parts[0]["id"])
	for item: Dictionary in _ghost_parts:
		if not BuildCatalog.snap_kind(item["id"]) in BLOCKS:
			return "template"
	return "pile"


func _hover(at: Vector3, kind: String, found: float) -> float:
	var feet: float = player.global_position.y
	if player.is_flying():
		for item: Dictionary in _ghost_parts:
			if item["id"] == "flight_stone":
				_on_piece = true
				return snappedf(feet, TIER)
	if kind != "floor" or found >= feet - BESIDE_DROP:
		return found
	var sheet := AABB(Vector3(at.x - 0.95, feet - BESIDE_DROP, at.z - 0.95), Vector3(1.9, BESIDE_DROP * 2.0, 1.9))
	for entry: Dictionary in _entries:
		if entry["id"] == "flight_stone" and sheet.intersects(entry["box"]):
			return (entry["box"] as AABB).end.y - SINK
	for entry: Dictionary in _entries:
		var other: Vector3 = entry["position"]
		var gap: float = Vector2(other.x - at.x, other.z - at.z).length()
		if gap > 0.1 and gap < CELL + 0.1 and absf(other.y - feet) < BESIDE_DROP and BuildCatalog.snap_kind(entry["id"]) == "floor":
			return other.y
	return found


func _snap(aim: Vector3, kind: String, facing: int) -> Vector3:
	var at: Vector3 = aim
	match kind:
		"floor":
			at.x = snappedf(aim.x, CELL)
			at.z = snappedf(aim.z, CELL)
		"wall":
			if facing % 2 == 0:
				at.x = snappedf(aim.x, CELL)
				at.z = snappedf(aim.z - 1.0, CELL) + 1.0
			else:
				at.x = snappedf(aim.x - 1.0, CELL) + 1.0
				at.z = snappedf(aim.z, CELL)
		"pillar", "template":
			at.x = snappedf(aim.x - 1.0, CELL) + 1.0
			at.z = snappedf(aim.z - 1.0, CELL) + 1.0
		"block":
			at.x = snappedf(aim.x - 0.5, 1.0) + 0.5
			at.z = snappedf(aim.z - 0.5, 1.0) + 0.5
		"gem":
			at.x = snappedf(aim.x - 0.25, 0.5) + 0.25
			at.z = snappedf(aim.z - 0.25, 0.5) + 0.25
		"log":
			if facing % 2 == 0:
				at.x = snappedf(aim.x, 1.0)
				at.z = snappedf(aim.z - 0.25, 0.5) + 0.25
			else:
				at.x = snappedf(aim.x - 0.25, 0.5) + 0.25
				at.z = snappedf(aim.z, 1.0)
		"roof", "pile":
			at.x = snappedf(aim.x, 1.0)
			at.z = snappedf(aim.z, 1.0)
		_:
			at.x = snappedf(aim.x, 0.5)
			at.z = snappedf(aim.z, 0.5)
	return at


func _height(at: Vector3, kind: String, facing: int, reference: float) -> float:
	_on_piece = false
	if kind in BLOCKS:
		return _stack_height(at, reference)
	if kind == "pile":
		var top: float = -INF
		for item: Dictionary in _ghost_parts:
			var spot: Vector3 = at + (item["offset"] as Vector3).rotated(Vector3.UP, turn * PI * 0.5)
			var under: Dictionary = _down_hit(spot, reference)
			if not under.is_empty():
				var sunk: float = 0.0 if (under["collider"] as Node).has_meta("piece") else SINK
				top = maxf(top, (under["position"] as Vector3).y - sunk - (item["offset"] as Vector3).y)
		return top
	if kind == "roof":
		var best: float = -INF
		for offset: Vector3 in [Vector3.ZERO, Vector3(2, 0, 2), Vector3(-2, 0, 2), Vector3(2, 0, -2), Vector3(-2, 0, -2), Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2)]:
			var top: Dictionary = _ray(Vector3(at.x + offset.x, reference + 6.0, at.z + offset.z), Vector3(at.x + offset.x, reference - 1.0, at.z + offset.z), PIECE_LAYER)
			if not top.is_empty():
				var body: Node3D = top["collider"]
				var roof := BuildCatalog.snap_kind(body.get_meta("piece", "")) == "roof"
				best = maxf(best, body.global_position.y if roof else (top["position"] as Vector3).y)
		if best > -INF:
			return best
		var ground: float = _down(at, reference)
		return ground + 2.2 if ground > -INF else -INF
	if kind == "floor" or kind == "template":
		var span: float = 0.9 if kind == "floor" else 1.9
		var high: float = -INF
		var propped: bool = false
		for offset: Vector3 in [Vector3.ZERO, Vector3(span, 0, span), Vector3(-span, 0, span), Vector3(span, 0, -span), Vector3(-span, 0, -span)]:
			var under: Dictionary = _down_hit(at + offset, reference)
			if not under.is_empty() and (under["position"] as Vector3).y > high:
				high = (under["position"] as Vector3).y
				propped = (under["collider"] as Node).has_meta("piece")
		if high == -INF:
			return -INF
		var sheet := AABB(Vector3(at.x - span, high, at.z - span), Vector3(span * 2.0, maxf(reference + 0.35 - high, 0.0) + 0.01, span * 2.0))
		for entry: Dictionary in _entries:
			var box: AABB = entry["box"]
			if box.end.y > high and box.end.y <= reference + 0.35 and BuildCatalog.snap_kind(entry["id"]) in BLOCKS and sheet.intersects(box):
				high = box.end.y
				propped = true
		if kind == "template":
			if not _ghost_parts.any(func(item: Dictionary) -> bool: return BuildCatalog.snap_kind(item["id"]) == "floor"):
				return high if propped else high - 0.08
			high = _clear_bumps(at, high, span, reference)
		return high - 0.08
	if kind == "wall":
		var side: Vector3 = Vector3(0, 0, 0.5) if facing % 2 == 0 else Vector3(0.5, 0, 0)
		return maxf(_down(at + side, reference), _down(at - side, reference))
	if kind == "pillar":
		# 柱心位在四塊地板的接縫，避開倒角間的細縫。
		var high := _down(at, reference)
		for sign_x: float in [-0.1, 0.1]:
			for sign_z: float in [-0.1, 0.1]:
				high = maxf(high, _down(at + Vector3(sign_x, 0, sign_z), reference))
		return high
	return _down(at, reference)


func _clear_bumps(at: Vector3, base: float, span: float, reference: float) -> float:
	var high: float = base
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			var ground: float = _down(at + Vector3(x, 0.0, z) * span / 3.0, reference)
			if ground > high and ground <= base + 0.5:
				high = ground
	return high


func _stack_height(at: Vector3, reference: float) -> float:
	var hit: Dictionary = _down_hit(at, reference)
	if hit.is_empty():
		return -INF
	_on_piece = (hit["collider"] as Node).has_meta("piece")
	var height: float = (hit["position"] as Vector3).y - (0.0 if _on_piece else SINK)
	var facing: int = (turn + int(_ghost_parts[0]["turn"])) % 4
	var box: AABB = Transform3D(Basis(Vector3.UP, facing * PI * 0.5), Vector3(at.x, 0.0, at.z)) * _soles[BuildCut.form(_ghost_parts[0]["id"], _ghost_parts[0].get("extra", {}))]
	for entry: Dictionary in _entries:
		var under: AABB = entry["box"]
		if under.end.y <= height or under.end.y > reference + 0.35 or not BuildCatalog.snap_kind(entry["id"]) in BLOCKS:
			continue
		if minf(box.end.x, under.end.x) - maxf(box.position.x, under.position.x) > 0.05 and minf(box.end.z, under.end.z) - maxf(box.position.z, under.position.z) > 0.05:
			height = under.end.y
			_on_piece = true
	var lifted: bool = true
	while lifted:
		lifted = false
		box.position.y = height
		for entry: Dictionary in _entries:
			var contact: AABB = box.intersection(entry["box"])
			if contact.size[contact.size.min_axis_index()] > 0.01 and BuildCatalog.snap_kind(entry["id"]) in BLOCKS:
				height = (entry["box"] as AABB).end.y
				_on_piece = true
				lifted = true
				break
	return height


func _down(at: Vector3, reference: float) -> float:
	var hit: Dictionary = _down_hit(at, reference)
	return -INF if hit.is_empty() else (hit["position"] as Vector3).y


func _down_hit(at: Vector3, reference: float) -> Dictionary:
	var hit: Dictionary = _ray(Vector3(at.x, reference + 2.5, at.z), Vector3(at.x, reference - 6.0, at.z), WORLD_LAYER)
	# 屋內點地板時，頭頂的屋瓦、牆、家具不應蓋掉玩家選的平面。
	if not hit.is_empty() and (hit["collider"] as Node).has_meta("piece") and (hit["position"] as Vector3).y > reference + 0.35:
		hit = _ray(Vector3(at.x, reference + 0.35, at.z), Vector3(at.x, reference - 6.0, at.z), WORLD_LAYER)
	return hit


func _ray(from: Vector3, to: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	if player != null:
		query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


# 所有構件只做四分之一圈旋轉，轉換後的包圍盒即是各自朝向的占地。
# 預覽、放置與原地旋轉共用相同判定，不把整棟房屋當實心方塊。
func _rough(center: Vector3) -> bool:
	var now: int = Time.get_ticks_msec()
	var key: Array = [center, turn, current, _ghost_parts.size()]
	if key != _rough_key or now - _rough_at > ROUGH_MS:
		_rough_key = key
		_rough_at = now
		_rough_found = _pierced(_ghost_parts, center, turn)
	return _rough_found


func _pierced(parts: Array[Dictionary], center: Vector3, turns: int) -> bool:
	return not _piercings(parts, center, turns).is_empty()


func _piercings(parts: Array[Dictionary], center: Vector3, turns: int) -> Dictionary:
	var found: Dictionary = {}
	var placement := Transform3D(Basis(Vector3.UP, turns * PI * 0.5), center)
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = WORLD_LAYER
	query.exclude = [player.get_rid()]
	var room := BoxShape3D.new()
	query.shape = room
	for part: Dictionary in parts:
		if BuildCatalog.snap_kind(part["id"]) != "floor":
			continue
		var pose := Transform3D(Basis(Vector3.UP, int(part["turn"]) * PI * 0.5), part["offset"])
		var sole: AABB = (placement * pose) * _soles[BuildCut.form(part["id"], part.get("extra", {}))]
		room.size = Vector3(sole.size.x - 0.1, INDOOR, sole.size.z - 0.1).maxf(0.05)
		query.transform = Transform3D(Basis.IDENTITY, Vector3(sole.get_center().x, sole.end.y + POKE + INDOOR * 0.5, sole.get_center().z))
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 64):
			if not (hit["collider"] as Node).has_meta("piece"):
				found["%s:%s" % [hit["collider_id"], hit["shape"]]] = true
	return found


func _obstruction(parts: Array[Dictionary], center: Vector3, turns: int, ignore_group: int = 0) -> String:
	var placement := Transform3D(Basis(Vector3.UP, turns * PI * 0.5), center)
	var boxes: Array[AABB] = []
	var bounds := AABB()
	for part: Dictionary in parts:
		var id: String = part["id"]
		var pose := Transform3D(Basis(Vector3.UP, int(part["turn"]) * PI * 0.5), part["offset"])
		var box: AABB = (placement * pose) * _soles[BuildCut.form(id, part.get("extra", {}))]
		if _unsettled(box):
			return "再等一下，土還沒鬆開"
		if player != null and _blocks_player(box, id):
			return "先走開一點，讓旅人有地方站"
		bounds = box if boxes.is_empty() else bounds.merge(box)
		boxes.append(box)

	for entry: Dictionary in _entries:
		if ignore_group != 0 and entry["group"] == ignore_group:
			continue
		var other: AABB = entry["box"]
		if not bounds.intersects(other):
			continue
		var other_kind := BuildCatalog.snap_kind(entry["id"])
		for i: int in parts.size():
			# 留一公分給接面及旋轉的浮點誤差，保留牆角與柱頭的榫接。
			var contact := boxes[i].intersection(other)
			if contact.size[contact.size.min_axis_index()] <= 0.01:
				continue
			var kind := BuildCatalog.snap_kind(parts[i]["id"])
			if kind in ["wall", "pillar"] and other_kind in ["wall", "pillar"] and maxf(contact.size.x, contact.size.z) < 0.25:
				continue
			if kind == "floor" and (other_kind in ["wall", "pillar"] or other_kind in BLOCKS) and absf(boxes[i].position.y - other.end.y) <= 0.09:
				continue
			return "會碰到%s，挪開一點吧" % BuildCatalog.label(entry["id"])
	return ""


func _blocks_player(box: AABB, id: String) -> bool:
	var body := player.global_position
	if box.position.y >= body.y + PLAYER_HEIGHT or box.end.y <= body.y:
		return false
	if BuildCatalog.snap_kind(id) == "floor" and box.end.y <= body.y + player.step_height:
		return false
	var nearest := body.clamp(box.position, box.end)
	return Vector2(body.x - nearest.x, body.z - nearest.z).length_squared() < PLAYER_RADIUS * PLAYER_RADIUS


func boxes_near(at: Vector3, reach: float) -> Array[AABB]:
	var zone := AABB(at, Vector3.ZERO).grow(reach)
	var list: Array[AABB] = []
	for entry: Dictionary in _entries:
		if zone.intersects(entry["box"]):
			list.append(entry["box"])
	return list


func _boxes(members: Array[Dictionary]) -> Array[AABB]:
	var list: Array[AABB] = []
	for entry: Dictionary in members:
		list.append(entry["box"])
	return list


func _touching(boxes: Array[AABB]) -> Array[int]:
	var groups: Array[int] = []
	for entry: Dictionary in _entries:
		if groups.has(entry["group"]):
			continue
		for box: AABB in boxes:
			if box.grow(TOUCH).intersects(entry["box"]):
				groups.append(entry["group"])
				break
	return groups


func _unsettled(box: AABB) -> bool:
	if pits == null or not pits.pending_at(box.get_center()):
		return false
	pits.wake(box.get_center())
	return true


func _cells_of(box: AABB) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for x: int in range(floori(box.position.x / NEAR_CELL), floori(box.end.x / NEAR_CELL) + 1):
		for z: int in range(floori(box.position.z / NEAR_CELL), floori(box.end.z / NEAR_CELL) + 1):
			found.append(Vector2i(x, z))
	return found


func _cluster(group: int, wanted: Callable = func(_group: int) -> bool: return true) -> Array[int]:
	var cells: Dictionary[Vector2i, Array] = {}
	var parts: Dictionary[int, Array] = {}
	for entry: Dictionary in _entries:
		parts.get_or_add(int(entry["group"]), []).append(entry["box"])
		for cell: Vector2i in _cells_of(entry["box"]):
			cells.get_or_add(cell, []).append(entry)
	var groups: Array[int] = [group]
	var seen: Dictionary[int, bool] = {group: true}
	var i: int = 0
	while i < groups.size():
		for box: AABB in parts.get(groups[i], []):
			var zone: AABB = box.grow(TOUCH)
			for cell: Vector2i in _cells_of(zone):
				for other: Dictionary in cells.get(cell, []):
					var next: int = other["group"]
					if seen.has(next) or not zone.intersects(other["box"]):
						continue
					seen[next] = true
					if wanted.call(next):
						groups.append(next)
		i += 1
	return groups


func _members(groups: Array[int]) -> Array[Dictionary]:
	var wanted: Dictionary[int, bool] = {}
	for group: int in groups:
		wanted[group] = true
	return _entries.filter(func(entry: Dictionary) -> bool: return wanted.has(entry["group"]))


func _is_falling(group: int) -> bool:
	return _falls.any(func(fall: Dictionary) -> bool: return (fall["groups"] as Array).has(group))


func _check_support(areas: Array[AABB]) -> void:
	var boxes: Array[AABB] = []
	for area: AABB in areas:
		if _unsettled(area):
			_lost.append(area)
		else:
			boxes.append(area)
	var done: Dictionary = {}
	for group: int in _touching(boxes):
		if done.has(group) or _is_falling(group):
			continue
		var groups: Array[int] = _cluster(group, func(other: int) -> bool: return not _is_falling(other))
		for each: int in groups:
			done[each] = true
		if not _supported(_members(groups)):
			_falls.append({"groups": groups, "fell": 0.0, "wait": FALL_DELAY})
			noticed.emit("少了支撐，正慢慢降下來")


func _supported(members: Array[Dictionary]) -> bool:
	for entry: Dictionary in members:
		if entry["id"] == "flight_stone":
			return true
	var query: PhysicsShapeQueryParameters3D = _ground_query()
	for entry: Dictionary in members:
		if _meets_ground((entry["box"] as AABB).grow(TOUCH), query):
			return true
	return false


func _ground_query() -> PhysicsShapeQueryParameters3D:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	query.collision_mask = WORLD_LAYER
	var skip: Array[RID] = []
	for entry: Dictionary in _entries:
		skip.append((entry["node"] as StaticBody3D).get_rid())
	if player != null:
		skip.append(player.get_rid())
	query.exclude = skip
	return query


func _meets_ground(box: AABB, query: PhysicsShapeQueryParameters3D) -> bool:
	(query.shape as BoxShape3D).size = box.size
	query.transform.origin = box.get_center()
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 8):
		if not (hit["collider"] as Node).has_meta("piece"):
			return true
	return false


func ground_lost(area: AABB) -> void:
	_lost.append(area)
	if not _moving.is_empty() and _moving_boxes.any(func(box: AABB) -> bool: return box.grow(TOUCH).intersects(area)):
		for row: Dictionary in _moving:
			row["adrift"] = float(row.get("adrift", 0.0))
	if not _voids.has(area):
		_voids.append(area)
	if _voids.size() > VOID_LIMIT:
		_voids.pop_front()


func _physics_process(delta: float) -> void:
	if not _lost.is_empty():
		var areas: Array[AABB] = _lost.duplicate()
		_lost.clear()
		_check_support(areas)
	for fall: Dictionary in _falls.duplicate():
		_sink(fall, delta)


func _wait_for(fall: Dictionary, group: int) -> void:
	fall["under"] = group
	for other: Dictionary in _falls:
		if (other["groups"] as Array).has(group) and (fall["groups"] as Array).has(other.get("under", 0)):
			(fall["groups"] as Array).append_array(other["groups"])
			fall["fell"] = maxf(fall["fell"], other["fell"])
			fall.erase("under")
			other["groups"] = [] as Array[int]
			return


func _sink(fall: Dictionary, delta: float) -> void:
	fall["wait"] = float(fall["wait"]) - delta
	if float(fall["wait"]) > 0.0:
		return
	var groups: Array[int] = fall["groups"]
	var members: Array[Dictionary] = _members(groups)
	if members.is_empty():
		_falls.erase(fall)
		return
	var own: Dictionary[int, bool] = {}
	for group: int in groups:
		own[group] = true
	var bounds: AABB = members[0]["box"]
	for entry: Dictionary in members:
		if _unsettled(entry["box"]):
			return
		bounds = bounds.merge(entry["box"])
	bounds = bounds.grow(1.0)
	var near: Array[Dictionary] = _entries.filter(func(other: Dictionary) -> bool: return not own.has(other["group"]) and bounds.intersects(other["box"]))
	var query: PhysicsShapeQueryParameters3D = _ground_query()
	var step := Vector3.DOWN * FALL_SPEED * delta
	var resting: bool = float(fall["fell"]) >= FALL_LIMIT
	for entry: Dictionary in members:
		var box: AABB = entry["box"]
		box.position += step
		if player != null and _blocks_player(box, entry["id"]):
			return
		resting = resting or _meets_ground(box.grow(-0.02), query)
		for other: Dictionary in near:
			if resting:
				break
			var contact: AABB = box.intersection(other["box"])
			if contact.size[contact.size.min_axis_index()] <= 0.01:
				continue
			if not _is_falling(other["group"]):
				resting = true
			elif (other["box"] as AABB).position.y < box.position.y:
				_wait_for(fall, other["group"])
				return
	fall.erase("under")
	if not resting:
		fall["fell"] = float(fall["fell"]) - step.y
		for entry: Dictionary in members:
			entry["position"] += step
			_apply_transform(entry)
		return
	_falls.erase(fall)
	if float(fall["fell"]) < FALL_LIMIT:
		_check_support(_boxes(members))
	var group: int = members[0]["group"]
	if active and current == "" and selected_group == 0:
		select_group(group)
	noticed.emit("停下來了，可以移動、拆開或移除收回材料")
	landed.emit(group)
	changed.emit()
