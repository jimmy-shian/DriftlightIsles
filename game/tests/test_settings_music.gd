extends SceneTree

const PATH: String = "user://test_settings_music.json"

var _failures: int = 0
var _requests: Array[String] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_test_settings()
	_test_frame_rate()
	await _test_audio()
	await _test_quality()
	await _test_panel()
	_clean()
	QualityProfile.refresh_probe = Callable()
	print("TEST_SETTINGS_MUSIC ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _clean() -> void:
	for tail: String in ["", ".bak", ".tmp"]:
		var full: String = ProjectSettings.globalize_path(PATH + tail)
		if FileAccess.file_exists(PATH + tail) or DirAccess.dir_exists_absolute(full):
			DirAccess.remove_absolute(full)


func _put(text: String) -> void:
	_clean()
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _load() -> GameSettings:
	var made := GameSettings.new()
	made.load_file(PATH)
	return made


func _stored() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PATH))


func _test_settings() -> void:
	_put('{"music":0.3,"weather":"rain","someday":{"a":[1,"二"]}}')
	var old: GameSettings = _load()
	_check("old file keeps its values", is_equal_approx(old.value("music"), 0.3) and old.value("weather") == "rain")
	_check("old file gets new defaults", old.value("track") == "auto" and old.value("quality") == "mid" and old.value("frame_rate") == "60" and old.value("camera_distance") == 1.0 and old.value("camera_follow") == 1.0)
	old.put("camera_follow", 0.0)
	old.put("track", "island_sky")
	old.step("quality", 1)
	_check("unknown key is written back", _stored().get("someday") == {"a": [1.0, "二"]}, _stored())
	var again: GameSettings = _load()
	_check("new keys persist", again.value("camera_follow") == 0.0 and again.value("track") == "island_sky" and again.value("quality") == "high")
	_put('{"track":"lost_song","quality":"ultra"}')
	var lost: GameSettings = _load()
	_check("missing track falls back to auto", lost.value("track") == "auto" and lost.value("quality") == "mid")
	lost.put("music", 0.2)
	_check("missing track is still remembered", _stored().get("track") == "lost_song", _stored())
	lost.step("track", 1)
	_check("stepping leaves the missing track", lost.value("track") == GameSettings.choices("track")[1], lost.value("track"))
	lost.put("track", "nothing")
	_check("unknown track is not accepted", lost.value("track") != "nothing" and _stored().get("track") != "nothing")
	var before: String = FileAccess.get_file_as_string(PATH)
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(PATH + ".tmp"))
	lost.put("music", 0.9)
	_check("failed write keeps the old file", FileAccess.get_file_as_string(PATH) == before and is_equal_approx(lost.value("music"), 0.9))
	_put('{"music":0.3}')
	_load().put("music", 0.4)
	var broken: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	broken.store_string('{"music":')
	broken.close()
	_check("truncated settings recover the last good file", is_equal_approx(_load().value("music"), 0.3), _load().value("music"))
	for file_name: String in DirAccess.get_files_at("user://"):
		if file_name.begins_with("test_settings_music.json.damaged"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file_name))


func _test_frame_rate() -> void:
	QualityProfile.refresh_probe = func() -> float: return 60.0
	_check("60 Hz hides 120", GameSettings.choices("frame_rate") == ["30", "60"], GameSettings.choices("frame_rate"))
	QualityProfile.refresh_probe = func() -> float: return -1.0
	_check("unknown rate hides 120", GameSettings.choices("frame_rate") == ["30", "60"])
	_put('{"frame_rate":"120"}')
	var chosen: GameSettings = _load()
	_check("saved 120 falls back on this screen", chosen.value("frame_rate") == "60")
	chosen.put("music", 0.1)
	_check("fallback does not rewrite the choice", _stored().get("frame_rate") == "120", _stored())
	QualityProfile.apply_frame_rate("120")
	_check("applying 120 is refused here", Engine.max_fps == 60, Engine.max_fps)
	QualityProfile.refresh_probe = func() -> float: return 119.88
	_check("120 Hz offers and restores 120", GameSettings.choices("frame_rate").has("120") and chosen.value("frame_rate") == "120")
	QualityProfile.apply_frame_rate("120")
	_check("120 applies", Engine.max_fps == 120)
	QualityProfile.apply_frame_rate("30")
	_check("30 applies and physics stays at 60", Engine.max_fps == 30 and Engine.physics_ticks_per_second == 60)
	Engine.max_fps = 0


func _test_audio() -> void:
	var titles: Dictionary = {}
	for id: String in AudioDirector.CATALOG:
		titles[AudioDirector.title(id)] = true
	_check("every track exists with its own title", AudioDirector.available_tracks().size() == AudioDirector.CATALOG.size() and titles.size() == AudioDirector.CATALOG.size(), titles.keys())
	var listed: bool = true
	for zone: String in AudioDirector.TRACKS:
		for id: String in AudioDirector.TRACKS[zone]:
			listed = listed and AudioDirector.CATALOG.has(id)
	_check("zones only name known tracks", listed)
	var audio := AudioDirector.new()
	root.add_child(audio)
	audio.set_zone("home_day", "home_day")
	_check("auto follows the zone", audio.current_track == "home_sunlit", audio.current_track)
	audio._process(1.0)
	var old_voice: AudioStreamPlayer = audio._music[audio._music_live]
	audio.track_choice = "island_cold"
	_check("choice starts a new voice while the old one fades", audio.current_track == "island_cold" and old_voice.playing and old_voice != audio._music[audio._music_live] and old_voice.volume_db > AudioDirector.SILENT_DB)
	audio._process(0.1)
	var heard: float = old_voice.volume_db
	audio.track_choice = "island_sky"
	_check("quick second choice does not cut the fading voice", old_voice.playing and is_equal_approx(old_voice.volume_db, heard) and audio.current_track == "island_cold")
	for i: int in 20:
		audio._process(0.1)
	_check("quick second choice arrives after the fade", audio.current_track == "island_sky", audio.current_track)
	audio.set_zone("forest", "forest")
	_check("manual track survives a zone change", audio.current_track == "island_sky" and audio.bed == "forest", audio.current_track)
	audio._on_music_finished(audio._music_live)
	_check("manual track repeats", audio.current_track == "island_sky" and audio._music[audio._music_live].playing)
	for i: int in 60:
		audio._process(0.1)
	audio.track_choice = "auto"
	_check("auto returns to the current zone", audio.current_track in AudioDirector.TRACKS["forest"], audio.current_track)
	for i: int in 60:
		audio._process(0.1)
	var steady: String = audio.current_track
	audio.track_choice = "deleted_song"
	_check("missing id behaves like auto", audio.current_track == steady)
	audio.set_zone("water", "water")
	_check("missing id still follows zones", audio.current_track in AudioDirector.TRACKS["water"], audio.current_track)
	audio.queue_free()
	await process_frame


func _test_quality() -> void:
	var view := SubViewport.new()
	view.msaa_3d = Viewport.MSAA_2X
	var sun := DirectionalLight3D.new()
	sun.directional_shadow_max_distance = 60.0
	root.add_child(view)
	root.add_child(sun)
	var environment := Environment.new()
	var mark: String = var_to_str(environment)
	QualityProfile.apply("mid", view, sun, environment)
	_check("mid is the present look", view.scaling_3d_scale == 1.0 and view.msaa_3d == Viewport.MSAA_2X and is_equal_approx(sun.directional_shadow_max_distance, 60.0) and QualityProfile.shadow_size("mid") == int(ProjectSettings.get_setting_with_override(QualityProfile.SHADOW_SIZE)))
	QualityProfile.apply("low", view, sun, environment)
	_check("low is lighter", view.scaling_3d_scale < 1.0 and view.msaa_3d == Viewport.MSAA_DISABLED and sun.directional_shadow_max_distance < 60.0 and QualityProfile.shadow_size("low") < QualityProfile.shadow_size("mid"))
	QualityProfile.apply("high", view, sun, environment)
	_check("high is finer", view.scaling_3d_scale == 1.0 and view.msaa_3d == Viewport.MSAA_4X and sun.directional_shadow_max_distance > 60.0 and QualityProfile.shadow_size("high") > QualityProfile.shadow_size("mid"))
	for level: String in ["low", "high", "low", "low", "mid"]:
		QualityProfile.apply(level, view, sun, environment)
	_check("switching back restores exactly", view.scaling_3d_scale == 1.0 and view.msaa_3d == Viewport.MSAA_2X and is_equal_approx(sun.directional_shadow_max_distance, 60.0))
	sun.shadow_enabled = false
	QualityProfile.apply("high", view, sun, environment)
	_check("shadow switch, colours and physics untouched", not sun.shadow_enabled and var_to_str(environment) == mark and Engine.physics_ticks_per_second == 60)
	QualityProfile.apply("mid", null, null, null)
	view.queue_free()
	sun.queue_free()
	await process_frame


func _test_panel() -> void:
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.persist = false
	root.add_child(scene)
	for i: int in 4:
		await process_frame
	var hud: GameHud = scene.gameplay.hud
	var panel: SettingsPanel = hud._settings_panel
	panel.export_requested.disconnect(scene.gameplay._on_export)
	panel.import_requested.disconnect(scene.gameplay._on_import)
	panel.import_confirmed.disconnect(scene.gameplay._on_import_confirmed)
	panel.export_requested.connect(func() -> void: _requests.append("export"))
	panel.import_requested.connect(func() -> void: _requests.append("import"))
	panel.import_confirmed.connect(func() -> void: _requests.append("confirm"))
	hud.toggle_settings()
	var storage: int = SettingsPanel.PAGES.size()
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(960, 720)]:
		root.size = screen
		for scale: float in [0.8, 1.3]:
			scene.gameplay.settings.put("button_scale", scale)
			for asking: bool in [false, true]:
				panel.show_page(storage)
				if asking:
					panel.ask_import({"saved_at": 1798000000.0})
				panel.show_notice(SaveTransfer.REPLACE_FAILED)
				await _frames(4)
				var safe: Rect2 = scene.touch.get_safe_rect().grow(0.6)
				var area: Rect2 = panel.get_global_rect()
				var fits: bool = safe.encloses(area)
				for node: Node in panel.find_children("*", "Control", true, false):
					if (node as Control).is_visible_in_tree():
						fits = fits and area.encloses((node as Control).get_global_rect())
				_check("storage page fits %s x%.1f asking=%s" % [screen, scale, asking], fits, area)
	var shown: Array[Button] = [panel.confirm_button, panel.cancel_button]
	_check("asking hides the first buttons", shown.all(func(button: Button) -> bool: return button.is_visible_in_tree() and minf(button.size.x, button.size.y) >= 96.0) and not panel.import_button.visible)
	panel.cancel_button.pressed.emit()
	_check("cancel confirms nothing", _requests.is_empty() and panel.import_button.visible and not panel.confirm_button.visible)
	await _tap(panel.export_button)
	await _tap(panel.import_button)
	_check("buttons ask the game", _requests == ["export", "import"], _requests)
	panel.ask_import({"exported_at": "2026-12-27T01:02:03Z"})
	_check("question shows a time", "202" in panel._storage.text and "取代" in panel._storage.text, panel._storage.text)
	await _tap(panel.confirm_button)
	_check("confirm fires once", _requests == ["export", "import", "confirm"], _requests)
	panel.ask_import({})
	hud.toggle_settings()
	hud.toggle_settings()
	_check("closing drops the question", not panel.confirm_button.visible and panel.import_button.visible)
	scene.gameplay.settings.put("track", "island_cold")
	panel._show_value("track")
	_check("track shows its title", panel._values["track"].text == AudioDirector.title("island_cold"), panel._values["track"].text)
	scene.queue_free()
	await process_frame


func _tap(button: Button) -> void:
	await _frames(3)
	for pressed: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 0
		event.position = root.get_final_transform() * button.get_global_rect().get_center()
		event.pressed = pressed
		root.push_input(event)
		await _frames(2)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
