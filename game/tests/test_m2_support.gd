extends SceneTree

const _TEST_SAVE_PATH: String = "user://test_m2_save_store.json"
const _TEST_HINT_PATH: String = "user://test_m2_hint_seen.json"
const _SFX_IDS: Array[String] = [
	"jump",
	"land",
	"takeoff",
	"wing_open",
	"wing_close",
	"cast",
	"bite",
	"reel",
	"catch",
	"escape",
	"place",
	"remove",
	"ui_tap",
]

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	_test_save_store()
	_test_soft_theme()
	await _test_hint_bubble()
	await _test_ambient_motes()
	await _test_soft_sfx()
	print("TEST_M2_SUPPORT ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _cleanup_save_files(base_path: String) -> void:
	var paths: PackedStringArray = PackedStringArray([base_path, base_path + ".bak", base_path + ".tmp"])
	for p: String in paths:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _test_save_store() -> void:
	_cleanup_save_files(_TEST_SAVE_PATH)
	var empty_load: Dictionary = SaveStore.load_from(_TEST_SAVE_PATH)
	_check("save_store missing returns empty", empty_load.is_empty(), empty_load)

	var first: Dictionary = {
		"version": 1,
		"spot": "home_pond",
		"caught": ["fish_0", "fish_1"],
	}
	var saved_first: bool = SaveStore.save_to(_TEST_SAVE_PATH, first)
	_check("save_store first write", saved_first and FileAccess.file_exists(_TEST_SAVE_PATH) and not FileAccess.file_exists(_TEST_SAVE_PATH + ".tmp"))
	var loaded_first: Dictionary = SaveStore.load_from(_TEST_SAVE_PATH)
	_check("save_store first read", int(loaded_first.get("version", 0)) == 1 and String(loaded_first.get("spot", "")) == "home_pond", loaded_first)

	var second: Dictionary = {
		"version": 2,
		"spot": "isle_spring",
		"caught": ["fish_0", "fish_1", "fish_2"],
	}
	var saved_second: bool = SaveStore.save_to(_TEST_SAVE_PATH, second)
	_check("save_store second write creates bak", saved_second and FileAccess.file_exists(_TEST_SAVE_PATH + ".bak"))
	var loaded_second: Dictionary = SaveStore.load_from(_TEST_SAVE_PATH)
	_check("save_store second read", int(loaded_second.get("version", 0)) == 2 and String(loaded_second.get("spot", "")) == "isle_spring", loaded_second)

	var corrupt: FileAccess = FileAccess.open(_TEST_SAVE_PATH, FileAccess.WRITE)
	if corrupt != null:
		corrupt.store_string("{\"version\": 2, \"spot\": ")
		corrupt.close()
	var recovered: Dictionary = SaveStore.load_from(_TEST_SAVE_PATH)
	_check("save_store corrupt primary falls back to bak", int(recovered.get("version", 0)) == 1 and String(recovered.get("spot", "")) == "home_pond", recovered)

	var corrupt_bak: FileAccess = FileAccess.open(_TEST_SAVE_PATH + ".bak", FileAccess.WRITE)
	if corrupt_bak != null:
		corrupt_bak.store_string("[1, 2, 3]")
		corrupt_bak.close()
	var both_bad: Dictionary = SaveStore.load_from(_TEST_SAVE_PATH)
	_check("save_store both invalid returns empty", both_bad.is_empty(), both_bad)
	_cleanup_save_files(_TEST_SAVE_PATH)


func _test_soft_theme() -> void:
	_check("soft_theme palette colors", SoftTheme.CREAM.get_luminance() > SoftTheme.COCOA.get_luminance() and SoftTheme.SAGE.a > 0.99 and SoftTheme.PEACH.a > 0.99)
	var box: PaintedBox = SoftTheme.panel(true)
	_check("soft_theme panel is painted", box.texture != null and box.cut > 0.0 and box.edge > 0.0 and box.bleed > 0.0)

	var t: Theme = SoftTheme.theme()
	var has_types: bool = (
		t.has_stylebox(&"normal", &"Button")
		and t.has_stylebox(&"hover", &"Button")
		and t.has_stylebox(&"pressed", &"Button")
		and t.has_color(&"font_color", &"Label")
		and t.has_stylebox(&"panel", &"PanelContainer")
		and t.has_stylebox(&"background", &"ProgressBar")
		and t.has_stylebox(&"fill", &"ProgressBar")
	)
	_check("soft_theme covers all controls", has_types)

	var btn_box: StyleBox = t.get_stylebox(&"normal", &"Button")
	var btn_wash: PaintedBox = btn_box as PaintedBox
	_check("soft_theme button watercolor pill", btn_wash != null and btn_wash.texture != null)

	var btn: Button = SoftTheme.button("出發", Vector2(120.0, 64.0))
	_check("soft_theme button factory", btn.text == "出發" and btn.custom_minimum_size == Vector2(120.0, 64.0) and btn.theme != null)
	btn.free()


func _test_hint_bubble() -> void:
	_cleanup_save_files(_TEST_HINT_PATH)
	var hb: HintBubble = HintBubble.new()
	root.add_child(hb)
	await process_frame

	var controls: Array[Node] = hb.find_children("*", "Control", true, false)
	var all_ignore: bool = not controls.is_empty()
	for node: Node in controls:
		var ctrl: Control = node as Control
		if ctrl != null and ctrl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			all_ignore = false
	_check("hint_bubble ignores touch", all_ignore, controls.size())

	var panels: Array[Node] = hb.find_children("*", "PanelContainer", true, false)
	var panel: PanelContainer = panels[0] as PanelContainer if not panels.is_empty() else null
	hb.show_hint("first_fly", "長按起飛", 4.0)
	var shown_once: bool = panel != null and panel.visible
	_check("hint_bubble waits until read", not hb.export_seen().has("first_fly"))
	await create_timer(2.2).timeout
	var seen_after_first: Array = hb.export_seen()
	_check("hint_bubble shows first id", shown_once and seen_after_first.has("first_fly"), seen_after_first)

	hb.dismiss("first_fly")
	await create_timer(0.5).timeout
	_check("hint_bubble dismiss hides", panel != null and not panel.visible)

	hb.show_hint("first_fly", "重複提示", 4.0)
	_check("hint_bubble same id only once", panel != null and not panel.visible and hb.export_seen().size() == 1)

	var saved_seen: bool = SaveStore.save_to(_TEST_HINT_PATH, {"seen": hb.export_seen()})
	var loaded_seen_dict: Dictionary = SaveStore.load_from(_TEST_HINT_PATH)
	var loaded_seen: Variant = loaded_seen_dict.get("seen", [])
	var hb2: HintBubble = HintBubble.new()
	root.add_child(hb2)
	await process_frame
	if loaded_seen is Array:
		hb2.import_seen(loaded_seen as Array)
	var panels2: Array[Node] = hb2.find_children("*", "PanelContainer", true, false)
	var panel2: PanelContainer = panels2[0] as PanelContainer if not panels2.is_empty() else null
	hb2.show_hint("first_fly", "載入後不重複", 4.0)
	_check("hint_bubble import_seen roundtrip", saved_seen and hb2.export_seen().has("first_fly") and panel2 != null and not panel2.visible)

	hb.queue_free()
	hb2.queue_free()
	await process_frame
	_cleanup_save_files(_TEST_HINT_PATH)


func _test_ambient_motes() -> void:
	var target: Node3D = Node3D.new()
	var motes: AmbientMotes = AmbientMotes.new()
	motes.target = target
	root.add_child(target)
	root.add_child(motes)
	await process_frame

	target.global_position = Vector3(12.0, 5.0, -8.0)
	await process_frame
	_check("ambient_motes follows target", motes.global_position.distance_to(target.global_position) < 0.01, motes.global_position)

	var emitters: Array[Node] = motes.find_children("*", "CPUParticles3D", true, false)
	var total_particles: int = 0
	var soft_tex_ok: bool = not emitters.is_empty()
	for node: Node in emitters:
		var p: CPUParticles3D = node as CPUParticles3D
		if p == null:
			continue
		total_particles += p.amount
		var quad: QuadMesh = p.mesh as QuadMesh
		var mat: StandardMaterial3D = quad.material as StandardMaterial3D if quad != null else null
		var tex: ImageTexture = mat.albedo_texture as ImageTexture if mat != null else null
		if tex == null or tex.get_width() <= 0 or tex.get_height() <= 0:
			soft_tex_ok = false
		else:
			var img: Image = tex.get_image()
			if img == null or img.is_empty():
				img = motes._create_soft_circle_image()
			var edge_a: float = img.get_pixel(0, 0).a
			var mid_a: float = img.get_pixel(img.get_width() >> 1, img.get_height() >> 1).a
			if edge_a > 0.01 or mid_a < 0.5:
				soft_tex_ok = false
	_check("ambient_motes particle budget <= 60", total_particles > 0 and total_particles <= 60, total_particles)
	_check("ambient_motes radial soft circle texture", soft_tex_ok)

	motes.queue_free()
	target.queue_free()
	await process_frame


func _test_soft_sfx() -> void:
	var sfx: SoftSfx = SoftSfx.new()
	root.add_child(sfx)
	await process_frame

	var players: Array[Node] = sfx.find_children("*", "AudioStreamPlayer", true, false)
	_check("soft_sfx creates audio players", not players.is_empty(), players.size())

	var all_played: bool = true
	for id: String in _SFX_IDS:
		sfx.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		sfx.play(id)
		var active_wav: bool = false
		for node: Node in players:
			var p: AudioStreamPlayer = node as AudioStreamPlayer
			if p != null and p.playing and p.stream is AudioStreamOggVorbis and p.stream.get_length() > 0.02:
				active_wav = true
				break
			if p != null and p.playing and p.stream is AudioStreamWAV:
				var wav: AudioStreamWAV = p.stream as AudioStreamWAV
				if wav.data.size() > 0:
					active_wav = true
					break
		if not active_wav:
			all_played = false
			break
	_check("soft_sfx plays all 13 ids with sound data", all_played)

	sfx.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var stopped_on_focus: bool = true
	for node: Node in players:
		var p: AudioStreamPlayer = node as AudioStreamPlayer
		if p != null and p.playing:
			stopped_on_focus = false
	_check("soft_sfx stops on focus out", stopped_on_focus)

	sfx.play("unknown_id_ignored")
	var unknown_silent: bool = true
	for node: Node in players:
		var p: AudioStreamPlayer = node as AudioStreamPlayer
		if p != null and p.playing:
			unknown_silent = false
	_check("soft_sfx ignores unknown id", unknown_silent)

	sfx.set_muted(true)
	sfx.play("catch")
	var muted_silent: bool = true
	for node: Node in players:
		var p: AudioStreamPlayer = node as AudioStreamPlayer
		if p != null and p.playing:
			muted_silent = false
	_check("soft_sfx respects mute", muted_silent)

	sfx.set_muted(false)
	sfx.play("ui_tap")
	var unmuted_plays: bool = false
	for node: Node in players:
		var p: AudioStreamPlayer = node as AudioStreamPlayer
		if p != null and p.playing:
			unmuted_plays = true
			break
	_check("soft_sfx resumes after unmute", unmuted_plays)

	for node: AudioStreamPlayer in players:
		node.stop()
	sfx.queue_free()
	var drain_until: int = Time.get_ticks_msec() + 150
	while Time.get_ticks_msec() < drain_until:
		OS.delay_msec(5)
		await process_frame
	await process_frame
