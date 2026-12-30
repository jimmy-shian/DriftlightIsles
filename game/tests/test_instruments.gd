extends SceneTree

const KINDS: Array[String] = ["sky_lyre", "stone_chime", "wind_flute"]
const KEYBOARD: String = "ZXCVBNMASDFGHJQWERTYU"
const DEGREES: Array[String] = ["C", "D", "E", "F", "G", "A", "B"]
const HIGH_RATIOS: Array[float] = [1.0, 1.122462, 1.259921, 1.334840, 1.498307, 1.681793, 1.887749]

var _scene: MilestoneOne
var _game: Gameplay
var _panel: InstrumentPanel
var _failed: bool = false
var _folder: String = ""


func _initialize() -> void:
	_run()


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		_folder = args[0]
		DirAccess.make_dir_recursive_absolute(_folder)
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _steps(90)
	_game = _scene.gameplay
	_panel = _game.hud.instrument()
	_game.settings.put("weather", "clear")
	_game.settings.put("time", "day")
	_game.hints.layer = -5
	var play: InstrumentPlay = _game.instruments
	_check(play.kind == "" and not play.can_play(), "空手不能演奏")
	_scene.follow.yaw = _scene.player.visual.global_rotation.y + PI - 0.4
	for kind: String in KINDS:
		_game.inventory.hold(kind)
		await _steps(70)
		_check(play.kind == kind and play.held_view.kind == kind and play.held_view.visible, "拿出 " + kind)
		_check(play.can_play() and _panel.kind() == kind, "可演奏 " + kind)
		await _shot("hold_" + kind)
		play.open()
		await _steps(70)
		_check(_panel.visible and play.camera.current, "演奏鏡頭 " + kind)
		_check_frame(kind)
		await _shot("play_" + kind)
		await _notes(kind)
		_panel.close_button.pressed.emit()
		await _steps(70)
		_check(not _panel.visible and not play.camera.current, "鏡頭還原 " + kind)
		_check(is_equal_approx(_scene.follow.hide_visual_distance, 1.2), "跟隨鏡頭設定還原")
	await _walk()
	_game.inventory.hold("")
	await _steps(40)
	_check(not play.held_view.visible and not play.can_play(), "放回後消失")
	if not _failed:
		print("TEST_INSTRUMENTS PASSED")
	quit(1 if _failed else 0)


func _check_frame(kind: String) -> void:
	var camera: Camera3D = _game.instruments.camera
	var feet: Vector2 = camera.unproject_position(_scene.player.visual.global_position)
	var crown: Vector2 = camera.unproject_position(_scene.player.visual.global_position + Vector3.UP * 1.72)
	var panel: Rect2 = _panel.get_global_rect()
	var safe: Rect2 = _scene.touch.get_safe_rect()
	_check(crown.y > 0.0 and feet.y < panel.position.y + 6.0, "旅人在面板上方 %s %s %s %s" % [kind, crown, feet, panel])
	var target := Rect2(safe.position.x + 100.0, safe.end.y - 438.0, safe.size.x - 120.0, 414.0)
	_check(panel.is_equal_approx(target) and safe.encloses(panel), "樂器紅框 %s 實際 %s 目標 %s" % [kind, panel, target])
	_check(_panel.keys.size() == 21, "三層音階共 21 鍵")
	for i: int in _panel.keys.size():
		var key := _panel.keys[i]
		var rect := key.get_global_rect()
		_check(key.size.x >= 96.0 and key.size.y >= 96.0 and panel.encloses(rect), "琴鍵夠大且未裁切 %d" % i)
		_check(key.text.is_empty() and key.icon != null and key.icon == SoftTheme.glyph("note_blossom"), "琴鍵中央使用同一幅圖案 %d" % i)
		var mark := key.get_node_or_null("Syllable") as Label
		_check(mark != null and mark.text == InstrumentPanel.NAMES[i % 7], "唱名對應音階 %d" % i)
		if mark != null:
			var bounds := mark.get_global_rect()
			_check(bounds.end.x - rect.get_center().x < 42.0, "唱名跟隨圓形底圖 %d" % i)
			_check(rect.encloses(bounds) and bounds.position.x > rect.get_center().x and bounds.end.y < rect.get_center().y, "唱名在右上角 %d" % i)
		if i % 7 > 0:
			var left := _panel.keys[i - 1].get_global_rect()
			_check(left.end.x <= rect.position.x and left.position.y == rect.position.y, "每層從左到右 %d" % i)
		if i >= 7:
			var below := _panel.keys[i - 7].get_global_rect()
			_check(rect.end.y <= below.position.y and rect.position.x == below.position.x, "高音在上且同唱名對齊 %d" % i)


func _notes(kind: String) -> void:
	var heard: Array[int] = []
	var note: Callable = func(index: int) -> void:
		heard.append(index)
		_check_voice(index, kind)
	_panel.note_played.connect(note)
	var chord: Array[int] = [0, 7, 14, 20]
	for finger: int in chord.size():
		_touch(finger, chord[finger], true)
	await _steps(7)
	_check(heard == chord, "四指同時 %s" % [heard])
	await _shot("chord_" + kind)
	for finger: int in chord.size():
		_touch(finger, chord[finger], false)
	heard.clear()
	# 四指合音已用過最高鍵，輪回該聲部時，原始錄音須恢復原調。
	for index: int in KEYBOARD.length():
		var code: Key = InstrumentPanel.LETTERS[index]
		_check(code == KEYBOARD.unicode_at(index), "鍵盤位置對應三排琴鍵 %d" % index)
		_key(code, true)
		await _steps(6)
		if index in [5, 12, 19]:
			await _shot("key%d_%s" % [index, kind])
		_key(code, false)
		await _steps(6)
	_check(heard == range(21), "鍵盤三排各七音 %s" % [heard])
	_check(_panel.visible, "彈奏不會關閉面板")
	_panel.note_played.disconnect(note)


func _check_voice(index: int, kind: String) -> void:
	var voice := _panel._voices[_panel._next - 1]
	var sample_index := mini(index, 14)
	var octave := (3 if kind == "wind_flute" else 4) + sample_index / 7
	var file := "%s_%02d_%s%d.ogg" % [kind, sample_index, DEGREES[sample_index % 7], octave]
	_check(voice.playing and voice.stream != null and voice.stream.resource_path.get_file() == file, "播放正確音檔 %s" % file)
	var ratio := HIGH_RATIOS[index - 14] if index >= 14 else 1.0
	_check(is_equal_approx(voice.pitch_scale, ratio), "%s 第 %d 鍵音高 %f" % [kind, index, ratio])


func _walk() -> void:
	_scene.player.intent.move = Vector2(0.0, -1.0)
	await _steps(40)
	_check(not _game.instruments.held_view.visible, "走動時收好")
	_check(not _game.instruments.can_play(), "走動時不能演奏")
	_scene.player.intent.move = Vector2.ZERO
	await _steps(80)
	_check(_game.instruments.held_view.visible, "停下後拿回手上")


func _touch(finger: int, index: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.pressed = down
	event.position = root.get_final_transform() * _panel.keys[index].get_global_rect().get_center()
	Input.parse_input_event(event)


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)


func _steps(frames: int) -> void:
	for i: int in frames:
		await physics_frame


func _shot(view: String) -> void:
	if _folder == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(view + ".png"))


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed = true
		print("FAIL ", label)
