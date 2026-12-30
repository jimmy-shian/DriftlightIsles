extends MeshInstance3D

# 地面的四角跟著實際落點，保留中央地形。門前的尖筆觸指向入口，受阻改為交叉。
var _ready_mesh: ArrayMesh
var _blocked_mesh: ArrayMesh


func _init() -> void:
	name = "PlacementGuide"
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.vertex_color_use_as_albedo = true
	ink.vertex_color_is_srgb = true
	material_override = ink


func prepare(bounds: AABB, front: Vector3, opening: Vector3, raised: bool) -> void:
	var half := bounds.size * 0.5
	var center := bounds.get_center()
	center.y = 0.15 if raised else 0.06
	var side := Vector3(front.z, 0.0, -front.x)
	var reach := half.dot(front.abs()) + 0.45
	var marker := center + front * reach + side * (opening - center).dot(side)
	_ready_mesh = _mark(center, half, marker, front, side, true)
	_blocked_mesh = _mark(center, half, marker, front, side, false)


func update_pose(pose: Transform3D, valid: bool) -> void:
	transform = pose
	mesh = _ready_mesh if valid else _blocked_mesh
	visible = true


func _mark(center: Vector3, half: Vector3, marker: Vector3, front: Vector3, side: Vector3, valid: bool) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shade := Color("226962") if valid else Color("9e3e2b")
	var light := Color("ffecac") if valid else Color("ffcaad")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var corner := center + Vector3((half.x + 0.16) * x, 0, (half.z + 0.16) * z)
			_stroke(tool, corner, corner - Vector3.RIGHT * x * minf(half.x + 0.08, 0.76), shade, light)
			_stroke(tool, corner, corner - Vector3.BACK * z * minf(half.z + 0.08, 0.76), shade, light)
	for s: float in [-1.0, 1.0]:
		var start := marker - front * 0.22
		if not valid:
			start -= side * s * 0.26
		_stroke(tool, start, marker + front * 0.22 + side * s * 0.26, shade, light)
	return tool.commit()


func _stroke(tool: SurfaceTool, start: Vector3, end: Vector3, shade: Color, light: Color) -> void:
	var normal := (end - start).normalized().cross(Vector3.UP)
	var a := start + normal * 0.092
	var b := start - normal * 0.092
	var tip := start.lerp(end, 0.48) + Vector3.UP * 0.085
	var rim := [a, b, end]
	for i: int in 3:
		tool.set_color(shade)
		tool.add_vertex(rim[i])
		tool.add_vertex(rim[(i + 1) % 3])
		tool.set_color(light)
		tool.add_vertex(tip)
