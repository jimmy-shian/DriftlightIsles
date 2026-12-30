class_name LabScene
extends Node3D

const SAVE: String = "user://island_lab.json"
const HELP: String = "1 挖　2 填　V 切島　Y 融合　3 加水　9 排水　4 橋　5 繩　L 連接　U 解除　J 放石塊　R 收回建物\n6 快照　7 預覽　8 還原　Z 復原　X 重做　H 駕駛　方向鍵 前後轉向　PgUp／PgDn 升降　G 出航　Backspace 停駐　T 漂移\nM 航圖　Tab 選島　K 核心　N 日夜　O 面向天體　P 登陸　F5 存　F9 讀"
const Chart := preload("res://scripts/lab/lab_chart.gd")
const Buttons := preload("res://scripts/lab/lab_panel.gd")
const SKY_AT: Vector3 = Vector3(-1488.0, 720.0, -1728.0)
const SKY_RADIUS: float = 120.0
const SKY_NEAR: float = 30.0
const DIG: float = 2.2
const DENT: float = 2.4
const BLOCK: String = "raw_stone"
const BLOCK_UNITS: int = 255
const KEYS: Dictionary = {
	KEY_1: "cut", KEY_2: "fill", KEY_3: "water", KEY_4: "bridge", KEY_5: "rope", KEY_6: "snapshot", KEY_7: "preview", KEY_8: "restore",
	KEY_9: "spill", KEY_Z: "undo", KEY_X: "redo", KEY_H: "helm", KEY_G: "sail", KEY_BACKSPACE: "anchor", KEY_T: "drift", KEY_L: "link",
	KEY_U: "untie", KEY_V: "separate", KEY_Y: "fuse", KEY_K: "core", KEY_N: "hour", KEY_O: "orbit", KEY_P: "land", KEY_J: "block",
	KEY_R: "reclaim", KEY_M: "chart", KEY_TAB: "cycle", KEY_ESCAPE: "close", KEY_F5: "save", KEY_F9: "load",
}
const CHANGES: Array[String] = ["cut", "fill", "water", "spill", "bridge", "rope", "link", "untie", "separate", "fuse", "snapshot", "undo", "redo", "load", "close"]

var world: LabWorld
var driving: bool = false
var note: String = ""
var chart := Chart.new()
var panel := Buttons.new()
var sky: LabSkyBody
var weather: DayWeather
var _preview: Dictionary = {}
var _preview_title: String = ""

@onready var player: Player = $Player
@onready var follow: FollowCamera = $FollowCamera
@onready var desktop: DesktopControls = $DesktopControls
@onready var board: Label = $Board/Label


func _ready() -> void:
	world = LabWorld.new()
	world.name = "LabWorld"
	add_child(world)
	var home: LabIsland = world.found("home", LabVolume.island(7, 24.0, 12.0, 3.0, Vector4(-9, 4, 7, 4)), LabSpace.far(0, 0, 0))
	world.found("isle", LabVolume.island(9, 13.0, 8.0), LabSpace.far(48, 2, 6))
	world.found("tow", LabVolume.island(11, 10.0, 6.0), LabSpace.far(-4, 0, 48))
	world.found("far", LabVolume.island(13, 16.0, 9.0), LabSpace.far(30, 10, -190))
	world.helm.take("home")
	chart.world = world
	$Board.add_child(panel)
	panel.pressed.connect(act)
	$Board.add_child(chart)
	chart.picked.connect(_sail)
	world.helm.arrived.connect(func() -> void: note = "已抵達目的地")
	world.helm.stopped.connect(func() -> void: note = "已中止自動航行")
	world.finish_meshes()
	_hut(home, Vector3(9, 0, 9))
	var bowl: float = home.volume.top_at(Vector3(-9, 0, 4))
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			home.water.pour(home.volume.to_cell(Vector3(x - 9, bowl + 1.0, z + 4)), 2200)
	player.global_position = home.to_scene(Vector3(0, home.volume.top_at(Vector3(0, 0, 8)) + 0.2, 8))
	world.ride(player)
	desktop.intent = player.intent
	player.state_changed.connect(func(_state: int) -> void: desktop.set_flight(player.is_flying(), player.state == Player.State.OPEN_WING))
	world.rider_turned.connect(func(_node: Node3D, by: float) -> void: follow.yaw = wrapf(follow.yaw + by, -PI, PI))
	world.recentered.connect(func(by: Vector3) -> void: follow.global_position -= by)
	world.island_split.connect(func(_parent: String, _child: String) -> void: note = "切成兩座島")
	world.said.connect(func(text: String) -> void: note = text)
	var rig := TravelerRig.new()
	rig.player = player
	var turned := Node3D.new()
	turned.name = "body"
	turned.rotation.y = PI
	turned.add_child(rig)
	player.visual.add_child(turned)
	follow.snap()
	world.history.take("起點", "home")
	world.settle.slumped.connect(func(_id: String, _columns: int) -> void: note = "地面塌落")
	world.settle.stranded.connect(func(_key: String) -> void: note = "建物失去地面，按 R 收回背包")
	_make_sky()


func _make_sky() -> void:
	weather = DayWeather.new()
	weather.name = "Weather"
	var holder: WorldEnvironment = $WorldEnvironment
	weather.environment = holder.environment.duplicate(true)
	holder.environment = weather.environment
	weather.sun = $Sun
	weather.target = player
	weather.time_choice = "day"
	weather.weather_choice = "clear"
	add_child(weather)
	sky = LabSkyBody.new()
	sky.name = "SkyBody"
	add_child(sky)
	sky.setup(world.space, LabSpace.far(SKY_AT.x, SKY_AT.y, SKY_AT.z), SKY_RADIUS, 11)
	sky.first_reached.connect(func() -> void: note = "已登上天體，可隨時返回")
	world.sky_body = sky
	world.weather = weather
	player.sky_open = true
	(follow.get_node("Camera3D") as Camera3D).far = sky.view_far


func _hut(land: LabIsland, at: Vector3) -> void:
	at.y = land.volume.top_at(at) - 0.3
	world.put_prop(land, "hut:walls", {"kind": "wood", "group": "hut", "at": at, "size": Vector3(3.4, 2.4, 3.0)}, false)
	world.put_prop(land, "hut:roof", {"kind": "wood", "group": "hut", "at": at + Vector3.UP * 2.4, "size": Vector3(4.0, 0.5, 3.6), "tint": Color(0.62, 0.50, 0.44)}, false)


func _physics_process(_delta: float) -> void:
	world.recenter(player.global_position)
	if player.is_on_floor() and on_sky():
		sky.touched(player.global_position)
	if driving and not world.helm.is_sailing():
		world.helm.throttle = Input.get_axis(&"ui_down", &"ui_up")
		world.helm.turn = Input.get_axis(&"ui_left", &"ui_right")
		world.helm.climb = Input.get_axis(&"ui_page_down", &"ui_page_up")
	var destination: String = chart.title(chart.selected)
	if world.helm.is_sailing():
		destination += "　航向" + chart.title(world.helm.target_island)
	board.text = "%s\n島 %d　步進 %.2f ms　挖 %.2f ms　分島 %.1f ms　土 %d　目的島 %s\n%s" % [HELP, world.islands.size(), world.step_ms, world.edit_ms, world.split_ms, _earth(), destination, note]


func _earth() -> int:
	var total: int = 0
	for kind: int in world.store:
		total += int(world.store[kind])
	return roundi(total / LabWorld.UNIT)


func _aim() -> Vector3:
	var ahead: Vector3 = Basis(Vector3.UP, player.visual.global_rotation.y) * Vector3.FORWARD
	return player.global_position + ahead * 2.6


func on_sky() -> bool:
	return sky != null and player.global_position.distance_to(world.space.to_scene(sky.place)) < SKY_RADIUS + SKY_NEAR


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event
	if not key.pressed or key.echo or not KEYS.has(key.physical_keycode):
		return
	act(KEYS[key.physical_keycode])


func act(action: String) -> void:
	if action in CHANGES:
		if not _preview.is_empty():
			note = "已取消預覽"
		_preview = {}
	match action:
		"cut":
			_cut()
		"fill":
			_lay()
		"separate":
			_separate()
		"fuse":
			_fuse()
		"water":
			_wet(4000)
		"spill":
			_wet(-4000)
		"bridge":
			_tie(LabLinks.BRIDGE, "isle")
		"rope":
			_tie(LabLinks.ROPE, "tow")
		"link":
			_link()
		"untie":
			_untie()
		"block":
			_block()
		"reclaim":
			_reclaim()
		"snapshot":
			note = "已記下快照" if world.history.take("我的快照", "home") else "無法建立快照"
		"preview":
			_preview_title = "我的快照" if world.history.snapshots.has("我的快照") else "起點"
			var plan: Dictionary = world.history.preview(_preview_title)
			_preview = plan if plan["refuse"] == "" else {}
			note = _tell(plan)
		"restore":
			if _preview.is_empty():
				note = "請先按 7 預覽還原範圍"
				return
			var result: Dictionary = world.history.restore(_preview_title, false, true, _preview)
			_preview = {}
			note = "已還原，按 Z 可以取消" if result["refuse"] == "" else result["refuse"]
		"undo":
			note = world.history.undo()
		"redo":
			note = world.history.redo()
		"helm":
			_drive(not driving)
		"chart":
			chart.visible = not chart.visible
		"close":
			chart.hide()
		"cycle":
			chart.cycle()
		"sail":
			_sail(chart.selected)
		"anchor":
			world.helm.cancel()
			if world.helm.home != "":
				world.links.group_of(world.helm.home)["drift"] = Vector3.ZERO
			driving = false
			note = "已停止駕駛"
		"drift":
			world.helm.release()
			driving = false
			note = "漂移中"
		"core":
			_go_core()
		"hour":
			weather.time_choice = "day" if weather.time_choice == "night" else "night"
			panel.set_night(weather.time_choice == "night")
		"orbit":
			_face_sky()
		"land":
			_land()
		"save":
			var written: int = world.save_to(SAVE)
			note = "已存 %d 位元組" % written if written > 0 else "存檔失敗"
		"load":
			if not FileAccess.file_exists(SAVE) or not world.load_from(SAVE):
				note = "沒有可讀取的存檔"
				return
			driving = false
			if world.helm.is_sailing():
				chart.selected = world.helm.target_island
			note = "已讀回"
	panel.mark("helm", driving)


func _drive(on: bool) -> void:
	world.helm.cancel()
	if on and world.helm.home == "":
		world.helm.take("home")
	driving = on
	note = "駕駛中" if on else ""


func _cut() -> void:
	if not on_sky():
		world.dig(_aim(), DIG)
		return
	var id: String = sky.nearest_piece(_aim(), 1.6)
	if id != "":
		sky.unbuild(id)
		world.earn({LabVolume.STONE: BLOCK_UNITS})
		note = "收回石塊"
		return
	var made: Dictionary = sky.dig(_aim(), DENT)
	world.earn({LabVolume.SAND: made["units"]})
	note = made["refuse"]


func _lay() -> void:
	for kind: int in world.store:
		if int(world.store[kind]) <= 0:
			continue
		if not on_sky():
			world.fill(_aim(), 2.0, kind)
			return
		var made: Dictionary = sky.fill(_aim(), DENT, world.store[kind])
		note = made["refuse"]
		if made["units"] > 0:
			world.pay({kind: made["units"]})
			return
	if on_sky() and note == "":
		note = "沒有材料"


func _block() -> void:
	if not on_sky():
		note = "登上天體後才能放石塊"
		return
	for kind: int in world.store:
		if int(world.store[kind]) >= BLOCK_UNITS:
			var made: Dictionary = sky.build(BLOCK, _aim(), player.visual.global_rotation.y)
			note = made["refuse"]
			if made["id"] != "":
				world.pay({kind: BLOCK_UNITS})
			return
	note = "沒有材料"


func _separate() -> void:
	var land: LabIsland = _under()
	if land == null:
		note = "站在島上才能切割"
		return
	var ahead: Vector3 = Basis(Vector3.UP, player.visual.global_rotation.y) * Vector3.FORWARD
	var before: int = world.islands.size()
	world.sever(land, player.global_position + ahead * 4.0, ahead.cross(Vector3.UP))
	if world.islands.size() == before:
		note = "沒有切成兩島"


func _fuse() -> void:
	var land: LabIsland = _under()
	var other: LabIsland = _closest_to(land)
	if other == null or not world.growth.hurry(land.id, other.id):
		note = "靠近另一座島並停穩後才能融合"
		return
	note = "開始融合"


func _closest_to(land: LabIsland) -> LabIsland:
	var best: float = INF
	var found: LabIsland = null
	if land == null:
		return null
	for id: String in world.islands:
		var other: LabIsland = world.island(id)
		var gap: float = other.to_scene(other.middle).distance_to(land.to_scene(land.middle)) - other.reach
		if other != land and gap < best:
			best = gap
			found = other
	return found


func _wet(amount: int) -> void:
	var land: LabIsland = _under()
	if land == null:
		return
	if amount > 0:
		land.water.pour(land.volume.to_cell(land.to_island(_aim() + Vector3.UP * 2.0)), amount)
		return
	var local: Vector3 = land.to_island(_aim())
	var level: float = land.water.level_at(local)
	if is_nan(level):
		note = "這裡沒有水"
		return
	var left: int = -amount
	var cell: Vector3i = land.volume.to_cell(Vector3(local.x, level, local.z))
	for drop: int in 8:
		left -= land.water.take(cell + Vector3i.DOWN * drop, left)
	world.sky_water += -amount - left
	note = "排掉 %.1f m³ 水" % (float(-amount - left) / LabWater.FULL)


func _link() -> void:
	var id: String = chart.selected
	if not world.islands.has(id) or world.helm.convoy().has(id):
		note = "請按 Tab 改選目的島"
		return
	var ends: Array[Vector3] = world.growth.closest(world.island("home"), world.island(id))
	if ends.is_empty() or ends[0].distance_to(ends[1]) > 60.0:
		note = "距離太遠"
		return
	_tie(LabLinks.BRIDGE if ends[0].distance_to(ends[1]) < 30.0 else LabLinks.ROPE, id)
	note = "已連接" + chart.title(id)


func _untie() -> void:
	var best: float = INF
	var found: String = ""
	for id: String in world.links.links:
		var link: Dictionary = world.links.links[id]
		for side: String in ["a", "b"]:
			var gap: float = world.island(link[side]).to_scene(link["at_" + side]).distance_to(player.global_position)
			if gap < best:
				best = gap
				found = id
	if found == "":
		note = "沒有可解除的連接"
		return
	world.links.untie(found)
	note = "已解除連接"


func _reclaim() -> void:
	if world.settle.adrift.is_empty():
		note = "沒有需要收回的建物"
		return
	note = "收回 %d 件" % world.settle.reclaim(world.settle.adrift.keys()[0])


func _go_core() -> void:
	var land: LabIsland = world.island("home")
	if land == null or not land.core_at.is_finite():
		note = "找不到核心"
		return
	_put_player(world.lifted(land, land.core_at + Vector3(2.4, 0.3, 0.0)))
	note = "已回到核心"


func _face_sky() -> void:
	var way: Vector3 = world.space.to_scene(sky.place) - player.global_position
	follow.yaw = atan2(-way.x, -way.z)
	player.visual.global_rotation.y = follow.yaw
	note = "天體距離 %d m" % roundi(way.length() - SKY_RADIUS)


func _land() -> void:
	var spot: Dictionary = sky.fixed_point()
	if spot.is_empty():
		note = "先飛到天體上"
		return
	_put_player((spot["scene"] as Vector3) + Vector3.UP * 0.3)
	note = "已登陸天體"


func _put_player(at: Vector3) -> void:
	player.intent.release_all()
	player.velocity = Vector3.ZERO
	player._set_state(Player.State.GROUND)
	player.global_position = at
	player.safe_point = at
	world.recenter(player.global_position)
	sky.follow(player.global_position)
	player.reset_physics_interpolation()
	follow.snap()


func _sail(id: String) -> void:
	if world.helm.home == "":
		world.helm.take("home")
	if not world.helm.sail_to_island(id):
		note = "無法航向這座島，請按 Tab 改選"
		return
	driving = false
	chart.hide()
	note = "航向" + chart.title(id)


func _under() -> LabIsland:
	for id: String in world.islands:
		var land: LabIsland = world.island(id)
		if land.to_island(player.global_position).distance_to(land.middle) < land.reach + 2.0:
			return land
	return null


func _tie(kind: String, other: String) -> void:
	var ends: Array[Vector3] = world.growth.closest(world.island("home"), world.island(other))
	if ends.is_empty():
		return
	world.links.tie(kind, "home", world.island("home").to_island(ends[0]), other, world.island(other).to_island(ends[1]))


func _tell(plan: Dictionary) -> String:
	if plan["refuse"] != "":
		return plan["refuse"]
	var earth: float = 0.0
	for id: String in plan["islands"]:
		earth += plan["islands"][id]["gain"] + plan["islands"][id]["loss"]
	var terrain: String = "「%s」改動土石 %.1f m³，併回 %d 座島，重建 %d 座，影響 %d 條橋繩、%.2f m³ 水" % [_preview_title, earth, plan["absorb"].size(), plan["revive"].size(), plan["links"], float(plan["water"]) / LabWater.FULL]
	var things: String = "復位 %d 件，保留 %d 件，另有 %d 件可能移位或入庫" % [plan["props_back"].size(), plan["props_kept"].size(), plan["props_new"].size()]
	var position_warning: String = "　你在範圍內，地面升高時會跟著抬升" if not plan["in_the_way"].is_empty() else ""
	var shift: String = "，停在旁邊 %.0f m" % (plan["aside"] as Vector3).length() if plan["aside"] != Vector3.ZERO else ""
	return terrain + shift + "\n" + things + position_warning + "\n按 8 確認還原，Esc 取消"
