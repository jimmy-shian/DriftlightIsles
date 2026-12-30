extends SceneTree

const SCENE := "res://scenes/samples/arch_zone.tscn"
const ZONE_BUDGET := 80000
const TRAVELER_BUDGET := 8000

var failures := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	var zone: ArchZone = scene.get_node("ArchZone")
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ArchZone.ASSET_DIR + "layout.json"))
	_check(zone.asset_names.size() == layout["instances"].size(), "all layout assets placed")
	_check(zone.triangle_count > 0 and zone.triangle_count <= ZONE_BUDGET, "zone triangles %d" % zone.triangle_count)
	var traveler := zone.get_node_or_null("traveler") as MeshInstance3D
	_check(traveler != null, "traveler exists")
	if traveler:
		var count := zone._triangles(traveler.mesh)
		_check(count > 0 and count <= TRAVELER_BUDGET, "traveler triangles %d" % count)
		var height := traveler.get_aabb().size.y * traveler.scale.y
		_check(height > 1.0 and height < 2.5, "traveler height %.2f" % height)
	for child in zone.get_children():
		var mesh: Mesh = child.mesh if child is MeshInstance3D else child.multimesh.mesh
		for i in mesh.get_surface_count():
			_check(mesh.surface_get_material(i) is ShaderMaterial, "%s surface %d material" % [child.name, i])
	print("TEST_ARCH_ZONE ", "PASSED" if failures == 0 else "FAILED %d" % failures)
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		print("FAIL ", label)
	elif not label.contains("surface"):
		print("OK ", label)
