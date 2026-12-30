extends SceneTree

const SIZE := Vector2i(1280, 720)

var _scene: MilestoneOne
var _camera: Camera3D
var _out: String


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	var stories: StorySystem = _scene.gameplay.stories
	if not stories.ruins.is_settled:
		await stories.ruins.settled
	if _scene.gameplay.sky != null:
		_scene.gameplay.sky.time_choice = "day"
		_scene.gameplay.sky.weather_choice = "clear"
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.touch.visible = false
	_scene.gameplay.hud.visible = false
	_scene.gameplay.hints.layer = -100
	_camera = _scene.follow.get_node("Camera3D")
	_camera.fov = 58.0
	await _wait(30)
	var views: Dictionary = {
		"stream": ["forest_stream", Vector3(0.3, 1.9, 9.8), Vector3(-0.4, 0.4, 0)], "tree": ["forest_tree", Vector3(2.2, 2.4, 5.0), Vector3(-0.5, 0.7, 0)],
		"court": ["water_court", Vector3(-17, 9, 13), Vector3(0, -2, 0)], "court_under": ["water_court", Vector3(-5.5, -1.6, 5.5), Vector3(4, -3.2, -1)],
		"reeds": ["water_reeds", Vector3(2.5, 2.2, 8.5), Vector3(0.6, 1.8, 0)], "shore": ["water_stone", Vector3(-1.5, 2.0, 6.5), Vector3(0, 0.2, 0)],
		"terrace": ["sky_terrace", Vector3(5, 4.4, 9), Vector3(0, 0.6, 0)], "cliff": ["sky_cliff", Vector3(9, 3.5, 9), Vector3(0, -0.6, 1)],
		"cave": ["cold_cave", Vector3(4, 2.0, 16), Vector3(0, 2.6, 4)], "pool": ["cold_pool", Vector3(-3, 3.4, 7.5), Vector3(0, 0.6, 0)],
		"trace": ["cold_trace", Vector3(1.5, 2.6, 10), Vector3(0, 2.2, 0)], "perch": ["home_fall", Vector3(12, 5, 20), Vector3(-2, -1, 0)],
	}
	for view: String in views:
		var site: Dictionary = stories.ruins.site(views[view][0])
		var turn := Basis(Vector3.UP, float(site["yaw"]))
		_scene.player.global_position = (site["at"] as Vector3) + turn * Vector3(-4.0, 1.5, 6.0)
		_camera.look_at_from_position(site["at"] + turn * (views[view][1] as Vector3), site["at"] + turn * (views[view][2] as Vector3))
		await _shot("ruin_" + view, 12)
	for id: String in stories.ruins.shows:
		var stone: Dictionary = stories.ruins.stones[id]
		var place: Dictionary = stories.ruins.shows[id]
		var name: String = id.trim_prefix("story.").replace(".", "_")
		_put(stone["at"] + Vector3(1.0, 0.4, 1.9).rotated(Vector3.UP, stone["yaw"]))
		_camera.look_at_from_position(stone["at"] + Vector3(1.6, 2.1, 5.2).rotated(Vector3.UP, stone["yaw"]), stone["at"] + Vector3.UP * 0.8)
		await _wait(30)
		stories.scan()
		await _shot("stone_" + name, 2)
		var turn := Basis(Vector3.UP, float(place["yaw"]))
		print("SHOW ", id, " ", stories.play_show(id))
		_camera.look_at_from_position(place["at"] + turn * Vector3(1.5, 3.0, 9.8), place["at"] + turn * Vector3(0, 0.9, 0))
		await create_timer(4.5).timeout
		await _shot("show_" + name, 1)
		stories.stop_show()
		await create_timer(2.6).timeout
	var layer := CanvasLayer.new()
	layer.layer = 4
	root.add_child(layer)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := StoryPanel.new()
	panel.setup(_scene.gameplay)
	center.add_child(panel)
	_put(stories.ruins.stones["story.lan_xu.clouds"]["at"] + Vector3(0.0, 0.4, 2.0))
	_camera.look_at_from_position(stories.ruins.stones["story.lan_xu.clouds"]["at"] + Vector3(2.0, 2.4, 6.0), stories.ruins.stones["story.lan_xu.clouds"]["at"] + Vector3.UP)
	await _wait(30)
	panel.open_story("story.lan_xu.clouds")
	await _shot("panel_story", 6)
	panel.turn(1)
	await _shot("panel_page2", 4)
	for id: String in ["story.v02.local.l01", "story.mu_ling.leaves"]:
		panel.open_story(id)
	panel.open()
	panel.show_island("forest")
	await _shot("panel_overview", 4)
	panel.show_island("summary")
	await _shot("panel_summary", 4)
	quit()


func _wait(count: int) -> void:
	for i: int in count:
		await process_frame


func _put(at: Vector3) -> void:
	_scene.player.velocity = Vector3.ZERO
	_scene.player._set_state(Player.State.GROUND)
	_scene.player.global_position = at


func _shot(view: String, settle: int) -> void:
	await _wait(settle)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(view + ".png"))
	print("VIEW ", view, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
