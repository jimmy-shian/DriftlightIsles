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
	var boot := current_scene as BootScreen
	var picks: Dictionary = {}
	for i: int in BootScreen.COVER_COUNT - 2:
		picks[boot._draw_cover()] = true
	var varied: bool = picks.size() == BootScreen.COVER_COUNT - 2 and not picks.has(boot._next)
	print("ok   " if varied else "FAIL ", "covers do not repeat")
	boot.order.clear()
	boot._cover_time = BootScreen.HOLD_SECONDS
	boot._cover_time -= 0.001
	for i: int in 40:
		boot._turn_cover(0.05)
		OS.delay_msec(10)
	var blended: bool = boot._cover_time < BootScreen.HOLD_SECONDS and boot._paint.get_shader_parameter("from_art") != null
	print("ok   " if blended else "FAIL ", "cover fades to the next one")
	var climbing: bool = true
	var last: float = 0.0
	var arrived: bool = false
	for i: int in 2000:
		await process_frame
		if is_instance_valid(boot):
			climbing = climbing and boot.shown >= last
			last = boot.shown
		if current_scene is MilestoneOne:
			arrived = true
			(current_scene as MilestoneOne).persist = false
			break
		OS.delay_msec(5)
	print("ok   " if arrived else "FAIL ", "enters the world")
	for i: int in 300:
		if not is_instance_valid(boot):
			break
		climbing = climbing and boot.shown >= last
		last = boot.shown
		await process_frame
	var cleared: bool = not is_instance_valid(boot) and root.get_node_or_null("BootVeil") == null and is_equal_approx(last, 1.0)
	print("ok   " if cleared and climbing else "FAIL ", "progress climbs and veil clears ", last)
	var good: bool = passed and cover and varied and blended and arrived and cleared and climbing
	print("TEST_BOOT ", "PASSED" if good else "FAILED")
	quit(0 if good else 1)
