class_name Gameplay
extends Node3D

var persist: bool = true
var save_path: String = SaveStore.DEFAULT_PATH
var main_path: String = SaveStore.DEFAULT_PATH
var world: IslandWorld
var player: Player
var touch: TouchControls

var build: BuildSystem
var fishing: FishingSystem
var hud: GameHud
var hints: HintBubble
var sfx: SoftSfx
var _paved: Dictionary[int, bool] = {}
var _brooks: Array[AABB] = []
var settings: GameSettings
var audio: AudioDirector
var sky: DayWeather
var splash_fx: WaterFx
var pool: WaterBody
var follow: FollowCamera
var desktop: DesktopControls
var discovery: DiscoveryLog
var travel_points: TravelPoints
var inventory := Inventory.new()
var gather: GatherSystem
var stories: StorySystem
var dig: DigSystem
var instruments: InstrumentPlay
var life: LifeSystem
var shape: ShapeIsle

const POOL_AT: Vector3 = WaterBody.SKY_POOL_AT
const SAVE_INTERVAL: float = 60.0
const SAVE_QUIET: int = 1500
const SAVE_LATEST: int = 5000
const SAVE_REST: int = 3000
const CUT_VIEW: float = 0.6
const SAVE_RETRY: float = 30.0
const SAVE_MOVED: float = 1.0
const SOFT_EDGE: float = 60.0
const SAVE_WARNING: String = "尚未保存，後續修改可能遺失。請檢查可用空間，再從選單重試保存。"

const SAVE_ASK: String = "目前無法保存，可能是儲存空間不足。\n現在的修改無法保證保存，重新開啟時可能回到最後一份有效存檔。\n是否要先離開遊戲，釋放儲存空間？"
const SAVE_LOCKED: String = "這份存檔來自較新版本的遊戲，這次遊玩不會保存。請更新遊戲後再開啟，原本的存檔沒有更動"
const SAVE_UNSAFE: String = "存檔讀取失敗，也無法備份原檔，這次遊玩不會保存。請先清出儲存空間再重新開啟"
const SAVE_LOST: String = "存檔損壞，已從新的世界開始。損壞檔案的副本已保留。"
const SAVE_BACKUP: String = "主要存檔無法讀取，已改用最近的有效備份。最近幾步操作可能需要重做"
const SAVE_PARTIAL: String = "存檔有一部分無法讀取，其餘內容已經恢復。原檔的副本已保留。"
const SAVE_BLOCK: StringName = &"save_block"
const CORE_KEYS: Array[String] = ["version", "build", "fish", "home_fish", "hints", "player", "discovery", "inventory", "gather", "stories", "story_packs", "dig", "world_id", "saved_at"]

const LOCKED_TRANSFER: String = "目前的存檔沒有正常讀取，為了保護它，這次不能匯出或匯入。"

signal world_replaced

var save_failed: bool = false
var save_locked: bool = false
var load_source: SaveStore.Source = SaveStore.Source.NONE
var snapshot_seconds: float = SaveStore.SNAPSHOT_SECONDS

var _save_wait: float = SAVE_INTERVAL
var _saved_at: Vector3 = Vector3.INF
var _asked_since: int = -1
var _asked_last: int = 0
var _wrote_at: int = -SAVE_REST
var _task: int = -1
var _task_done: Array[bool] = []
var _task_state: Dictionary = {}
var _task_at: Vector3 = Vector3.INF
var _told: bool = false
var _warning: CanvasLayer
var _raw: Dictionary = {}
var _kept: Dictionary = {}
var _fed: Dictionary[int, bool] = {}
var _restored: bool = false
var _incoming: Dictionary = {}
var _picking: bool = false

var _zone_wait: float = 0.0

var _puff: SoftPuff
var _previous: Player.State = Player.State.GROUND
var _near_hinted: bool = false


func setup(island: IslandWorld, traveler: Player, controls: TouchControls) -> void:
	world = island
	player = traveler
	touch = controls


func _ready() -> void:
	settings = GameSettings.new()
	if persist:
		settings.load_file()
		get_tree().set_auto_accept_quit(false)
	pool = WaterBody.new()
	pool.name = "SkyPool"
	pool.position = POOL_AT
	add_child(pool)
	build = BuildSystem.new()
	build.name = "Build"
	build.player = player
	add_child(build)
	fishing = FishingSystem.new()
	fishing.name = "Fishing"
	fishing.player = player
	add_child(fishing)
	fishing.load_spots(world.layout)
	fishing.home_pond = world.pond
	var water: Node = world.get_node_or_null("water")
	if water != null:
		fishing.load_water(water)
	fishing.add_water_disc(pool.global_position, pool.radius - 0.5, "spring")
	for entry: Dictionary in world.isles.rows:
		if entry.has("lake"):
			fishing.add_water_disc(world.isles.center(entry["id"]), float(entry["lake"]["radius"]) - 0.5, "pond")
	var view := FishingView.new()
	view.fishing = fishing
	view.player = player
	add_child(view)
	_puff = SoftPuff.new()
	add_child(_puff)
	var motes := AmbientMotes.new()
	motes.target = player
	add_child(motes)
	sfx = SoftSfx.new()
	add_child(sfx)
	hints = HintBubble.new()
	hints.layer = 3
	add_child(hints)
	hud = GameHud.new()
	hud.player = player
	hud.build = build
	hud.fishing = fishing
	hud.touch = touch
	hud.settings = settings
	add_child(hud)
	hud.overlay_changed.connect(_on_overlay)
	_make_world_extras()
	fishing.sky = sky
	_make_warning()
	_make_exploration()
	instruments = InstrumentPlay.new()
	instruments.name = "Instruments"
	instruments.setup(self)
	add_child(instruments)
	hud.setup_exploration(self)
	gather.dig = dig
	build.pits = dig.pits
	_restore()
	_previous = player.state
	player.state_changed.connect(_on_player_state)
	fishing.phase_changed.connect(_on_fishing_phase)
	fishing.nibble.connect(sfx.play.bind("bite"))
	fishing.escaped.connect(_on_escaped)
	fishing.caught.connect(_on_caught)
	fishing.caught.connect(discovery.catch_fish)
	discovery.discovered.connect(_on_discovered)
	gather.gathered.connect(_on_gathered)
	inventory.held_changed.connect(_on_held_changed)
	player.stranded_changed.connect(_on_stranded)
	player.stuck_changed.connect(_on_stuck)
	hud._settings_panel.export_requested.connect(_on_export)
	hud._settings_panel.import_requested.connect(_on_import)
	hud._settings_panel.import_confirmed.connect(_on_import_confirmed)
	hud._settings_panel.import_cancelled.connect(func() -> void: _incoming = {})
	hud._settings_panel.import_beside.connect(_on_import_beside)
	hud._settings_panel.worlds_requested.connect(_show_worlds)
	hud._settings_panel.world_picked.connect(switch_world)
	hud._settings_panel.cleanup_requested.connect(_show_cleanup)
	hud._settings_panel.cleanup_confirmed.connect(clear_backups)
	player.sky_edge_changed.connect(_on_sky_edge)
	build.changed.connect(request_save)
	build.cut_started.connect(_on_cut_started)
	build.placed_piece.connect(sfx.play.bind("place"))
	build.removed_piece.connect(sfx.play.bind("remove"))
	build.preview_changed.connect(_on_build_preview)
	build.undone.connect(sfx.play.bind("undo"))
	sfx.watch(hud)
	_listen_steps()
	hud.save_requested.connect(request_save)
	settings.changed.connect(_apply_setting)
	for key: String in GameSettings.DEFAULTS:
		_apply_setting(key)
	player.water_splashed.connect(_on_splash)
	player.flapped.connect(sfx.play.bind("wing_open"))
	_hint("move", "%s側滑動走動，另一側看四周。點大鈕跳躍，長按起飛" % ("右" if bool(settings.value("mirrored")) else "左"), "WASD 走動，空白鍵跳躍、長按起飛；B 建造、I 背包、O 設定", 6.0)


func _make_world_extras() -> void:
	audio = AudioDirector.new()
	add_child(audio)
	splash_fx = WaterFx.new()
	splash_fx.follow = player
	add_child(splash_fx)
	for entry: Array in [[POOL_AT + Vector3(0.0, -2.4, 0.0), 9.0, 10, "fish_0"], [POOL_AT + Vector3(0.0, -3.4, 0.0), 6.0, 7, "fish_2"]]:
		var school := FishSchool.new()
		school.player = player
		school.position = entry[0]
		school.reach = entry[1]
		school.count = entry[2]
		school.mesh_path = "res://assets/models/fishing/%s.glb" % entry[3]
		add_child(school)
	var holder: Node = get_parent()
	if holder != null:
		var world_environment := holder.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if world_environment != null and world_environment.environment != null:
			sky = DayWeather.new()
			sky.environment = world_environment.environment.duplicate(true)
			world_environment.environment = sky.environment
			sky.sun = holder.get_node_or_null("Sun") as DirectionalLight3D
			sky.target = player
			sky.clouds = world.cloud_material()
			sky.time_choice = settings.value("time")
			sky.weather_choice = settings.value("weather")
			add_child(sky)
	_place_instrument.call_deferred()


func _place_instrument() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var spawn: Vector3 = world.point("spawn")
	for offset: Vector3 in [Vector3(4.0, 0.0, -3.0), Vector3(-4.0, 0.0, -3.0), Vector3(3.0, 0.0, 4.0), Vector3(-3.0, 0.0, 3.0), Vector3(5.0, 0.0, 1.0)]:
		var from: Vector3 = spawn + offset + Vector3.UP * 4.0
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 10.0, 1)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		var skip: Array[RID] = []
		while not hit.is_empty() and (hit["collider"] as Node).has_meta("piece"):
			skip.append(hit["rid"])
			query.exclude = skip
			hit = get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.9:
			continue
		var at: Vector3 = hit["position"]
		var stand := InstrumentStand.new()
		stand.position = at
		add_child(stand)
		hud.instrument_point = (stand.get_node("SkyLyre") as Node3D).global_position
		return


func _on_overlay() -> void:
	var open: bool = hud.overlay_open()
	fishing.paused = open
	touch.release_all()
	touch.visible = not open
	hints.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
	if open:
		if dig != null:
			dig.cancel()
		hints.visible = false
	else:
		hints.visible = true


func _on_splash(point: Vector3, speed: float) -> void:
	splash_fx.splash(point, speed)
	audio.splash(speed)


func _apply_setting(key: String) -> void:
	var value: Variant = settings.value(key)
	match key:
		"track":
			audio.track_choice = value
		"quality":
			QualityProfile.apply(value, get_viewport(), sky.sun if sky != null else null, sky.environment if sky != null else null)
		"frame_rate":
			QualityProfile.apply_frame_rate(value)
		"camera_distance":
			if follow != null:
				follow.distance_scale = value
		"camera_follow":
			if follow != null:
				follow.follow_strength = value
		"button_scale":
			touch.button_scale = value
		"mirrored":
			touch.mirrored = value
		"sensitivity":
			if follow != null:
				follow.sensitivity = value
		"comfort_camera":
			if follow != null:
				follow.comfort = value
		"invert_pitch":
			player.invert_pitch = value
		"show_hud":
			touch.hud_visible = value
		"music":
			audio.music_volume = value
		"ambience":
			audio.ambience_volume = value
			if stories != null and is_instance_valid(stories.performance):
				stories.performance.volume = float(value)
		"sound":
			audio.sound_volume = value
			if float(value) <= 0.0:
				audio.hush()
			sfx.set_volume(float(value))
			hud.instrument().volume = value
		"time":
			if sky != null:
				sky.time_choice = value
		"weather":
			if sky != null:
				sky.weather_choice = value
		"shadows":
			if sky != null and sky.sun != null:
				sky.sun.shadow_enabled = value
		"show_fps":
			var meter: Node = get_parent().get_node_or_null("Meter") if get_parent() != null else null
			if meter != null:
				meter.visible = value


func _update_surroundings() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var under: bool = false
	if camera != null:
		var body: WaterBody = WaterBody.find(get_tree(), camera.global_position)
		if body != null:
			var line: float = body.level_at(camera.global_position) + (0.12 if sky != null and sky.underwater else -0.12)
			under = camera.global_position.y < line
	if sky != null:
		sky.set_underwater(under)
	var night: bool = sky != null and sky.phase() == "night"
	var zone: String = "home_night" if night else "home_day"
	var at: Vector3 = player.global_position
	var isle: String = world.isles.nearest(at)
	if at.distance_to(POOL_AT) < 45.0 or isle == "wetland":
		zone = "water"
	elif isle == "windland":
		zone = "sky"
	elif isle == "coldland":
		zone = "cold"
	elif isle == "caveland":
		zone = "forest"
	elif at.x < -240.0:
		zone = "forest"
	elif at.y > 45.0:
		zone = "sky"
	audio.set_zone(zone, "underwater" if under else zone)
	audio.duck(hud.instrument().visible)


func _process(delta: float) -> void:
	_feed_blocks()
	_save_wait -= delta
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		_settle()
	var now: int = Time.get_ticks_msec()
	if _asked_since >= 0 and _task == -1 and not save_failed and (now - _asked_last >= SAVE_QUIET or now - _asked_since >= SAVE_LATEST):
		_save_later()
	if _save_wait <= 0.0:
		_save_wait = SAVE_INTERVAL
		if save_failed or dig.water_changed or not _saved_at.is_finite() or player.global_position.distance_to(_saved_at) > SAVE_MOVED:
			_save_later()
	ShaderFeed.send("player_position", player.global_position)
	_zone_wait -= delta
	if _zone_wait <= 0.0:
		_zone_wait = 0.1
		touch.ledge_near = player.can_grab_ledge()
		_update_surroundings()
	if not _near_hinted and touch.hud_visible and hud.context_kind == "fishing" and not fishing.is_busy():
		_near_hinted = true
		_hint("fishing", "走到水邊了，點小魚水袋拋竿", "走到水邊了，按 E 拋竿試試")


func _hint(id: String, touch_text: String, key_text: String, seconds: float = 4.0) -> void:
	hints.show_hint(id, touch_text if DisplayServer.is_touchscreen_available() else key_text, seconds)


func request_save() -> void:
	_asked_last = Time.get_ticks_msec()
	if _asked_since < 0:
		_asked_since = _asked_last


func save() -> bool:
	_settle()
	if not _can_save():
		return not persist
	_feed_blocks()
	var at: Vector3 = player.global_position
	var state: Dictionary = export_world().duplicate(true)
	_asked_since = -1
	dig.water_changed = false
	return _saved(_write_world(save_path, state, snapshot_seconds), state, at)


func _can_save() -> bool:
	if not persist or not _restored:
		return false
	if save_locked:
		save_failed = true
		_save_wait = SAVE_RETRY
		_warning.visible = true
		return false
	return true


func _save_later() -> void:
	_settle()
	if not _can_save():
		_asked_since = -1
		return
	_feed_blocks()
	_task_at = player.global_position
	_task_state = export_world().duplicate(true)
	_asked_since = -1
	_save_wait = SAVE_INTERVAL
	dig.water_changed = false
	var state: Dictionary = _task_state
	var path: String = save_path
	var seconds: float = snapshot_seconds
	var answer: Array[bool] = [false]
	_task_done = answer
	_task = WorkerThreadPool.add_task(func() -> void: answer[0] = _write_world(path, state, seconds), false, "save world")


func _settle() -> void:
	if _task == -1:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var state: Dictionary = _task_state
	_task_state = {}
	_saved(_task_done[0], state, _task_at)


static func _write_world(path: String, state: Dictionary, seconds: float) -> bool:
	if not SaveStore.save_to(path, state):
		return false
	SaveStore.snapshot(path, seconds)
	return true


func _saved(done: bool, state: Dictionary, at: Vector3) -> bool:
	if done:
		_raw = state
		_saved_at = at
		_wrote_at = Time.get_ticks_msec()
		_told = false
		if save_failed:
			hud.toast("已恢復保存", 2.4, "save_verify")
	else:
		dig.water_changed = true
	save_failed = not done
	_save_wait = SAVE_INTERVAL if done else SAVE_RETRY
	_warning.visible = save_failed
	if save_failed and not _told and hud._menu != null and not hud._menu.visible:
		_told = true
		_ask_leave.call_deferred()
	return done


func _ask_leave() -> void:
	if not save_failed or has_node("SaveAsk"):
		return
	var dialog := ConfirmationDialog.new()
	dialog.name = "SaveAsk"
	dialog.title = "尚未保存"
	dialog.dialog_text = SAVE_ASK
	dialog.ok_button_text = "離開遊戲"
	dialog.cancel_button_text = "繼續遊玩"
	var retry: Button = dialog.add_button("重試保存", true, "retry")
	retry.custom_minimum_size.y = 72.0
	dialog.get_ok_button().custom_minimum_size.y = 72.0
	dialog.get_cancel_button().custom_minimum_size.y = 72.0
	dialog.dialog_autowrap = true
	dialog.theme = SoftTheme.theme()
	dialog.min_size = Vector2i(680, 300)
	dialog.exclusive = false
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		save()
		hud._menu._quit())
	dialog.custom_action.connect(func(_action: StringName) -> void:
		if save():
			dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func export_world() -> Dictionary:
	var at: Vector3 = dig.resting_at()
	var state: Dictionary = _raw.duplicate(true)
	for block: Node in _blocks():
		state[block.save_key()] = block.export_state()
	state.merge(SaveKeep.merged(_core_state(), _kept), true)
	var traveler: Dictionary = state.get("player") if state.get("player") is Dictionary else {}
	traveler.merge({"x": at.x, "y": at.y, "z": at.z, "yaw": player.visual.global_rotation.y, "air": player.is_flying()}, true)
	state["player"] = traveler
	state["version"] = SaveStore.VERSION
	state["saved_at"] = Time.get_unix_time_from_system()
	var packs: Dictionary = state.get("story_packs", {}) if state.get("story_packs") is Dictionary else {}
	for id: String in stories.registry.packs:
		packs[id] = stories.registry.packs[id]["version"]
	state["story_packs"] = packs
	if not state.get("world_id") is String or (state["world_id"] as String).is_empty():
		state["world_id"] = Crypto.new().generate_random_bytes(16).hex_encode()
	return state


func _core_state() -> Dictionary:
	return {"build": build.export_state(), "fish": fishing.bag, "home_fish": fishing.export_home(), "hints": hints.export_seen(), "discovery": discovery.export_state(), "inventory": inventory.export_state(), "gather": gather.export_state(), "stories": stories.export_state(), "dig": dig.export_state()}


func _blocks() -> Array[Node]:
	var found: Array[Node] = []
	var taken: Dictionary = {}
	for node: Node in get_tree().get_nodes_in_group(SAVE_BLOCK):
		if node.is_queued_for_deletion() or not node.is_node_ready():
			continue
		var key: String = node.save_key()
		if key.is_empty() or key in CORE_KEYS or taken.has(key):
			if not _fed.has(node.get_instance_id()):
				_fed[node.get_instance_id()] = true
				push_error("save_block key unusable: " + key)
			continue
		taken[key] = true
		found.append(node)
	return found


func _feed_blocks() -> void:
	if not _restored:
		return
	for block: Node in _blocks():
		var id: int = block.get_instance_id()
		if _fed.has(id):
			continue
		_fed[id] = true
		if _raw.has(block.save_key()):
			var data: Variant = _raw[block.save_key()]
			block.import_state(data.duplicate(true) if data is Dictionary or data is Array else data)


func stock_home(id: String) -> bool:
	if not fishing.stock_home(id):
		return false
	sfx.play("escape")
	request_save()
	return true


func travel(id: String) -> bool:
	if id not in travel_points.open_ids():
		return false
	fishing.cancel()
	build.set_active(false)
	land_safely(travel_points.point_of(id))
	request_save()
	return true


func _make_exploration() -> void:
	discovery = DiscoveryLog.new()
	discovery.name = "Discovery"
	discovery.setup(world, player)
	discovery.wildlife_source = _wildlife
	build.laid.connect(_calm_wildlife)
	add_child(discovery)
	travel_points = TravelPoints.new()
	travel_points.name = "TravelPoints"
	travel_points.log = discovery
	add_child(travel_points)
	gather = GatherSystem.new()
	gather.name = "Gather"
	gather.player = player
	gather.inventory = inventory
	gather.places = discovery.places
	add_child(gather)
	stories = StorySystem.new()
	stories.name = "Stories"
	stories.setup(self)
	add_child(stories)
	stories.changed.connect(request_save)
	dig = DigSystem.new()
	dig.name = "Dig"
	dig.setup(self)
	add_child(dig)
	dig.pits.settled.connect(_calm_wildlife)
	dig.pits.settled.connect(build.refit_feet)
	life = LifeSystem.new()
	life.setup(self)
	add_child(life)
	shape = ShapeIsle.new()
	shape.name = "ShapeIsle"
	shape.setup(self)
	add_child(shape)


func _calm_wildlife() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var wildlife: Wildlife = _wildlife() if is_inside_tree() else null
	if wildlife != null:
		wildlife.recheck()
	if life != null and life.companions != null:
		life.companions.make_way()


func _wildlife() -> Wildlife:
	var holder: MilestoneOne = get_parent() as MilestoneOne
	return holder.scenery.wildlife if holder != null and holder.scenery != null else null


func _on_discovered(_id: String, title: String) -> void:
	hud.toast("發現：" + title)
	request_save()


func _on_gathered(kind: String) -> void:
	sfx.play("catch")
	hud.toast("撿到%s，收進背包了" % ItemCatalog.label(kind), 1.6)
	request_save()


func _on_held_changed(_id: String) -> void:
	request_save()


func _on_stranded(stage: Player.Stranded) -> void:
	if stage == Player.Stranded.CAUGHT:
		hud.toast("雲接住你了。可以自己飛，也可以回到平台", 4.0)
	hud.show_return(stage)


func return_to_safety() -> void:
	fishing.cancel()
	build.cancel()
	land_safely(world.point("spawn"))


func land_safely(at: Vector3) -> bool:
	var spot: Vector3 = SafeSpot.find(player, at)
	if spot.is_finite():
		_place_player(spot, player.visual.global_rotation.y, false)
		return true
	_place_player(SafeSpot.above(player, at), player.visual.global_rotation.y, true)
	hud.toast("降落點被擋住了，先停在上方，可以自己找地方降落", 4.0)
	return false


func _on_stuck(stuck: bool) -> void:
	if stuck:
		hud.toast("好像卡住了，可以按「回到平台」", 4.0)
		hud.show_return(Player.Stranded.CAUGHT)
	else:
		hud.show_return(player.stranded)


func _on_export() -> void:
	if save_locked:
		hud._settings_panel.show_notice(LOCKED_TRANSFER)
		return
	_pick_file(true, SaveTransfer.suggested_name(), export_to, "無法開啟儲存位置選擇器。")


func _pick_file(save_mode: bool, suggested: String, done: Callable, failed: String) -> void:
	if _picking:
		return
	_picking = true
	if not SaveTransfer.pick(save_mode, suggested, _on_picked.bind(done)):
		_picking = false
		hud._settings_panel.show_notice(failed)


func _on_picked(path: String, done: Callable) -> void:
	_picking = false
	done.call_deferred(path)


func export_to(path: String) -> bool:
	if path.is_empty():
		return false
	if not path.begins_with(SaveTransfer.URI):
		var target: String = ProjectSettings.globalize_path(path).simplify_path().to_lower()
		var main: String = ProjectSettings.globalize_path(main_path).simplify_path().to_lower()
		var live: String = ProjectSettings.globalize_path(save_path).simplify_path().to_lower()
		if target in [main, live] or target.begins_with(main + ".") or target.begins_with(live + ".") or target.begins_with(WorldShelf.folder(main) + "/"):
			hud._settings_panel.show_notice("這個位置用來保存遊戲中的世界，請另選備份檔名。")
			return false
	if not persist or save_locked or not save():
		hud._settings_panel.show_notice(LOCKED_TRANSFER if save_locked else "目前的世界尚未成功保存，沒有匯出。")
		return false
	var problem: String = SaveTransfer.write_world(path, _raw)
	hud._settings_panel.show_notice("已匯出，內容檢查無誤。" if problem.is_empty() else problem, "save_verify" if problem.is_empty() else "save_error")
	return problem.is_empty()


func _on_import() -> void:
	if save_locked:
		hud._settings_panel.show_notice(LOCKED_TRANSFER)
		return
	_pick_file(false, "", import_from, "無法開啟檔案選擇器。")


func import_from(path: String) -> bool:
	_incoming = {}
	if path.is_empty() or not persist or save_locked:
		return false
	var found: Dictionary = SaveTransfer.read_world(path)
	if found["error"] != "":
		hud._settings_panel._ask(false)
		hud._settings_panel.show_notice(found["error"], "save_version" if found["error"] == SaveTransfer.NEWER else "save_error")
		return false
	var missing: int = 0
	for id: String in found["info"]["story_packs"]:
		if not stories.registry.packs.has(id):
			missing += 1
	found["info"]["missing"] = missing
	found["info"]["name"] = WorldShelf.name_of(found["world"])
	found["info"]["twin"] = WorldShelf.twin(main_path, found["info"]["world_id"])
	hud._settings_panel.ask_import(found["info"])
	_incoming = found["world"]
	return true


func _on_import_confirmed() -> void:
	if _incoming.is_empty() or not persist:
		return
	if not save():
		hud._settings_panel.show_notice(SaveTransfer.KEEP_FAILED)
		return
	var problem: String = SaveTransfer.replace_save(save_path, WorldShelf.fitted(main_path, save_path, _incoming, _raw))
	_incoming = {}
	if not problem.is_empty():
		hud._settings_panel.show_notice(problem)
		return
	persist = false
	world_replaced.emit()


func _on_import_beside() -> void:
	if _incoming.is_empty() or not persist:
		return
	var world_data: Dictionary = _incoming
	_incoming = {}
	var made: Dictionary = WorldShelf.add(main_path, world_data)
	if made["error"] != "":
		hud._settings_panel.show_notice(made["error"])
		return
	_show_worlds(made["path"])
	hud._settings_panel.show_notice("已另存為新世界", "save_verify")


func _show_worlds(focus_path: String = "") -> void:
	_settle()
	var rows: Array[Dictionary] = WorldShelf.rows(main_path)
	for row: Dictionary in rows:
		row["active"] = row["path"] == save_path
	rows.append_array(WorldShelf.archives(main_path))
	hud._settings_panel.show_worlds(rows, focus_path)


func switch_world(path: String) -> bool:
	if not persist or path == save_path:
		return false
	if not save_locked and not save():
		hud._settings_panel.show_notice("目前的世界尚未保存，沒有切換")
		return false
	if path.get_file().contains(WorldShelf.ARCHIVE_TAG):
		var made: Dictionary = WorldShelf.revive(main_path, path)
		if made["error"] != "":
			hud._settings_panel.show_notice("無法還原這份備份，目前的世界沒有變動")
			return false
		path = made["path"]
	if not WorldShelf.activate(main_path, path):
		hud._settings_panel.show_notice("無法切換到這個世界")
		return false
	persist = false
	world_replaced.emit()
	return true


func _show_cleanup() -> void:
	_settle()
	hud._settings_panel.show_cleanup(SaveCleanup.scan(main_path))


func clear_backups(kind: String, agreed: Array) -> void:
	var done: Dictionary = SaveCleanup.clear(main_path, kind, agreed)
	_show_cleanup()
	var kept: String = "，%d 個未清除" % done["kept"] if done["kept"] > 0 else ""
	hud._settings_panel.show_notice("已清除 %d 個%s" % [done["removed"], kept], "save_verify" if done["kept"] == 0 else "save_error")


func _on_sky_edge(near: bool) -> void:
	if near:
		hud.toast("已到高空邊界", 2.4, "wind_limit")


func _on_cut_started(at: Vector3) -> void:
	if follow == null:
		return
	var way: Vector3 = at - player.global_position
	var toward: float = atan2(-way.x, -way.z)
	if Vector2(way.x, way.z).length() < 0.1 or absf(wrapf(follow.yaw - toward, -PI, PI)) >= CUT_VIEW:
		return
	var goal: float = follow.yaw + wrapf(toward - CUT_VIEW - follow.yaw, -PI, PI)
	create_tween().tween_property(follow, "yaw", goal, 0.35).set_trans(Tween.TRANS_SINE)


func _place_player(at: Vector3, yaw: float, air: bool) -> void:
	if dig != null:
		dig.cancel()
		dig.forget_rest()
	player.intent.release_all()
	player.clear_stranded()
	player.velocity = Vector3.ZERO
	player._set_state(Player.State.GROUND)
	player.global_position = at
	player.visual.global_rotation.y = yaw
	player.reset_physics_interpolation()
	if air:
		player._begin_takeoff()
	if follow != null:
		follow.snap()


func _make_warning() -> void:
	_warning = CanvasLayer.new()
	_warning.name = "SaveWarning"
	_warning.layer = 5
	_warning.visible = false
	var icon := SoftTheme.stamp("save_space", 48)
	icon.name = "Icon"
	icon.position = Vector2(122.0, 94.0)
	_warning.add_child(icon)
	var label := Label.new()
	label.name = "Text"
	label.text = SAVE_WARNING
	label.theme = SoftTheme.theme()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", SoftTheme.PAPER)
	label.add_theme_color_override("font_outline_color", SoftTheme.COCOA)
	label.add_theme_constant_override("outline_size", 8)
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = 180.0
	label.offset_right = -180.0
	label.offset_top = 96.0
	_warning.add_child(label)
	add_child(_warning)


func _restore_player(data: Variant) -> void:
	if not data is Dictionary:
		return
	var row: Dictionary = data
	var at := Vector3(Garden.number(row.get("x"), INF), Garden.number(row.get("y"), INF), Garden.number(row.get("z"), INF))
	if not at.is_finite() or at.y <= player.soft_floor - SOFT_EDGE or at.y > player.sky_limit * 2.0 or Vector2(at.x, at.z).length() > player.world_radius + SOFT_EDGE:
		return
	_saved_at = at
	var air: bool = row.get("air") is bool and row["air"]
	_place_player(at if air else at + Vector3.UP * 0.05, fposmod(Garden.number(row.get("yaw"), 0.0), TAU), air)
	if air:
		player._enter_closed()


func _restore() -> void:
	if not persist:
		return
	var report: Dictionary = SaveStore.open(save_path)
	load_source = report["source"]
	if load_source == SaveStore.Source.NEWER:
		_lock(SAVE_LOCKED)
	elif not bool(report["safe"]):
		_lock(SAVE_UNSAFE)
	var data: Dictionary = {}
	if load_source != SaveStore.Source.NEWER:
		data = report["data"]
	if not data.is_empty() and SaveStore.version_of(data) < SaveStore.VERSION:
		if SaveStore.keep_copy(report["path"], "v%d" % SaveStore.version_of(data)).is_empty():
			_lock(SAVE_UNSAFE)
		data = SaveStore.migrate(data)
	var hurt: bool = not SaveTransfer._fields_ok(data, false) or (data.has("islands") and not ShapeIsle.sound(data["islands"]))
	if hurt and SaveStore.keep_copy(report["path"], "damaged").is_empty():
		_lock(SAVE_UNSAFE)
	_raw = data
	_restore_core(data)
	_restored = true
	_feed_blocks()
	if save_locked:
		return
	if load_source == SaveStore.Source.LOST:
		_announce(SAVE_LOST)
	elif hurt:
		_announce(SAVE_PARTIAL)
	elif load_source == SaveStore.Source.BACKUP or load_source == SaveStore.Source.SNAPSHOT:
		_announce(SAVE_BACKUP)


func _restore_core(data: Dictionary) -> void:
	var pieces: Variant = data.get("build", [])
	if pieces is Array:
		build.import_state(pieces)
	var fish: Variant = data.get("fish", {})
	if fish is Dictionary:
		for id: Variant in (fish as Dictionary):
			if fish[id] is int or fish[id] is float:
				fishing.bag[str(id)] = int(fish[id])
	fishing.restore_home(data.get("home_fish", {}))
	var seen: Variant = data.get("hints", [])
	if seen is Array:
		hints.import_seen(seen)
	discovery.import_state(data.get("discovery", {}))
	var kept: Variant = data.get("inventory", {})
	inventory.import_state(kept if kept is Dictionary else {})
	gather.import_state(data.get("gather", {}))
	stories.import_state(data.get("stories", {}))
	dig.import_state(data.get("dig", {}))
	var left: Variant = SaveKeep.leftover(data, _core_state())
	_kept = {}
	if left is Dictionary:
		for key: String in _core_state():
			if (left as Dictionary).has(key) and key != "build":
				_kept[key] = left[key]
		if not SaveTransfer._fields_ok(SaveKeep.merged(_core_state(), _kept), false):
			_kept = {}
	_restore_player(data.get("player"))
	dig.lift_player()


func _lock(text: String) -> void:
	save_locked = true
	save_failed = true
	(_warning.get_node("Text") as Label).text = text
	(_warning.get_node("Icon") as TextureRect).texture = SoftTheme.glyph("save_version" if load_source == SaveStore.Source.NEWER else "save_error")
	_warning.visible = true


func _announce(text: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.name = "SaveNotice"
	dialog.title = "存檔"
	dialog.dialog_text = text
	dialog.ok_button_text = "知道了"
	SoftTheme.captioned(dialog.get_ok_button(), "save_recover" if text == SAVE_BACKUP else "save_error", 36)
	dialog.dialog_autowrap = true
	dialog.theme = SoftTheme.theme()
	dialog.min_size = Vector2i(560, 220)
	dialog.exclusive = false
	add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered.call_deferred()


func _on_player_state(state: Player.State) -> void:
	var from: Player.State = _previous
	_previous = state
	var was_grounded: bool = from == Player.State.GROUND or from == Player.State.JUMP
	match state:
		Player.State.JUMP:
			if player.velocity.y > 1.0:
				sfx.play("jump")
		Player.State.GROUND:
			if from != Player.State.GROUND:
				sfx.play("land")
				_puff.burst(player.global_position + Vector3.UP * 0.1)
		Player.State.CLOSED_MOVE:
			if was_grounded:
				sfx.play("takeoff")
				_puff.burst(player.global_position + Vector3.UP * 0.1)
				_hint("glide", "長按大鈕上升，按住往下滑下降，放開懸停。直式開關往上滑展開斗篷", "空白鍵上升、C 下降，放開懸停。按 F 展開斗篷", 5.0)
			elif from == Player.State.OPEN_WING:
				sfx.play("wing_close")
		Player.State.OPEN_WING:
			sfx.play("wing_open")
			_puff.burst(player.global_position + Vector3.UP * 0.9)
			var ways: Array = ["俯衝", "爬升"] if player.invert_pitch else ["爬升", "俯衝"]
			_hint("thrust", "長按大鈕往前飛，放開懸停。滑動轉彎，上推%s、下拉%s" % ways, "長按空白鍵往前飛，放開懸停。W %s、S %s；F 收合斗篷" % ways, 5.0)


func _listen_steps() -> void:
	for rig: Node in player.find_children("*", "", true, false):
		if rig is TravelerRig and not (rig as TravelerRig).stepped.is_connected(_on_stepped):
			(rig as TravelerRig).stepped.connect(_on_stepped)
	var water: Node = world.get_node_or_null("water")
	for sheet: Node in water.find_children("brook*", "MeshInstance3D", true, false) if water != null else []:
		_brooks.append((sheet as MeshInstance3D).global_transform * (sheet as MeshInstance3D).mesh.get_aabb())
	var listed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/world_m1/paved.json"))
	if listed is Array:
		for code: Variant in listed:
			_paved[int(code)] = true


func _on_stepped(run: float) -> void:
	sfx.step(surface_at(player.global_position), run)


func surface_at(at: Vector3) -> String:
	var water: WaterBody = WaterBody.find(get_tree(), at)
	if water != null and water.level_at(at) > at.y + 0.04:
		return "water"
	for brook: AABB in _brooks:
		if at.y < brook.end.y - 0.04 and at.y > brook.end.y - 2.0 and Rect2(brook.position.x, brook.position.z, brook.size.x, brook.size.z).has_point(Vector2(at.x, at.z)):
			return "water"
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 0.6, 1, [player.get_rid()]))
	if hit.is_empty():
		return "grass"
	var ground: Node = hit["collider"]
	if ground.has_meta("piece"):
		return "stone" if str(ground.get_meta("piece")).contains("stone") else "wood"
	if ground is StaticBody3D and str(ground.get_path()).contains("CoreRoom") or (hit["normal"] as Vector3).y < 0.8:
		return "stone"
	if _paved.has((floori(at.x * 4.0) + 1024) * 4096 + floori(at.z * 4.0) + 1024):
		return "stone"
	if at.distance_to(world.isles.center("coldland")) < float(world.isles.row("coldland")["radius"]) * 1.2:
		return "snow"
	return "grass"


func _on_fishing_phase(phase: FishingSystem.Phase) -> void:
	if phase == FishingSystem.Phase.CASTING:
		sfx.play("cast")
	elif phase == FishingSystem.Phase.REELING:
		sfx.play("reel")


func _on_escaped() -> void:
	sfx.play("escape")
	hud.toast("小魚游走了，再拋一次就好")


func _on_caught(_species: Dictionary) -> void:
	sfx.play("catch")


func _on_build_preview() -> void:
	if build.active:
		_hint("build", "點地面選位置，再點有勾號的木板放下", "點一下地面決定位置，按 Enter 放置；R 旋轉、X 取消", 5.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not is_node_ready():
			return
		if not persist or save():
			get_tree().quit()
		elif hud != null and hud._menu != null:
			hud.show_menu()
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_picking = false
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_node_ready() and (_asked_since >= 0 or _task != -1 or save_failed or Time.get_ticks_msec() - _wrote_at > SAVE_REST):
			save()
