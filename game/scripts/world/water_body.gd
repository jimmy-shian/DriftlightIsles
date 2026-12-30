class_name WaterBody
extends Node3D

const GROUP: StringName = &"water_body"
const SKY_POOL_AT: Vector3 = Vector3(138.0, 11.0, 96.0)
const SEGMENTS: int = 48
const RINGS: int = 16
const WADE_SHARE: float = 0.2

@export var radius: float = 14.0
@export var depth: float = 5.0
@export var rim: float = 3.0
@export var built: bool = true
@export var ragged: bool = false

var flow: Vector3 = Vector3.ZERO


func _ready() -> void:
	add_to_group(GROUP)
	if built:
		_build()


func surface_y() -> float:
	return global_position.y


func level_at(_point: Vector3) -> float:
	return surface_y()


func covers(point: Vector3) -> bool:
	var flat := Vector2(point.x - global_position.x, point.z - global_position.z)
	return flat.length() < radius and point.y > global_position.y - depth_at(point) - 1.0 and point.y < global_position.y + 1.5


func depth_at(point: Vector3) -> float:
	var flat := Vector2(point.x - global_position.x, point.z - global_position.z)
	return depth * floor_profile(flat.length() / radius)


func flow_at(_point: Vector3) -> Vector3:
	return flow


func wade_flow(point: Vector3) -> Vector3:
	return flow_at(point) * WADE_SHARE * smoothstep(0.4, 1.0, level_at(point) - point.y)


static func floor_profile(ratio: float) -> float:
	return maxf(1.0 - pow(clampf(ratio, 0.0, 1.0), 2.5), 0.0)


static func shore_shift(angle: float) -> float:
	return 0.022 * (1.0 + 0.62 * sin(3.0 * angle + 0.7) + 0.38 * sin(7.0 * angle + 1.9))


static func find(tree: SceneTree, point: Vector3) -> WaterBody:
	for node: Node in tree.get_nodes_in_group(GROUP):
		var body := node as WaterBody
		if body != null and body.covers(point):
			return body
	return null


func _build() -> void:
	var soft := SoftMaterials.new(false, 1.2)
	var outer: float = radius + rim
	var profile: Array[Vector3] = []
	for i: int in RINGS + 1:
		var r: float = float(i) / RINGS * radius
		profile.append(Vector3(r, -depth * floor_profile(r / radius), 0.0))
	profile.append(Vector3(radius + rim * 0.25, 0.3, 1.0))
	profile.append(Vector3(radius + rim * 0.6, 0.42, 1.0))
	profile.append(Vector3(outer, 0.15, 1.0))
	var basin: ArrayMesh = _lathe(profile, Color("d9c9a3"), Color("8fae7c"), Color("6f8f86"))
	var under: Array[Vector3] = [Vector3(outer, 0.15, 1.0), Vector3(outer * 0.92, -depth * 0.45, 2.0), Vector3(outer * 0.7, -depth - 1.6, 2.0), Vector3(outer * 0.4, -depth - 5.0, 2.0), Vector3(0.0, -depth - 9.0, 2.0)]
	var keel: ArrayMesh = _lathe(under, Color("a89584"), Color("b7a28e"), Color("8a7a70"))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var bed := ShaderMaterial.new()
	bed.shader = preload("res://shaders/pool_bed.gdshader")
	bed.set_shader_parameter("grain", preload("res://assets/textures/soft_grain.png"))
	bed.set_shader_parameter("land_tiles", SoftMaterials.LAND_TILES)
	bed.set_shader_parameter("meadow_paper", preload("res://assets/textures/meadow_wash.png"))
	bed.set_shader_parameter("water_line", global_position.y)
	for mesh: ArrayMesh in [basin, keel]:
		var view := MeshInstance3D.new()
		view.mesh = mesh
		view.material_override = bed if mesh == basin else soft.surface
		add_child(view)
		var shape := CollisionShape3D.new()
		var faces := ConcavePolygonShape3D.new()
		faces.backface_collision = true
		faces.set_faces(mesh.get_faces())
		shape.shape = faces
		body.add_child(shape)
	add_surface()
	_decorate(soft)


func add_surface(shore_reach: float = 0.42) -> void:
	var surface := MeshInstance3D.new()
	surface.mesh = _disc(radius * 0.995)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/pool_water.gdshader")
	material.set_shader_parameter("grain", preload("res://assets/textures/soft_grain.png"))
	material.set_shader_parameter("land_tiles", SoftMaterials.LAND_TILES)
	material.set_shader_parameter("shore_reach", shore_reach)
	material.set_shader_parameter("frayed", 1.0 if ragged else 0.0)
	surface.material_override = material
	ShaderFeed.watch(material)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)


func _decorate(soft: SoftMaterials) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11
	var pebble: ArrayMesh = _blob(Color("a9b4ae"))
	var stone: ArrayMesh = _blob(Color("a89584"))
	for i: int in 26:
		var spot: Vector3 = _bed_point(random, 0.82)
		var size: float = random.randf_range(0.25, 0.9)
		_scatter(pebble, soft.surface, spot, Vector3(size, size * 0.55, size * random.randf_range(0.7, 1.2)), random.randf() * TAU)
	_plant_weeds(random)
	for i: int in 24:
		var angle: float = float(i) / 24.0 * TAU + random.randf() * 0.2
		var level: float = random.randf_range(0.2, 0.9)
		var reach: float = (radius + rim) * (1.0 - level * 0.45)
		var size: float = random.randf_range(1.2, 2.8)
		_scatter(stone, soft.surface, Vector3(cos(angle) * reach, -1.3 - level * (depth + 3.0), sin(angle) * reach), Vector3(size, size * 1.3, size), angle)
	for i: int in 12:
		var angle: float = float(i) / 12.0 * TAU + 0.13
		var size: float = random.randf_range(0.35, 0.8)
		_scatter(stone, soft.surface, Vector3(cos(angle) * (radius + rim * 0.7), 0.35, sin(angle) * (radius + rim * 0.7)), Vector3(size, size * 0.7, size), angle)


func _bed_point(random: RandomNumberGenerator, spread: float) -> Vector3:
	var angle: float = random.randf() * TAU
	var ratio: float = sqrt(random.randf()) * spread
	return Vector3(cos(angle) * ratio * radius, -depth * floor_profile(ratio), sin(angle) * ratio * radius)


func _plant_weeds(random: RandomNumberGenerator) -> void:
	var weeds := MultiMesh.new()
	weeds.transform_format = MultiMesh.TRANSFORM_3D
	weeds.use_custom_data = true
	weeds.mesh = SeaweedBed.tuft()
	weeds.instance_count = 72
	var root := Vector3.ZERO
	for i: int in weeds.instance_count:
		if i % 3 == 0:
			root = _bed_point(random, 0.74)
		var foot: Vector3 = root + Vector3(random.randf_range(-0.5, 0.5), 0.0, random.randf_range(-0.5, 0.5)) * float(i % 3)
		foot.y = -depth * floor_profile(Vector2(foot.x, foot.z).length() / radius) - 0.05
		var tall: float = minf(random.randf_range(1.1, 2.2), maxf(-foot.y - 0.35, 0.3))
		var wide: float = random.randf_range(0.9, 1.3)
		weeds.set_instance_transform(i, Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled_local(Vector3(wide, tall, wide)), foot))
		var run: Vector2 = Vector2(-foot.z, foot.x) / radius * SeaweedBed.SWIRL
		weeds.set_instance_custom_data(i, Color(random.randf(), random.randf(), run.x, run.y))
	var view := MultiMeshInstance3D.new()
	view.name = "Weeds"
	view.multimesh = weeds
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = 90.0
	view.extra_cull_margin = 1.4
	add_child(view)


func _blob(color: Color) -> ArrayMesh:
	var source := SphereMesh.new()
	source.radius = 1.0
	source.height = 2.0
	source.radial_segments = 12
	source.rings = 7
	var arrays: Array = source.get_mesh_arrays()
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color.srgb_to_linear())
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _scatter(mesh: ArrayMesh, material: Material, at: Vector3, size: Vector3, turn: float) -> void:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	view.transform = Transform3D(Basis(Vector3.UP, turn).scaled_local(size), at)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.visibility_range_end = 120.0
	add_child(view)


func _lathe(profile: Array[Vector3], inner: Color, grass: Color, deep: Color) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in profile.size():
		for j: int in SEGMENTS + 1:
			var angle: float = float(j) / SEGMENTS * TAU
			var wobble: float = 1.0 + (0.05 * sin(angle * 3.0) + 0.03 * sin(angle * 7.0)) * (1.0 if profile[i].x > radius else 0.0)
			var color: Color = inner
			if profile[i].z == 1.0:
				color = grass
			elif profile[i].y < -depth * 0.5:
				color = inner.lerp(deep, clampf((-profile[i].y / depth - 0.5) * 2.0, 0.0, 1.0))
			tool.set_color(color.srgb_to_linear())
			tool.set_smooth_group(0)
			tool.add_vertex(Vector3(cos(angle) * profile[i].x * wobble, profile[i].y, sin(angle) * profile[i].x * wobble))
	_stitch(tool, profile.size() - 1)
	tool.generate_normals()
	return tool.commit()


func _disc(reach: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = 24
	for i: int in rings + 1:
		var r: float = float(i) / rings * reach
		for j: int in SEGMENTS + 1:
			var angle: float = float(j) / SEGMENTS * TAU
			var bend: float = shore_shift(-angle) * smoothstep(11.0, 16.0, r) if ragged else 0.0
			var deep: float = floor_profile(r * (1.0 + bend) / radius)
			tool.set_color(Color(deep, 0.0, 0.0, 1.0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(cos(angle) * r, 0.0, sin(angle) * r))
	_stitch(tool, rings)
	return tool.commit()


func _stitch(tool: SurfaceTool, rings: int) -> void:
	var width: int = SEGMENTS + 1
	for i: int in rings:
		for j: int in SEGMENTS:
			var a: int = i * width + j
			var b: int = a + width
			for index: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(index)
