class_name DigSystem
extends Node3D

signal dug(kind: String)
signal filled
signal mined(kind: String)
signal refused(reason: String)
signal work_started(action: String, at: Vector3, seconds: float)

const AHEAD: float = 1.35
const GUARDED: String = "這裡有古蹟，不能挖"
const STEP_AWAY: float = 0.8
const DIG_SECONDS: float = 0.75
const MINE_SECONDS: float = 0.9
const HIT_AT: float = 0.6
const LANDING_CLEAR: float = 5.0
const CORE_CLEAR: float = 6.0
const FLOOR_LEFT: float = 1.6
const STEEP: float = 0.82
const ROUGH: float = 0.75
const CHIP_CHANCE: float = 0.14
const SUNK_RISE: float = 0.05
const SUNK_STRAY: float = 0.5
const KEEPOUT: StringName = &"dig_keepout"
const EARTHS: Dictionary = {"soil": "土", "sand": "砂"}
const TINTS: Dictionary = {"soil": Color("8f6a50"), "sand": Color("cdb088")}

var game: Gameplay
var player: Player
var pits: DigPits
var ores: OreNodes
var action: String = ""
var water_changed: bool = false

var _sunk_at: Vector3 = Vector3.INF
var _digs: int = 0
var _water_delta: float = 0.0
var _elapsed: float = 0.0
var _seconds: float = 0.0
var _struck: bool = false
var _at: Vector3 = Vector3.ZERO
var _stance: Vector3 = Vector3.ZERO
var _node: Dictionary = {}
var _land: LabIsland
var _at_local: Vector3 = Vector3.ZERO
var _stance_local: Vector3 = Vector3.ZERO
var _knife: MeshInstance3D
var _mark: MeshInstance3D
var _clods: CPUParticles3D
var _clod_paint: StandardMaterial3D
var _puff: SoftPuff


func setup(gameplay: Gameplay) -> void:
	game = gameplay
	player = gameplay.player
	pits = DigPits.new()
	pits.name = "Pits"
	pits.world = gameplay.world
	pits.eye = player
	add_child(pits)
	ores = OreNodes.new()
	ores.name = "Ores"
	ores.world = gameplay.world
	ores.places = gameplay.discovery.places
	ores.pits = pits
	add_child(ores)


func _ready() -> void:
	_puff = SoftPuff.new()
	add_child(_puff)
	_knife = MeshInstance3D.new()
	_knife.mesh = SoftMaterials.new(false, 1.2).load_meshes(OreNodes.DIR + "knife.glb", false)[0]
	_knife.visible = false
	_knife.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_knife)
	_mark = MeshInstance3D.new()
	_mark.name = "DigMark"
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.vertex_color_use_as_albedo = true
	_mark.material_override = ink
	add_child(_mark)
	_make_clods()
	_make_sounds()


func busy() -> bool:
	return action != "" or (_struck and pits.pending_at(_at))


func cancel() -> void:
	# 落刀後只收起工具。地形和背包已同步提交，不能撤銷其中一邊。
	action = ""
	_knife.visible = false
	_mark.visible = false
	_node = {}


func context() -> String:
	if not _free():
		return ""
	if not ores.nearest(player.global_position).is_empty():
		return "mine"
	return "dig"


func can_fill() -> bool:
	return _free() and (_pit_here() >= 0 or (_on_shape() and game.shape.earth_ready()))


func _on_shape() -> bool:
	return game.shape != null and game.shape.land_at(player.global_position) != null


func act() -> bool:
	match context():
		"mine":
			return mine()
		"dig":
			return dig()
	return false


func mine() -> bool:
	if not _free():
		return false
	var node: Dictionary = ores.nearest(player.global_position)
	if node.is_empty():
		return _refuse("走近礦脈再採")
	_node = node
	_begin("mine", node["at"], MINE_SECONDS)
	return true


func dig() -> bool:
	if not _free():
		return false
	if _on_shape():
		return _work_shape("dig")
	var pit: int = _pit_here()
	if pit >= 0:
		if int(pits.pits[pit]["level"]) >= DigShape.TOP_LEVEL:
			return _refuse("這裡夠深了，往旁邊挖吧")
		var reason: String = refusal(pits.pits[pit]["at"], int(pits.pits[pit]["level"]) + 1)
		if reason != "":
			return _refuse(reason)
		_begin("dig", pits.pits[pit]["at"], DIG_SECONDS)
		return true
	var spot: Vector3 = _spot_ahead()
	if not spot.is_finite():
		return _refuse("前面沒有可以挖的地面")
	var why: String = refusal(spot, 1)
	if why != "":
		return _refuse(why)
	_begin("dig", spot, DIG_SECONDS)
	return true


func fill() -> bool:
	if not _free():
		return false
	if _on_shape():
		return _work_shape("fill")
	var pit: int = _pit_here()
	if pit < 0:
		return _refuse("這裡沒有坑可以填")
	if not pits.ready_at(pits.pits[pit]["at"]) or pits.pending_at(pits.pits[pit]["at"]):
		return _refuse("再等一下，土還沒鬆開")
	if _built_over(pits.pits[pit]):
		return _refuse("坑裡有建材，移開後再填")
	if _earth_for(pits.pits[pit]["kind"]) == "":
		return _refuse("背包裡沒有土，先挖一點")
	_begin("fill", pits.pits[pit]["at"], DIG_SECONDS)
	return true


func _work_shape(what: String) -> bool:
	var spot: Vector3 = _spot_ahead()
	if not spot.is_finite() or game.shape.land_at(spot) == null:
		return _refuse("前面沒有可以挖的地面" if what == "dig" else "前面沒有可以填的地面")
	if what == "fill" and not game.shape.earth_ready():
		return _refuse("背包裡沒有土，先挖一點")
	var why: String = game.shape.refusal(spot)
	if why != "":
		return _refuse(why if what == "dig" else "這裡不能填")
	_begin(what, spot, DIG_SECONDS)
	_land = game.shape.land_at(spot)
	_at_local = _land.to_island(spot)
	_stance_local = _land.to_island(player.global_position)
	return true


func _strike_shape() -> void:
	if action == "dig":
		var made: Dictionary = game.shape.dig(_at)
		if not made["touched"]:
			return
		_digs += 1
		_spray(_at, TINTS["soil"], 1.0)
		game.sfx.play("dig")
		var parts: PackedStringArray = []
		for kind: String in made["found"]:
			parts.append("%s×%d" % [ItemCatalog.label(kind), made["found"][kind]])
		if not parts.is_empty():
			game.hud.toast("挖到" + "、".join(parts), 1.6)
		dug.emit("soil")
	else:
		var used: String = game.shape.fill(_at)
		if used == "":
			_refuse("這裡不能填")
			return
		_spray(_at, TINTS.get(used, TINTS["soil"]), 0.6)
		game.sfx.play("dig")
		game.hud.toast("把%s填回去了" % ItemCatalog.label(used), 1.4)
		filled.emit()
	game.build.ground_changed(_at, ShapeIsle.PATCH + 1.0)
	game.save.call_deferred()


func export_state() -> Dictionary:
	var rows: Array = []
	for pit: Dictionary in pits.pits:
		var at: Vector3 = pit["at"]
		rows.append([at.x, at.y, at.z, pit["level"], pit["seed"], pit["kind"], pit.get("water", 0.0)])
	return {"pits": rows, "ores": ores.export_state(), "digs": _digs}


func import_state(data: Variant) -> void:
	cancel()
	_struck = false
	water_changed = false
	var rows: Array[Dictionary] = []
	var state: Dictionary = data if data is Dictionary else {}
	var saved: Variant = state.get("pits", [])
	if saved is Array:
		for row: Variant in saved:
			if not row is Array or (row as Array).size() < 6 or rows.size() >= DigPits.LIMIT or not (row as Array).slice(0, 5).all(func(part: Variant) -> bool: return is_finite(Garden.number(part, INF))):
				continue
			var at := Vector3(float(row[0]), float(row[1]), float(row[2]))
			if at.is_finite():
				# 第七欄是以立方公尺保存的雨水體積，舊檔省略時視為乾土。
				var water: float = float(row[6]) if row.size() >= 7 and (row[6] is int or row[6] is float) else 0.0
				rows.append({
					"at": at, "level": clampi(int(row[3]), 1, DigShape.TOP_LEVEL),
					"seed": absi(int(row[4])), "kind": str(row[5]) if EARTHS.has(str(row[5])) else "soil",
					"water": maxf(water, 0.0) if is_finite(water) else 0.0,
				})
	pits.replace_all(rows)
	_digs = int(clampf(Garden.number(state.get("digs"), 0.0), 0.0, 1.0e15))
	ores.import_state(state.get("ores", {}))


func forget_rest() -> void:
	_sunk_at = Vector3.INF


func resting_at() -> Vector3:
	return _sunk_at if _sunk_at.is_finite() else player.global_position


func _sink_player() -> void:
	if not _sunk_at.is_finite():
		return
	var away: Vector3 = player.global_position - _sunk_at
	if player.is_flying() or Vector2(away.x, away.z).length() > SUNK_STRAY:
		_sunk_at = Vector3.INF
	elif pits.ready_at(_sunk_at) and not pits.pending_at(_sunk_at):
		player.global_position = _sunk_at + Vector3.UP * SUNK_RISE
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
		_sunk_at = Vector3.INF


func lift_player() -> void:
	var at: Vector3 = player.global_position
	var pit: int = pits.find(at, DigShape.RIM)
	_sunk_at = Vector3.INF
	if pit >= 0 and at.y < float(pits.pits[pit]["at"].y) + 0.4:
		_sunk_at = at + Vector3.DOWN * SUNK_RISE
		player.global_position.y = float(pits.pits[pit]["at"].y) + 0.5
		player.reset_physics_interpolation()


func refusal(at: Vector3, level: int) -> String:
	if not pits.ready_at(at) or pits.pending_at(at):
		return "再等一下，土還沒鬆開"
	if level == 1 and pits.find(at) < 0 and pits.pits.size() >= DigPits.LIMIT:
		return "挖了好多坑，先填回一些吧"
	var reach: float = DigShape.RADII[level]
	for place: Dictionary in game.discovery.places:
		if _close(place["landing"], at, LANDING_CLEAR + reach):
			return "這是降落的地方，留著平平的吧"
	if _close(game.world.point("spawn"), at, LANDING_CLEAR + reach):
		return "這是降落的地方，留著平平的吧"
	for point: Vector3 in game.world.core_room.way():
		if _close(point, at, CORE_CLEAR + reach):
			return "底下是石室，不能挖"
	for node: Node in get_tree().get_nodes_in_group(KEEPOUT):
		if node is Node3D and _close((node as Node3D).global_position, at, float(node.get_meta("keepout_radius", 6.0)) + reach):
			return GUARDED
	if ores.occupied(at, reach + 0.8):
		return "旁邊有礦脈，換個地方挖"
	var cover: Dictionary = pits.cover_at(at)
	if cover.is_empty():
		return "這裡挖不動"
	if float(cover["up"]) + (float(cover["trait"]) - 0.5) * 3.0 < 0.74:
		return "這裡是岩盤，挖不動"
	var why: String = _check_ground(at, reach, DigShape.DEPTHS[level])
	if why != "":
		return why
	if pits.meets(DigPlate.Role.WATER, at, reach + 0.9, -2.5, 2.0) or _wet(at, reach + 1.2):
		return "太靠近水邊了"
	if pits.meets(DigPlate.Role.THING, at, reach + 0.35, -2.0, 3.0):
		return "旁邊有石頭或建物，挖不了"
	if pits.meets(DigPlate.Role.GREEN, at, reach * 0.7, 0.85, 2.2) or pits.tall_crowd(at, reach + 0.5):
		return "樹根在這裡，換個地方挖"
	return ""


func kind_at(at: Vector3) -> String:
	var cover: Dictionary = pits.cover_at(at)
	if cover.is_empty():
		return "soil"
	var paint: Color = (cover["color"] as Color).linear_to_srgb()
	var green: bool = paint.g - maxf(paint.r, paint.b) > 0.02
	var snow: bool = minf(paint.r, paint.b) > 0.78
	return "sand" if not green and not snow and paint.r - paint.b > 0.08 else "soil"


func _close(a: Vector3, b: Vector3, reach: float) -> bool:
	return absf(a.y - b.y) < 7.0 and Vector2(a.x - b.x, a.z - b.z).length() < reach


func _wet(at: Vector3, reach: float) -> bool:
	for body: WaterBody in get_tree().get_nodes_in_group(WaterBody.GROUP):
		if body.get_parent() == pits:
			continue
		for i: int in 9:
			var spot: Vector3 = at + (Vector3.ZERO if i == 8 else Vector3(cos(i * TAU / 8.0), 0.0, sin(i * TAU / 8.0)) * reach)
			if body.covers(spot):
				return true
	return false


func _built_over(pit: Dictionary) -> bool:
	# 回填會把坑底抬高，先試查這一層可能掩埋的建材。
	var level: int = pit["level"]
	var cylinder := CylinderShape3D.new()
	cylinder.radius = DigShape.RADII[level] * 1.1
	cylinder.height = DigShape.DEPTHS[level] + 0.12
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = cylinder
	query.transform.origin = (pit["at"] as Vector3) + Vector3.DOWN * (cylinder.height * 0.5 - 0.06)
	query.collision_mask = BuildSystem.PIECE_LAYER
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _check_ground(at: Vector3, reach: float, depth: float) -> String:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var shape := DigShape.new(pits.pits)
	for ring: float in [0.0, 0.55, 1.05, 1.5]:
		for i: int in (1 if ring == 0.0 else 10):
			var turn: float = i * TAU / 10.0 + ring
			var spot: Vector3 = at + Vector3(cos(turn), 0.0, sin(turn)) * reach * ring
			var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.4, spot + Vector3.DOWN * 3.2, 5, [player.get_rid()])
			var hit: Dictionary = space.intersect_ray(query)
			if hit.is_empty():
				return "太靠近崖邊了"
			if not pits.is_ground_body(hit["collider"]):
				return "這裡有東西擋著"
			var fall: float = shape.fall(spot.x, at.y, spot.z)
			var high: float = (hit["position"] as Vector3).y + fall
			if absf(high - at.y) > ROUGH + reach * ring * 0.25:
				return "這裡太陡了，換塊平地挖"
			if ring == 0.0 and absf(fall) < 0.01 and (hit["normal"] as Vector3).y < STEEP:
				return "這裡太陡了，換塊平地挖"
			if ring < 1.2:
				var top: Vector3 = (hit["position"] as Vector3) + Vector3.DOWN * 0.06
				var under := PhysicsRayQueryParameters3D.create(top, Vector3(spot.x, at.y - depth - FLOOR_LEFT, spot.z), 1, [player.get_rid()])
				under.hit_back_faces = true
				if not space.intersect_ray(under).is_empty():
					return "底下太薄或有石頭，不能再挖"
	var ball := SphereShape3D.new()
	ball.radius = reach + 0.3
	var touch := PhysicsShapeQueryParameters3D.new()
	touch.shape = ball
	touch.transform = Transform3D(Basis.IDENTITY, at)
	touch.collision_mask = 5
	touch.exclude = [player.get_rid()]
	for found: Dictionary in space.intersect_shape(touch, 16):
		if not pits.is_ground_body(found["collider"]):
			return "這裡有東西擋著"
	return ""


func _free() -> bool:
	return not busy() and _can_work()


func _can_work() -> bool:
	return player.state == Player.State.GROUND and not game.build.active and game.fishing.phase == FishingSystem.Phase.IDLE and not game.hud.overlay_open()


func _forward() -> Vector3:
	return -player.visual.global_basis.z.normalized()


func _pit_here() -> int:
	var under: int = pits.find(player.global_position)
	if under >= 0:
		return under
	return pits.find(player.global_position + _forward() * AHEAD, 0.25)


func _spot_ahead() -> Vector3:
	var over: Vector3 = player.global_position + _forward() * AHEAD
	var query := PhysicsRayQueryParameters3D.create(over + Vector3.UP * 1.6, over + Vector3.DOWN * 2.4, 1, [player.get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector3.INF
	return (hit["position"] as Vector3) + Vector3.UP * DigShape.new(pits.pits).fall(over.x, over.y, over.z)


func _refuse(reason: String) -> bool:
	refused.emit(reason)
	game.hud.toast(reason, 1.6, "ruin_guard" if reason == GUARDED else "")
	return false


func _earth_for(kind: String) -> String:
	if game.inventory.count(kind) > 0:
		return kind
	for other: String in EARTHS:
		if game.inventory.count(other) > 0:
			return other
	return ""


func _begin(what: String, at: Vector3, seconds: float) -> void:
	_land = null
	action = what
	_at = at
	_stance = player.global_position
	_seconds = seconds
	_elapsed = 0.0
	_struck = false
	var toward: Vector3 = at - player.global_position
	if Vector2(toward.x, toward.z).length() > 0.3:
		player.visual.global_rotation.y = atan2(-toward.x, -toward.z)
	_knife.visible = true
	if what != "mine":
		_show_mark()
	_pose_knife(0.0)
	work_started.emit(what, at, seconds)
	game.sfx.play("scrape" if what != "mine" else "chink")


func _process(delta: float) -> void:
	_sink_player()
	_water_delta += delta
	if _water_delta >= 0.25:
		if not pits.pits.is_empty() and pits.advance_water(_water_delta, game.sky != null and game.sky.weather == "rain"):
			water_changed = true
		_water_delta = 0.0
	if action == "":
		return
	if is_instance_valid(_land):
		_at = _land.to_scene(_at_local)
		_stance = _land.to_scene(_stance_local)
		_mark.global_position = _at
	if not _struck and (not _can_work() or player.global_position.distance_to(_stance) > STEP_AWAY):
		cancel()
		return
	_elapsed += delta
	var t: float = clampf(_elapsed / _seconds, 0.0, 1.0)
	_pose_knife(t)
	if not _struck and t >= HIT_AT:
		_struck = true
		_mark.visible = false
		_strike()
	if t >= 1.0:
		cancel()


func _show_mark() -> void:
	# 依落刀後的坑口輪廓描線，回填時則圈住將縮回的外緣。
	var index: int = pits.find(_at, 0.1)
	var pit: Dictionary = pits.pits[index].duplicate() if index >= 0 else {"seed": DigPits.seed_at(_at), "level": 0}
	if action == "dig":
		pit["level"] = int(pit["level"]) + 1
	var space := get_world_3d().direct_space_state
	var brush := SurfaceTool.new()
	brush.begin(Mesh.PRIMITIVE_TRIANGLES)
	var color := Color("ffe7a7") if action == "dig" else Color("b9f4d8")
	for i: int in 49:
		var angle: float = i * TAU / 48.0
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var center: Vector3 = _at + direction * DigShape.rim_at(pit, angle)
		var query := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 1.5, center + Vector3.DOWN * 3.0, 1, [player.get_rid()])
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			_mark.visible = false
			return
		var stroke: float = 0.042 + 0.013 * sin(angle * 7.0)
		var alpha: float = 0.78 + 0.19 * cos(angle * 9.0)
		for edge: int in 3:
			brush.set_color(Color(color, alpha if edge == 1 else 0.0))
			brush.add_vertex((hit["position"] as Vector3) - _at + Vector3.UP * 0.04 + direction * stroke * float(edge - 1))
		if i > 0 and i % 12 != 0:
			for j: int in 2:
				var first: int = (i - 1) * 3 + j
				for k: int in [0, 1, 3, 1, 4, 3]:
					brush.add_index(first + k)
	_mark.global_position = _at
	_mark.mesh = brush.commit()
	_mark.visible = true


func work_progress() -> float:
	return clampf(_elapsed / _seconds, 0.0, 1.0) if action != "" else 0.0


static func stroke(t: float) -> float:
	return smoothstep(0.26, HIT_AT, t) * (1.0 - smoothstep(0.67, 1.0, t))


func _pose_knife(t: float) -> void:
	var facing: Vector3 = _forward()
	var side: Vector3 = facing.cross(Vector3.UP)
	var beat: float = stroke(t)
	var from: Vector3 = player.visual.global_position + Vector3.UP * lerpf(0.85, 0.55, beat) + side * 0.34 + facing * lerpf(0.3, 0.5, beat)
	var aim: Vector3 = _at + Vector3.UP * (0.25 if action == "mine" else 0.0) - from
	if Vector2(aim.x, aim.z).length() < 0.4:
		aim = facing * 0.6 + Vector3.DOWN * 0.8
	var along: Vector3 = (aim.normalized() + facing * 0.25 + Vector3.UP * lerpf(0.75, -0.35, beat)).normalized()
	var across: Vector3 = along.cross(side).normalized()
	_knife.global_transform = Transform3D(Basis(across.cross(along).normalized(), along, across).orthonormalized().scaled(Vector3.ONE * 1.15), from)


func _strike() -> void:
	if is_instance_valid(_land):
		_strike_shape()
		return
	match action:
		"dig":
			_strike_dig()
		"fill":
			_strike_fill()
		"mine":
			if ores.collect(_node, game.inventory):
				var kind: String = _node["kind"]
				_spray((_node["at"] as Vector3), OreNodes.KINDS[kind]["tint"], 0.7)
				game.sfx.play("catch")
				game.hud.toast("採到%s，收進背包了" % OreNodes.KINDS[kind]["label"], 1.8)
				mined.emit(kind)
				game.save.call_deferred()


func _strike_dig() -> void:
	var pit: int = pits.find(_at, 0.1)
	var level: int = 1
	if pit >= 0 and (pits.pits[pit]["at"] as Vector3).distance_to(_at) < 0.05:
		level = int(pits.pits[pit]["level"]) + 1
	else:
		pit = pits.open(_at, kind_at(_at))
	var kind: String = pits.pits[pit]["kind"]
	pits.set_level(pit, level)
	game.build.ground_changed(_at, DigShape.reach(DigShape.TOP_LEVEL))
	_digs += 1
	game.inventory.add(kind, {"category": "soil", "origin": _isle()})
	_spray(_at + Vector3.DOWN * DigShape.DEPTHS[level - 1], TINTS[kind], 1.0)
	game.sfx.play("dig")
	var text: String = "挖到一份%s" % EARTHS[kind]
	if absi(hash("chip:%d" % _digs)) % 1000 < roundi(CHIP_CHANCE * 1000.0):
		game.inventory.add("ore_chip", {"object_id": "dig:chip#%d" % _digs, "category": "mineral", "origin": _isle()})
		text += "，土裡還有一顆小礦石"
		game.sfx.play("chink")
	game.hud.toast(text, 1.6)
	dug.emit(kind)
	game.save.call_deferred()


func _strike_fill() -> void:
	var pit: int = pits.find(_at, 0.1)
	if pit < 0:
		return
	if _built_over(pits.pits[pit]):
		_refuse("坑裡有建材，移開後再填")
		return
	var earth: String = _earth_for(pits.pits[pit]["kind"])
	if earth == "":
		return
	game.inventory.take(earth)
	var before: float = pits.drop_at(player.global_position)
	var inside: bool = pits.find(player.global_position, DigShape.RIM) >= 0
	pits.set_level(pit, int(pits.pits[pit]["level"]) - 1)
	game.build.ground_changed(_at, DigShape.reach(DigShape.TOP_LEVEL))
	var after: float = pits.drop_at(player.global_position)
	if inside and before > after:
		player.global_position.y += before - after + 0.06
	_spray(_at, TINTS.get(earth, TINTS["soil"]), 0.6)
	game.sfx.play("dig")
	game.hud.toast("把%s填回去了" % EARTHS[earth], 1.4)
	filled.emit()
	game.save.call_deferred()


func _isle() -> String:
	for place: Dictionary in game.discovery.places:
		var center: Vector3 = place["center"]
		if Vector2(center.x - _at.x, center.z - _at.z).length() < float(place["radius"]):
			return place["id"]
	return ""


func _spray(at: Vector3, tint: Color, force: float) -> void:
	_clod_paint.albedo_color = tint
	_clods.global_position = at + Vector3.UP * 0.15
	_clods.initial_velocity_max = 3.6 * force
	_clods.restart()
	_clods.emitting = true
	_puff._emitter.color = tint.lerp(Color.WHITE, 0.45)
	_puff.burst(at + Vector3.UP * 0.2)


func _make_clods() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.06
	ball.height = 0.1
	ball.radial_segments = 7
	ball.rings = 4
	_clod_paint = StandardMaterial3D.new()
	_clod_paint.roughness = 1.0
	_clod_paint.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ball.material = _clod_paint
	_clods = CPUParticles3D.new()
	_clods.mesh = ball
	_clods.emitting = false
	_clods.one_shot = true
	_clods.amount = 16
	_clods.lifetime = 0.75
	_clods.explosiveness = 0.95
	_clods.local_coords = false
	_clods.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_clods.emission_sphere_radius = 0.25
	_clods.direction = Vector3.UP
	_clods.spread = 48.0
	_clods.initial_velocity_min = 1.6
	_clods.initial_velocity_max = 3.6
	_clods.gravity = Vector3(0.0, -9.0, 0.0)
	_clods.scale_amount_min = 0.5
	_clods.scale_amount_max = 1.5
	_clods.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_clods)


func _make_sounds() -> void:
	game.sfx._ensure_setup()
	game.sfx._streams["scrape"] = _noise(0.22, 0.10, 0.20, 0.0, 5)
	game.sfx._streams["dig"] = _noise(0.30, 0.07, 0.34, 88.0, 9)
	game.sfx._streams["chink"] = _noise(0.34, 0.30, 0.10, 1240.0, 14)


func _noise(seconds: float, open: float, gain: float, tone: float, seed_value: int) -> AudioStreamWAV:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var rate: int = SoftSfx._MIX_RATE
	var count: int = int(seconds * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var low: float = 0.0
	for i: int in count:
		var u: float = float(i) / count
		low += (random.randf_range(-1.0, 1.0) - low) * open
		var wave: float = low * 2.2 * gain * (1.0 if tone < 500.0 else exp(-u * 26.0))
		if tone > 0.0:
			var ring: float = sin(TAU * tone * i / rate) + (0.4 * sin(TAU * tone * 1.51 * i / rate) if tone > 500.0 else 0.0)
			wave += ring * 0.16 * exp(-u * 7.0)
		wave *= minf(u * 24.0, 1.0) * (1.0 - u) * (1.0 - u)
		bytes.encode_s16(i * 2, clampi(roundi(wave * 32767.0), -32767, 32767))
	return game.sfx._wrap_wav(bytes)
