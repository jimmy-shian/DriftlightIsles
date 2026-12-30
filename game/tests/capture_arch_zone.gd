extends SceneTree

const SCENE := "res://scenes/samples/arch_zone.tscn"
const SIZE := Vector2i(1600, 900)
const VIEWS := {
	"sample": [Vector3(4.7, 4.7, 15.8), Vector3(1.5, 4.15, 3.8), 44.1],
	"wide": [Vector3(24.0, 17.0, 30.0), Vector3(0.0, 2.0, -2.0), 44.1],
	"traveler": [],
	"front": [],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var camera: Camera3D = scene.get_node("Camera")
	var zone: ArchZone = scene.get_node("ArchZone")
	var traveler: Node3D = zone.get_node("traveler")
	print("RENDERER ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_video_adapter_api_version())
	print("ZONE_TRIS ", zone.triangle_count)
	for view: String in VIEWS:
		var spec: Array = VIEWS[view]
		if spec.is_empty():
			var at := traveler.global_position
			var toward := (camera.global_position * Vector3(1, 0, 1) - at * Vector3(1, 0, 1)).normalized()
			if view == "front":
				toward = traveler.global_basis.z.normalized()
			spec = [at + toward * 3.2 + Vector3(0, 1.5, 0), at + Vector3(0, 0.9, 0), 40.0]
		camera.fov = spec[2]
		camera.look_at_from_position(spec[0], spec[1])
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("godot_" + view + ".png"))
		print("VIEW ", view, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
