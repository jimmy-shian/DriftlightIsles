class_name Persona
extends SceneTree

const VIEW := Vector2i(1280, 720)

var checks: int = 0
var failures: int = 0
var title: String = "PERSONA"
var limit_ms: int = 280000
var save_path: String = ""
var scene: MilestoneOne
var game: Gameplay
var player: Player
var hud: GameHud
var build: BuildSystem


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > limit_ms:
		print("FAIL timeout ", title)
		quit(1)
	return false


func check(label: String, passed: bool, detail: Variant = "") -> bool:
	checks += 1
	print("ok   " if passed else "FAIL ", label, "" if passed else " " + str(detail))
	if not passed:
		failures += 1
	return passed


func finish() -> void:
	print(title, " checks=", checks, " failures=", failures)
	quit(mini(failures, 1))


func steps(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func open(path: String) -> void:
	root.size = VIEW
	save_path = path
	scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.persist = true
	scene.save_path = path
	root.add_child(scene)
	await process_frame
	game = scene.gameplay
	player = scene.player
	hud = game.hud
	build = game.build
	await steps(45)


func reopen() -> void:
	scene.queue_free()
	await steps(4)
	await open(save_path)


func wipe(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	for name: String in DirAccess.get_files_at(path.get_base_dir()):
		if name.begins_with(path.get_file().get_basename()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path.get_base_dir().path_join(name)))


func send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func key_down(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	send(event)


func key(code: Key, times: int = 1) -> void:
	for i: int in times:
		key_down(code, true)
		key_down(code, false)
	await steps(3)


func finger(index: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = root.get_final_transform() * at
	send(event)


func swipe(index: int, at: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.relative = by
	send(event)


func tap(at: Vector2, times: int = 1) -> void:
	for i: int in times:
		finger(0, at, true)
		finger(0, at, false)
	await steps(3)


func press(button: Button, times: int = 1) -> bool:
	if not button.is_visible_in_tree() or button.disabled:
		return false
	var walker: Node = button.get_parent()
	while walker != null:
		if walker is ScrollContainer:
			(walker as ScrollContainer).ensure_control_visible(button)
			await process_frame
		walker = walker.get_parent()
	await tap(button.get_global_rect().get_center(), times)
	return true


func ground(at: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y + 3.0, at.z), Vector3(at.x, at.y - 12.0, at.z), 1, [player.get_rid()])
	return scene.get_world_3d().direct_space_state.intersect_ray(ray)


func put(at: Vector3, yaw: float = 0.0) -> void:
	game._place_player(at, yaw, false)
	scene.follow.yaw = yaw
	await steps(20)


func walk(goal: Vector3, near: float = 0.35, frames: int = 420) -> bool:
	key_down(KEY_W, true)
	var there: bool = false
	for i: int in frames:
		var way: Vector3 = goal - player.global_position
		way.y = 0.0
		if way.length() < near:
			there = true
			break
		scene.follow.yaw = atan2(-way.x, -way.z)
		player.camera_yaw = scene.follow.yaw
		await physics_frame
	key_down(KEY_W, false)
	await steps(8)
	return there


func flat_spot(from: Vector3, reach: float = 5.0) -> Vector3:
	var best: Vector3 = Vector3.INF
	var least: float = 0.4
	for ring: int in range(2, 12):
		for turn: int in 16:
			var at: Vector3 = from + Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 16.0) * ring * 4.0
			var low: float = INF
			var high: float = -INF
			for x: float in [-reach, 0.0, reach]:
				for z: float in [-reach, 0.0, reach]:
					var hit: Dictionary = ground(at + Vector3(x, 6.0, z))
					var level: float = (hit["position"] as Vector3).y if not hit.is_empty() and WaterBody.find(self, hit["position"]) == null else -INF
					low = minf(low, level)
					high = maxf(high, level)
			if is_finite(low) and high - low < least:
				least = high - low
				best = Vector3(at.x, (low + high) * 0.5, at.z)
	return best


func shares() -> Dictionary:
	var total: Dictionary = {}
	for kind: String in game.inventory._totals:
		if kind in ItemCatalog.INSTRUMENTS or game.inventory.count(kind) == 0:
			continue
		var plain: String = kind.trim_prefix(ItemCatalog.SCRAP)
		total[plain] = int(total.get(plain, 0)) + game.inventory.count(kind) * (1 if kind != plain else BuildCut.SHARES)
	for row: Variant in build.export_state():
		for mat: Dictionary in row.get("mats", []):
			var kind: String = mat["kind"]
			var plain: String = kind.trim_prefix(ItemCatalog.SCRAP)
			total[plain] = int(total.get(plain, 0)) + (1 if kind != plain else BuildCut.SHARES)
	return total


func doubled_ids() -> Array[String]:
	var seen: Dictionary = {}
	var twice: Array[String] = []
	var ids: Array = game.inventory._items.keys()
	for row: Variant in build.export_state():
		for mat: Dictionary in row.get("mats", []):
			ids.append(mat["id"])
	for id: String in ids:
		if seen.has(id):
			twice.append(id)
		seen[id] = true
	return twice


func sound() -> String:
	if not player.global_position.is_finite() or not player.velocity.is_finite():
		return "旅人座標失效"
	if not doubled_ids().is_empty():
		return "材料重複 " + str(doubled_ids())
	for id: String in game.fishing.bag:
		if int(game.fishing.bag[id]) <= 0:
			return "魚數量錯誤"
	for kind: String in game.inventory._totals:
		if game.inventory.count(kind) < 0:
			return "材料為負 " + kind
	return ""


func world_state() -> Dictionary:
	var state: Dictionary = JSON.parse_string(JSON.stringify(game.export_world()))
	for name: String in ["saved_at", "player", "life", "sky", "islands", "gather", "dig", "discovery", "hints", "story_events"]:
		state.erase(name)
	return state
