extends SceneTree


func _initialize() -> void:
	_run()


func _run() -> void:
	var passed: bool = not bool(ProjectSettings.get_setting("application/boot_splash/show_image", true))
	for i: int in BootScreen.COVER_COUNT:
		passed = passed and ResourceLoader.exists(BootScreen.COVER_PATH % (i + 1))
	passed = passed and ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/boot/boot_screen.tscn"
	print("ok   " if passed else "FAIL ", "splash settings")
	change_scene_to_file("res://scenes/boot/boot_screen.tscn")
	await process_frame
	await process_frame
	var cover: bool = current_scene is BootScreen and current_scene.get_node_or_null("Cover") != null
	print("ok   " if cover else "FAIL ", "cover shown")
	var arrived: bool = false
	for i: int in 2000:
		await process_frame
		if current_scene is MilestoneOne:
			arrived = true
			(current_scene as MilestoneOne).persist = false
			break
		OS.delay_msec(5)
	print("ok   " if arrived else "FAIL ", "enters the world")
	var good: bool = passed and cover and arrived
	print("TEST_BOOT ", "PASSED" if good else "FAILED")
	quit(0 if good else 1)
