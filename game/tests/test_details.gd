extends Persona


func _initialize() -> void:
	title = "TEST_DETAILS"
	limit_ms = 110000
	run.call_deferred()


func run() -> void:
	wipe("user://test_details.json")
	await open("user://test_details.json")
	await _beds()
	await _strings()
	await _pages()
	await _lyre()
	await _sounds()
	await _friend()
	_rocks()
	_lights()
	wipe("user://test_details.json")
	finish()


func _loud(voice: AudioStreamPlayer) -> float:
	return db_to_linear(voice.volume_db) if voice.playing and voice.volume_db > -70.0 else 0.0


func _beds() -> void:
	game.set_process(false)
	var audio: Node = game.audio
	audio.ambience_volume = 0.7
	var worst: float = 0.0
	for zone: String in ["water", "sky", "water", "cold", "forest", "water", "sky"]:
		audio.set_zone(zone, zone)
		for i: int in 40:
			var before: Array[float] = [_loud(audio._beds[0]), _loud(audio._beds[1])]
			await process_frame
			for k: int in 2:
				worst = maxf(worst, before[k] - _loud(audio._beds[k]))
	check("ambience never cuts", worst < 0.2, worst)
	await steps(400)
	check("last zone wins", audio._bed_names[audio._bed_live] == "sky", audio._bed_names)
	game.set_process(true)


func _strings() -> void:
	var panel: InstrumentPanel = hud.instrument()
	var voice: AudioStreamPlayer = panel._voices[0]
	voice.stream = load("res://assets/audio/creature_splash_fish.ogg") if voice.stream == null else voice.stream
	voice.play()
	SoftTheme.press(panel.keys[0], true)
	panel.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check("leaving stops the instrument", not voice.playing and not panel.keys[0].get_meta(&"held", false))
	await steps(2)


func _pages() -> void:
	for kind: String in DiscoveryLog.ANIMAL_NAMES:
		game.discovery.add("animal:" + kind, DiscoveryLog.ANIMAL_NAMES[kind], "動物", player.global_position)
	hud._open_page(hud._codex)
	hud._codex.show_category("動物")
	await steps(4)
	var frame: Rect2 = (hud._codex._art.get_parent().get_parent() as Control).get_global_rect()
	check("codex picture stays in view", frame.intersection(hud._codex._art.get_global_rect()).size.y > hud._codex._art.size.y * 0.95)
	hud._codex._scroll.scroll_vertical = 200
	await steps(2)
	game.discovery.add("fish:late", "新發現", "動物", player.global_position)
	await steps(4)
	check("open codex shows a new find", hud._codex.body.text.contains("新發現"))
	check("new find keeps the place", hud._codex._scroll.scroll_vertical == 200, hud._codex._scroll.scroll_vertical)
	hud._codex.show_category(CodexPanel.REVIEW)
	await steps(4)
	check("another section starts at the top", hud._codex._scroll.scroll_vertical == 0, hud._codex._scroll.scroll_vertical)
	hud.go_back()
	check("test isle has a name", game.travel_points.title_of(ShapeIsle.ROOT) == ShapeIsle.TITLE)
	hud._open_page(hud._map)
	await steps(6)
	var drawn: Array[int] = [0]
	hud._map.view.draw.connect(func() -> void: drawn[0] += 1)
	player.global_position += Vector3(6.0, 0.0, 0.0)
	await steps(4)
	check("map follows the traveler", drawn[0] > 0, drawn[0])
	hud.go_back()
	var long: String = game.life.roster.add("sheep", "一二三四五六七八九十甲乙")
	hud._open_page(hud._life)
	await steps(4)
	var wide: float = hud._life.size.x
	hud._life.pick(long)
	await steps(4)
	check("long name keeps the page width", absf(hud._life.size.x - wide) < 1.0, hud._life.size.x)
	hud.go_back()


func _friend() -> void:
	for i: int in 900:
		if game.life._awake:
			break
		await physics_frame
	var friends: Companions = game.life.companions
	var sheep: Wildlife.Animal = null
	for animal: Wildlife.Animal in scene.scenery.wildlife.animals:
		if animal.kind == "sheep":
			sheep = animal
			break
	await put(sheep.at + Vector3(1.6, 0.3, 0.0))
	var id: String = game.life.name_wild(sheep, "小圓")
	game.life.command(id, "stay")
	await steps(30)
	var home: Vector3 = friends.position_of(id)
	for turn: int in 3:
		player.global_position = friends.position_of(id) + Vector3(0.3, 0.1, 0.2)
		await steps(40)
	check("friend steps aside", friends.position_of(id).distance_to(home) > 0.4, friends.position_of(id).distance_to(home))
	friends.keep_spots()
	check("waiting friend keeps its facing", absf(angle_difference(game.life.roster.turn_of(id), (friends.bodies[id] as Companions.Body).animal.heading)) < 0.01)
	check("waiting spot is kept", friends.recalled(id, "at").distance_to(home) < 0.1, friends.recalled(id, "at").distance_to(home))
	await put(home + Vector3(7.0, 0.5, 0.0))
	await steps(480)
	check("friend walks back", friends.position_of(id).distance_to(home) < 0.8, friends.position_of(id).distance_to(home))


func _rocks() -> void:
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for isle: String in ["wetland", "windland", "coldland", "caveland"]:
		var bare: int = 0
		var seen: int = 0
		for piece: MeshInstance3D in scene.get_node("World/OuterIsles/" + isle).find_children(isle + "_rocks*", "MeshInstance3D", true, false):
			var faces: PackedVector3Array = piece.mesh.get_faces()
			for i: int in range(0, faces.size(), 21):
				var a: Vector3 = piece.global_transform * faces[i]
				var b: Vector3 = piece.global_transform * faces[i + 1]
				var c: Vector3 = piece.global_transform * faces[i + 2]
				var out: Vector3 = (c - a).cross(b - a)
				if out.length() < 0.3:
					continue
				var middle: Vector3 = (a + b + c) / 3.0
				var ray := PhysicsRayQueryParameters3D.create(middle + out.normalized() * 0.5, middle - out.normalized() * 0.5, 1)
				ray.hit_back_faces = true
				seen += 1
				if space.intersect_ray(ray).is_empty():
					bare += 1
		check(isle + " rocks are solid", seen > 20 and bare == 0, [bare, seen])


func _lights() -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/stories/packs/driftlight_restoration/events.json"))
	check("forest lights lie on the brook", JSON.stringify(rows).contains("\"box\":[5.5,0.2,0.7]"))


func _lyre() -> void:
	var at: Vector3 = hud.instrument_point
	build.import_state([{"id": "floor_wood", "x": at.x, "y": at.y + 0.1, "z": at.z, "turn": 0, "group": 1}, {"id": "floor_wood", "x": at.x, "y": at.y + 3.0, "z": at.z, "turn": 0, "group": 1}])
	await steps(6)
	for stand: Node in game.get_children():
		if stand is InstrumentStand:
			stand.free()
	hud.instrument_point = Vector3.INF
	await game._place_instrument()
	check("one lyre", game.get_children().filter(func(node: Node) -> bool: return node is InstrumentStand).size() == 1)
	check("a house does not move the lyre", hud.instrument_point.distance_to(at) < 0.05, hud.instrument_point.distance_to(at))
	build.import_state([])
	await steps(4)


func _heard() -> Array:
	var fx: SoftSfx = game.sfx
	await process_frame
	await process_frame
	var found: Array = fx._turns.keys().filter(func(id: String) -> bool: return not id.begins_with("step"))
	fx._turns.clear()
	return found


func _sounds() -> void:
	var fx: SoftSfx = game.sfx
	for id: String in fx._clips:
		check("sound files load " + id, fx._clips[id].all(func(clip: AudioStream) -> bool: return clip != null))
	fx._turns.clear()
	hud._bag_toggle.pressed.emit()
	check("button taps", await _heard() == ["ui_tap"])
	hud.go_back()
	hud.toggle_settings()
	hud._settings_panel.show_page(0)
	hud._settings_panel._switches["show_fps"].pressed.emit()
	check("switch clicks", await _heard() == ["toggle"])
	hud._settings_panel._switches["show_fps"].pressed.emit()
	await _heard()
	hud._settings_panel.close_button.pressed.emit()
	check("panel closes with a sound", await _heard() == ["close"])
	for i: int in 30:
		game.inventory.add("wood", {"origin": "home"})
	hud.toggle_build()
	await steps(3)
	for i: int in 8:
		build.begin("floor_wood")
		await steps(2)
		build._fixed = true
		build._fixed_point = player.global_position + Vector3(4.0 + i, 0.0, 3.0)
		build._update_ghost()
		if build.confirm():
			break
	build.cancel()
	await _heard()
	var laid: int = build._entries.size()
	hud._undo.pressed.emit()
	check("undo has its own sound", await _heard() == ["undo"] and build._entries.size() < laid, [laid, build._entries.size()])
	hud.toggle_build()
	var rig: TravelerRig = player.find_children("*", "", true, false).filter(func(node: Node) -> bool: return node is TravelerRig)[0]
	var beats: Array[int] = [0]
	rig.stepped.connect(func(_run: float) -> void: beats[0] += 1)
	await walk(player.global_position + Vector3(0.0, 0.0, 8.0), 0.4, 120)
	check("wading sounds wet", game.surface_at(Vector3(-343.0, 11.6, -99.0)) == "water" and game.surface_at(scene.world.isles.spot("coldland", "landing")) == "snow")
	check("walking makes steps", beats[0] >= 3 and beats[0] <= 14, beats[0])
	game.settings.put("music", 0.7)
	await steps(240)
	game.settings.put("music", 0.0)
	game.settings.put("ambience", 0.0)
	await process_frame
	await process_frame
	check("mute is instant", (game.audio._music + game.audio._beds).all(func(voice: AudioStreamPlayer) -> bool: return voice.volume_db <= AudioDirector.SILENT_DB))
	game.settings.put("sound", 0.0)
	fx.step("grass", 1.0)
	fx.play("undo")
	check("muted steps stay quiet", not fx._voices["step"].playing)
	check("muted effects stay quiet", (await _heard()).is_empty())
	for key: String in ["music", "ambience", "sound"]:
		game.settings.put(key, GameSettings.DEFAULTS[key])
