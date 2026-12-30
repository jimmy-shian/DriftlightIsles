extends SceneTree

const SIZE := Vector2i(1600, 900)
const RADIUS: float = 120.0

var _out: String
var _space: LabSpace = LabSpace.new()
var _body: LabSkyBody
var _camera: Camera3D
var _environment: Environment
var _sky: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _home: Node3D
var _figure: Player
var _shade: MeshInstance3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	_stage()
	var out: Vector3 = Vector3(-0.62, 0.30, -0.72).normalized() * 2400.0
	_body = LabSkyBody.new()
	root.add_child(_body)
	_body.setup(_space, LabSpace.far(out.x, out.y, out.z), RADIUS, 11)
	var toward: Vector3 = out.normalized()
	var side: Vector3 = toward.cross(Vector3.UP).normalized()
	var flat := Vector3(toward.x, 0.0, toward.z).normalized()
	var stand: Vector3 = _home_top() + Vector3.UP * 0.02
	var eye := stand - flat * 11.0 + Vector3.UP * 4.8 + side * 3.0
	var horizon := stand + flat * 40.0 + Vector3.UP * 3.0
	await _view("1_far_day", 0.3, stand, eye, horizon)
	await _view("2_far_night", 0.89, stand, eye, horizon)
	await _view("2b_far_dusk", 0.68, stand, eye, horizon)
	await _travel("3_half_way", 0.3, out - toward * 1200.0, toward)
	var approach := out - toward * 330.0 + Vector3.UP * 60.0
	await _travel("4_approach", 0.3, approach, approach.direction_to(out))
	var above: Vector3 = _body.landing_point()
	await _travel("4b_landing", 0.3, above - toward * 46.0 + Vector3.UP * 12.0, Vector3(toward.x, -0.25, toward.z).normalized())
	_recenter(_body.landing_point())
	var back: Vector3 = -flat
	var foot: Vector3 = _body.landing_point() + back * 44.0
	foot.y = _body.ground_at(foot.x, foot.z)
	await _view("5_look_back", 0.3, foot, foot - back * 6.5 + Vector3.UP * 5.2 + side * 2.4, foot + back * 30.0 - Vector3.UP * 5.0)
	await _view("6_look_back_night", 0.89, foot, foot - back * 6.5 + Vector3.UP * 5.2 + side * 2.4, foot + back * 30.0 - Vector3.UP * 5.0)
	var flank: Vector3 = _body.landing_point() + side * 42.0
	flank.y = _body.ground_at(flank.x, flank.z)
	var up := _body.up_at(flank)
	var tangent := side.slide(up).normalized()
	await _view("7_surface", 0.3, flank, flank - tangent * 4.5 + up * 2.9 + back * 2.6, flank + tangent * 2.5 + up * 0.48 - back * 0.46)
	_body.queue_free()
	await process_frame
	quit()


func _stage() -> void:
	_sky = ProceduralSkyMaterial.new()
	_sky.sun_angle_max = 0.0
	var sky := Sky.new()
	sky.sky_material = _sky
	_environment = Environment.new()
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_energy = 0.75
	var world := WorldEnvironment.new()
	world.environment = _environment
	root.add_child(world)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(-0.8, 0.66, 0.0)
	root.add_child(_sun)
	_camera = Camera3D.new()
	_camera.near = 0.1
	_camera.far = 1500.0
	_camera.fov = 60.0
	root.add_child(_camera)
	_camera.current = true
	_home = Node3D.new()
	root.add_child(_home)
	var spots: Array[Vector3] = [Vector3.ZERO, Vector3(-190.0, -20.0, -120.0), Vector3(150.0, -45.0, -260.0)]
	for i: int in spots.size():
		var isle := LabVolume.island(7 + i, 24.0, 12.0)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count: Vector3i = isle.chunk_count()
		for y: int in count.y:
			for z: int in count.z:
				for x: int in count.x:
					var skin: Dictionary = isle.mesh_chunk(Vector3i(x, y, z))
					if skin.is_empty():
						continue
					for at: int in (skin["faces"] as PackedVector3Array).size():
						tool.set_color((skin["colors"] as PackedColorArray)[at])
						tool.set_normal((skin["normals"] as PackedVector3Array)[at])
						tool.add_vertex((skin["faces"] as PackedVector3Array)[at])
		var look := MeshInstance3D.new()
		look.mesh = tool.commit()
		look.material_override = LabIsland.land_paint()
		look.position = spots[i]
		look.scale = Vector3.ONE * (1.0 + i * 0.6)
		_home.add_child(look)
	_figure = Player.new()
	_figure.visual = Node3D.new()
	_figure.add_child(_figure.visual)
	var turned := Node3D.new()
	turned.rotation.y = PI
	_figure.visual.add_child(turned)
	var rig := TravelerRig.new()
	rig.player = _figure
	turned.add_child(rig)
	root.add_child(_figure)
	_figure.set_physics_process(false)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/contact_shade.gdshader")
	paint.set_shader_parameter("still", 1.0)
	paint.set_shader_parameter("depth", 0.9)
	paint.set_shader_parameter("tone", Color("604551"))
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(3.2, 2.8) * ContactShadows.PLAYER_WIDE
	_shade = MeshInstance3D.new()
	_shade.mesh = sheet
	_shade.material_override = paint
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_shade)


func _home_top() -> Vector3:
	var shape: TriangleMesh = (_home.get_child(0) as MeshInstance3D).mesh.generate_triangle_mesh()
	var hit: Dictionary = shape.intersect_ray(Vector3(0.0, 60.0, 0.0), Vector3.DOWN)
	return hit.get("position", Vector3.ZERO)


func _hour(share: float) -> void:
	_body.set_hour(share)
	var row: Dictionary = DayWeather.PRESETS["day" if share < 0.6 else ("dusk" if share < 0.75 else "night")]
	_sky.sky_top_color = row["top"]
	_sky.sky_horizon_color = row["low"]
	_sky.ground_bottom_color = row["low"]
	_sky.ground_horizon_color = row["low"]
	_environment.ambient_light_color = row["ambient"]
	_sun.light_color = _body.light_color
	_sun.light_energy = _body.light_energy


func _recenter(around: Vector3) -> void:
	var by: Vector3 = (around / 256.0).round() * 256.0
	_space.center = LabSpace.moved(_space.center, by)
	_body.shifted(by)


func _travel(title: String, share: float, at: Vector3, ahead: Vector3) -> void:
	var side := ahead.cross(Vector3.UP).normalized()
	var eye := at - ahead * 6.6 + side * 2.4 + side.cross(ahead) * 2.5
	await _view(title, share, at, eye, at + ahead * 42.0, true)


func _view(title: String, share: float, figure: Vector3, eye: Vector3, target: Vector3, flying: bool = false) -> void:
	_hour(share)
	_figure.position = figure
	_figure.state = Player.State.OPEN_WING if flying else Player.State.GROUND
	_figure.visual.basis = Basis.looking_at((target - figure).slide(Vector3.UP))
	_shade.visible = false
	_camera.look_at_from_position(eye, target)
	var middle: Vector3 = _space.to_scene(LabSpace.far(0.0, 0.0, 0.0))
	var away: float = eye.distance_to(middle)
	var share_home: float = minf(1.0, 1100.0 / maxf(away, 0.001))
	_home.transform = Transform3D(Basis.from_scale(Vector3.ONE * share_home), eye + (middle - eye) * share_home)
	for node: Node3D in [_figure, _camera, _home]:
		node.reset_physics_interpolation()
	for i: int in 90:
		await physics_frame
		_body.follow(figure)
	_body.reset_physics_interpolation()
	if not flying:
		var hit: Dictionary
		var up := Vector3.UP
		if _body.stage == LabSkyBody.Stage.NEAR:
			up = _body.up_at(figure)
			var ray := PhysicsRayQueryParameters3D.create(figure + up * 2.0, figure - up * 2.0, 1)
			hit = _body.get_world_3d().direct_space_state.intersect_ray(ray)
		else:
			var shape := (_home.get_child(0) as MeshInstance3D).mesh.generate_triangle_mesh()
			hit = shape.intersect_ray(figure + Vector3.UP, Vector3.DOWN)
		if hit.is_empty():
			push_error("找不到落腳點 " + title)
			quit(1)
			return
		var normal: Vector3 = hit["normal"]
		_figure.position = hit["position"]
		_figure.visual.basis = Basis.looking_at((target - _figure.position).slide(up), up)
		_figure.reset_physics_interpolation()
		_shade.transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), _figure.position + normal * ContactShadows.LIFT)
		_shade.visible = true
		_shade.reset_physics_interpolation()
	for i: int in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(_out.path_join("sky_" + title + ".png"))
	if result != OK:
		push_error("天體實拍寫入失敗 " + title)
		quit(1)
	print("VIEW ", title, " stage ", _body.stage, " chunks ", _body.chunk_total(), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " prims ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
