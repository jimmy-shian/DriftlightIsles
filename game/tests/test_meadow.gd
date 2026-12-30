extends Persona


func _initialize() -> void:
	title = "TEST_MEADOW"
	_run()


func idle() -> void:
	for i: int in 2400:
		await steps(1)
		if game.dig.pits.is_idle() and game.dig.pits.ready_at(player.global_position):
			return


func feet() -> Array:
	return scene.scenery.meadow_grass.spots().map(func(pose: Transform3D) -> Vector3: return pose.origin.snappedf(0.001))


func _run() -> void:
	await process_frame
	wipe("user://meadow/world.json")
	await open("user://meadow/world.json")
	game.settings.put("quality", "high")
	game.settings.put("weather", "clear")
	var grass: MeadowGrass = scene.scenery.meadow_grass
	await steps(60)
	var first: Array = feet()
	var full: int = grass.counts()["visible"]
	check("草浪鋪滿", full == first.size() and full > 1000, full)
	var pick := Vector3.INF
	for i: int in range(0, first.size(), 60):
		await put((first[i] as Vector3) + Vector3(0.0, 0.5, 0.0))
		await idle()
		if game.dig.refusal(first[i], 1) == "":
			pick = first[i]
			break
	if not check("找到可挖處", pick.is_finite()):
		finish()
		return
	var pits: DigPits = game.dig.pits
	pits.set_level(pits.open(pick, "soil"), 1)
	await idle()
	await steps(5)
	var gone: int = grass.counts()["visible"]
	check("坑上的草收起", gone < full and grass.is_hidden(first.find(pick)), [full, gone])
	pits.set_level(0, 0)
	await idle()
	await steps(5)
	check("填平後草長回", grass.counts()["visible"] == full, grass.counts())
	var plank: Dictionary = {"id": "floor_wood", "x": pick.x, "y": pick.y + 0.1, "z": pick.z, "turn": 0, "group": 1, "mats": []}
	build.import_state([plank])
	await steps(5)
	var laid: int = grass.counts()["visible"]
	check("地板下的草收起", laid < full, [full, laid])
	game.settings.put("quality", "low")
	game.settings.put("quality", "high")
	check("切換畫質後仍收起", grass.counts()["visible"] == laid, grass.counts())
	game.save()
	await reopen()
	await steps(60)
	grass = scene.scenery.meadow_grass
	check("重開後草的位置完全相同", feet() == first)
	check("重開後地板下仍收起", grass.counts()["visible"] == laid, grass.counts())
	build.import_state([])
	await steps(5)
	check("重開後拆掉地板草長回", grass.counts()["visible"] == full, grass.counts())
	game.settings.put("sound", 0.1)
	var quiet: float = game.sfx._pool[0].volume_db
	game.settings.put("sound", 0.8)
	check("音效滑桿有效且預設不變", quiet < -20.0 and is_equal_approx(game.sfx._pool[0].volume_db, -6.0), [quiet, game.sfx._pool[0].volume_db])
	game.settings.put("time", "night")
	await reopen()
	check("固定夜晚重開即是夜晚", scene.gameplay.sky._now["energy"] < 0.3, scene.gameplay.sky._now["energy"])
	finish()
