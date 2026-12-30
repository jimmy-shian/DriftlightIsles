extends SceneTree

const PATH: String = "user://test_m2_flow_save.json"

var _failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))
	var first: MilestoneOne = await _open()
	var build: BuildSystem = first.gameplay.build
	build.import_state([{"id": "bench", "x": 2.0, "y": 1.0, "z": 3.0, "turn": 1, "group": 7}])
	first.gameplay.fishing.bag["fish_1"] = 3
	first.gameplay.save()
	first.queue_free()
	await process_frame
	await process_frame
	var second: MilestoneOne = await _open()
	var state: Array = second.gameplay.build.export_state()
	_check("build restored", state.size() == 1 and state[0]["id"] == "bench" and int(state[0]["turn"]) == 1, state)
	_check("fish restored", int(second.gameplay.fishing.bag.get("fish_1", 0)) == 3, second.gameplay.fishing.bag)
	second.queue_free()
	await process_frame
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))
	print("TEST_M2_SAVE ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _open() -> MilestoneOne:
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.save_path = PATH
	root.add_child(scene)
	for i in 20:
		await physics_frame
	return scene


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1
