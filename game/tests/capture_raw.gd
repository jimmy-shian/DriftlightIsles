extends SceneTree

const SIZE := Vector2i(1280, 720)
const LIMIT: int = 400

var _camera: Camera3D
var _out: String


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = ProjectSettings.globalize_path("res://").path_join("../build/capture/raw").simplify_path()
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	var good: bool = true
	for kind: String in BuildRaw.KINDS:
		good = _check(kind) and good
	print("RAW ", "PASS" if good else "FAIL")
	_stage()
	for i: int in BuildRaw.KINDS.size():
		var kind: String = BuildRaw.KINDS[i]
		var spot := Vector3(-3.4 + i * 1.7, 0.0, 0.0)
		if i > 3:
			spot = Vector3(-3.6 + (i - 4) * 1.15, 0.0, 1.7)
		_put(kind, spot, 0.0)
	for level: int in 3:
		for step: int in 5 - level:
			_put("soil", Vector3(-3.0 + step + level, level * 0.5, -3.2), (step + level) % 4 * PI * 0.5)
	for level: int in 3:
		_put("stone", Vector3(3.2, level * 0.5, -3.2), level * PI * 0.5)
		_put("sand", Vector3(4.2, level * 0.5, -3.2), level * PI * 0.5)
		_put("wood", Vector3(6.0, level * 0.5, -3.2), 0.0)
		_put("wood", Vector3(6.0, level * 0.5, -2.7), PI)
	await _shot("all", Vector3(0.0, 4.6, 8.0), Vector3(0.4, 0.2, -0.6), 45.0)
	await _shot("blocks", Vector3(-1.2, 2.2, 3.6), Vector3(-1.0, 0.2, 0.0), 52.0)
	await _shot("ores", Vector3(0.0, 1.6, 4.7), Vector3(0.0, 0.2, 1.7), 60.0)
	await _shot("stairs", Vector3(-2.6, 2.3, 0.6), Vector3(-0.8, 0.6, -3.2), 60.0)
	await _shot("stacks", Vector3(3.2, 2.0, 0.4), Vector3(4.8, 0.7, -3.2), 58.0)
	quit(0 if good else 1)


func _check(kind: String) -> bool:
	var mesh: ArrayMesh = BuildRaw.mesh(kind)
	var span: Vector3 = BuildRaw.BLOCK
	if kind == "wood":
		span = BuildRaw.LOG
	elif ItemCatalog.MINERALS.has(kind):
		span = BuildRaw.ORE
	var box: AABB = mesh.get_aabb()
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var wrong: int = 0
	var volume: float = 0.0
	var top: float = -1.0
	for i: int in range(0, indices.size(), 3):
		var a: Vector3 = points[indices[i]]
		var b: Vector3 = points[indices[i + 1]]
		var c: Vector3 = points[indices[i + 2]]
		var face: Vector3 = (c - a).cross(b - a)
		volume += face.dot(a) / 6.0
		if face.dot((a + b + c) / 3.0 - Vector3(0.0, 0.25, 0.0)) <= 0.0:
			wrong += 1
		for j: int in 3:
			if face.dot(normals[indices[i + j]]) <= 0.0:
				wrong += 1
		var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(0.013, 2.0, 0.007), Vector3.DOWN, a, b, c)
		if hit != null:
			top = maxf(top, (hit as Vector3).y)
	var tris: int = indices.size() / 3
	var hull: int = mesh.create_convex_shape().points.size()
	var good: bool = box.size.distance_to(span) < 0.005 and box.position.distance_to(Vector3(-span.x * 0.5, 0.0, -span.z * 0.5)) < 0.005 and tris <= LIMIT and mesh.get_surface_count() == 1 and wrong == 0 and absf(top - 0.5) < 0.0005 and mesh == BuildRaw.mesh(kind)
	print("RAW ", kind, " pos=", box.position, " size=", box.size, " tris=", tris, " verts=", points.size(), " hull=", hull, " top=", top, " fill=", snappedf(volume / (span.x * span.y * span.z), 0.01), " wrong=", wrong, " ", "ok" if good else "BAD")
	return good


func _stage() -> void:
	var state: SceneState = (load("res://scenes/world/milestone_one.tscn") as PackedScene).get_state()
	var air := WorldEnvironment.new()
	var sun := DirectionalLight3D.new()
	for i: int in state.get_node_count():
		var target: Node = air if state.get_node_name(i) == "WorldEnvironment" else (sun if state.get_node_name(i) == "Sun" else null)
		if target != null:
			for j: int in state.get_node_property_count(i):
				target.set(state.get_node_property_name(i, j), state.get_node_property_value(i, j))
	root.add_child(air)
	root.add_child(sun)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for at: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		tool.set_color(Color("a9b77a").srgb_to_linear())
		tool.set_normal(Vector3.UP)
		tool.add_vertex(Vector3(at.x, 0.0, at.y) * 40.0)
	var floor_view := MeshInstance3D.new()
	floor_view.mesh = tool.commit()
	floor_view.material_override = BuildRaw.mesh("soil").surface_get_material(0)
	root.add_child(floor_view)
	_camera = Camera3D.new()
	root.add_child(_camera)
	_camera.make_current()


func _put(kind: String, at: Vector3, turn: float) -> void:
	var view := MeshInstance3D.new()
	view.mesh = BuildRaw.mesh(kind)
	view.position = at
	view.rotation.y = turn
	root.add_child(view)


func _shot(label: String, from: Vector3, to: Vector3, fov: float) -> void:
	_camera.fov = fov
	_camera.look_at_from_position(from, to)
	for i: int in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
	print("VIEW ", _out.path_join(label + ".png"))
