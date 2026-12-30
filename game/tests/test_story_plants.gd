extends Persona


func _initialize() -> void:
	title = "TEST_STORY_PLANTS"
	_run()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP 燒草：headless 不保存 MultiMesh 位置，須以視窗模式執行")
		finish()
		return
	wipe("user://persona/story_plants.json")
	await open("user://persona/story_plants.json")
	for i: int in 1200:
		if game.life._awake:
			break
		await physics_frame
	await _burnt_story_plants()
	finish()


func _burnt_story_plants() -> void:
	var restoration: Restoration = game.stories.restoration
	var shown: String = ""
	for id: String in game.stories.registry.events:
		if id.begins_with("restore."):
			var event: Dictionary = game.stories.registry.events[id]
			game.stories.events._ledger[id] = {"status": "done", "version": int(event["version"]), "effects": [], "pack": event["pack"], "pack_version": event["pack_version"]}
	game.stories.events.commit_pending()
	for id: String in game.stories.registry.events:
		for effect: Dictionary in game.stories.registry.events[id]["effects"]:
			if effect["kind"] == "plants" and effect["plant"] in ElementPower.FUEL and shown == "" and restoration._show(id, effect, 1.0):
				shown = id + "/" + str(effect["effect_id"])
	check("復甦花草種下", shown != "")
	if shown == "":
		return
	var plot: Dictionary = restoration.plots[shown]
	var row: Array = plot["rows"][0]
	await put(Vector3(row[0], float(row[1]) + 0.2, float(row[2]) + 1.0))
	await steps(400)
	for i: int in 600:
		if game.life.power._flora_ready():
			break
		await physics_frame
	var at := Vector3(row[0], row[1], row[2])
	check("燒掉復甦花草", game.life.power.burn(at), game.life.power.burn_reason(at))
	await steps(240)
	var crowd: MultiMesh = plot["crowd"]
	var burnt: Array[int] = []
	for i: int in crowd.instance_count:
		if crowd.get_instance_transform(i).basis.y.length() < 0.05:
			burnt.append(i)
	check("花草燒掉後消失", not burnt.is_empty())
	build.changed.emit()
	await steps(60)
	var back: Array = burnt.filter(func(i: int) -> bool: return crowd.get_instance_transform(i).basis.y.length() > 0.05)
	check("別處蓋東西時，燒掉的花草不會立刻長回來", back.is_empty(), [back.size(), burnt.size()])
	check("燒過的花草會存檔", game.save())
	await reopen()
	for i: int in 900:
		if game.stories.restoration.plots.has(shown) and game.life._awake:
			break
		await physics_frame
	await steps(60)
	check("重開後復甦花草已種回", game.stories.restoration.plots.has(shown))
	crowd = game.stories.restoration.plots[shown]["crowd"]
	back = burnt.filter(func(i: int) -> bool: return crowd.get_instance_transform(i).basis.y.length() > 0.05)
	check("重開後燒掉的花草仍是燒過的樣子", back.is_empty(), [back.size(), burnt.size()])
	game.life.power.advance(86400.0)
	await steps(20)
	back = burnt.filter(func(i: int) -> bool: return crowd.get_instance_transform(i).basis.y.length() > 0.3)
	check("時間到後長回來", back.size() == burnt.size(), [back.size(), burnt.size()])
