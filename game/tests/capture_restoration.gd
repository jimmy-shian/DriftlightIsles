extends SceneTree

const SIZE := Vector2i(1280, 720)
const VIEWS: Dictionary = {
	"restore.home.pond": [Vector3(-13, 9, 6), Vector3(-26, 3, -6)],
	"restore.forest.stream": [Vector3(-338, 20, -76), Vector3(-347, 13.5, -88)],
	"restore.water.shore": [Vector3(281, -1.5, -209), Vector3(286, -7, -227)],
	"restore.sky.terrace": [Vector3(36, 80, -412), Vector3(26, 74, -426)],
	"restore.cold.pool": [Vector3(352, 48, 250), Vector3(340, 41.5, 239)],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.persist = false
	root.add_child(scene)
	while not scene.is_node_ready():
		await process_frame
	var stories: StorySystem = scene.gameplay.stories
	scene.gameplay.sky.time_choice = "day"
	scene.gameplay.sky.weather_choice = "clear"
	scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	scene.touch.visible = false
	scene.gameplay.hud.visible = false
	scene.gameplay.hints.layer = -100
	stories.events.process_mode = Node.PROCESS_MODE_DISABLED
	var camera: Camera3D = scene.follow.get_node("Camera3D")
	camera.fov = 55.0
	while not stories.restoration.ready_to_grow():
		await physics_frame
	scene.gameplay.hints.dismiss("move")
	await _wait(30)
	for id: String in VIEWS:
		camera.look_at_from_position(VIEWS[id][0], VIEWS[id][1])
		scene.player.global_position = VIEWS[id][0] + Vector3.UP * 30.0
		await _wait(20)
		await _shot(out, id + "_before")
		for effect: Dictionary in stories.registry.events[id]["effects"]:
			print(id, " ", effect["effect_id"], " ", stories.restoration.apply(id, effect), " ", stories.restoration.visible_plants(id, effect["effect_id"]))
		for plot: Dictionary in stories.restoration.plots.values():
			plot["grown"] = 0.99
		await _wait(40)
		await _shot(out, id + "_after")
	quit()


func _wait(count: int) -> void:
	for i: int in count:
		await process_frame


func _shot(out: String, view: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(view.replace(".", "_") + ".png"))
	print("VIEW ", view, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
