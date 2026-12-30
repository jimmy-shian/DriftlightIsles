class_name FloraShore
extends Node3D

const CELL: float = 26.0
const SEEN: float = 52.0

var count: int = 0


func _ready() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(Flora.DIR + "flora.json"))
	if not data is Dictionary:
		push_error("missing flora.json")
		return
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/flora_ripple.gdshader")
	skin.render_priority = 1
	ShaderFeed.watch(skin)
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	sheet.material = skin
	var cells: Dictionary[Vector2i, Array] = {}
	for spot: Array in data["shore"]:
		var cell := Vector2i(floori(float(spot[0]) / CELL), floori(float(spot[2]) / CELL))
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(spot)
		count += 1
	for cell: Vector2i in cells:
		_lay(cells[cell], sheet)


func _lay(rows: Array, sheet: PlaneMesh) -> void:
	var rings: MultiMesh = SoftMaterials.crowd(sheet, rows.size())
	var box := AABB()
	for i: int in rows.size():
		var at := Vector3(rows[i][0], rows[i][1], rows[i][2])
		rings.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(rows[i][3], 1.0, rows[i][3])), at))
		rings.set_instance_color(i, Color.WHITE)
		rings.set_instance_custom_data(i, Color(rows[i][4], 0.0, 0.0, 0.0))
		var own := AABB(at - Vector3(1.6, 0.2, 1.6), Vector3(3.2, 0.4, 3.2))
		box = own if i == 0 else box.merge(own)
	var view: MultiMeshInstance3D = SoftMaterials.crowd_view(rings)
	view.custom_aabb = box
	view.visibility_range_end = SEEN + box.size.length() * 0.5
	add_child(view)
