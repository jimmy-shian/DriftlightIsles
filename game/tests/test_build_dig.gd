extends Persona

var _spot: Vector3 = Vector3.INF


func _initialize() -> void:
	title = "TEST_BUILD_DIG"
	_run()


func _run() -> void:
	wipe("user://persona/build_dig.json")
	await open("user://persona/build_dig.json")
	var dig: DigSystem = game.dig
	for i: int in 3000:
		if dig.pits.is_idle() and dig.pits.ready_at(player.global_position) and dig.ores.grown:
			break
		await process_frame
	for i: int in 160:
		var at: Vector3 = Vector3(cos(i * 2.399), 0.0, sin(i * 2.399)) * sqrt(i) * 5.5
		var hit: Dictionary = ground(at + Vector3.UP * 4.0)
		if not hit.is_empty() and dig.refusal(hit["position"], 1) == "" and dig.refusal(hit["position"], 4) == "":
			_spot = hit["position"]
			break
	check("找到可挖的地面", _spot.is_finite())
	for kind: String in ["stone", "flower", "soil"]:
		for i: int in 6:
			game.inventory.add(kind, {"origin": "home"})
	await _undo_after_dig()
	await _plant_then_fill()
	await _undo_after_fill()
	await _take_back()
	await _melting()
	finish()


func _work(fill: bool) -> bool:
	var begun: bool = game.dig.fill() if fill else game.dig.dig()
	for i: int in 400:
		await steps(1)
		if not game.dig.busy() and game.dig.pits.is_idle():
			break
	return begun


func _face() -> void:
	await put(_spot + Vector3(0.0, 0.3, 1.35), 0.0)
	player.visual.global_rotation.y = 0.0


func _stand_block() -> void:
	build.set_active(true)
	build.begin("raw_stone")
	build._fixed = true
	build._fixed_point = ground(_spot)["position"]
	build._update_ghost()
	check("放下石塊", build.confirm(), build.placement_hint())
	build.cancel()
	build.select_group(int(build._entries[-1]["group"]))
	build.remove_selected()
	build.set_active(false)
	await steps(3)


func _undo_once() -> void:
	build.set_active(true)
	build.undo()
	await steps(3)


func _undo_after_dig() -> void:
	await put(_spot + Vector3(0.0, 0.3, 4.0), 0.0)
	await _stand_block()
	var before: Dictionary = shares()
	await _face()
	for i: int in 3:
		check("挖第 %d 層" % (i + 1), await _work(false))
	await put(_spot + Vector3(0.0, 0.3, 4.0), 0.0)
	var held: int = game.inventory.count("stone")
	await _undo_once()
	var loose: Array = build._entries.filter(func(entry: Dictionary) -> bool: return not build._supported(build._members(build._cluster(entry["group"]))))
	check("挖坑後復原不會把石塊放在半空", loose.is_empty() and game.inventory.count("stone") + build.count() == held, [build.count(), loose])
	check("挖坑後材料不減少", int(shares()["stone"]) == int(before["stone"]))
	build.set_active(false)
	build.import_state([])
	await steps(3)


func _plant_then_fill() -> void:
	var garden: Garden = game.life.garden
	var had: int = garden.count()
	var bottom: Vector3 = ground(_spot)["position"]
	check("坑底可以種花", garden.plant("meadow", bottom), garden.plant_reason("meadow", bottom))
	await _face()
	for i: int in 3:
		check("填第 %d 層" % (i + 1), await _work(true))
	await steps(60)
	var level: float = (ground(_spot)["position"] as Vector3).y
	check("坑填平後花長在地面上", garden.count() == had + 1 and absf(garden._plants[-1].at.y - level) < 0.1, [garden._plants[-1].at.y, level])
	garden.pick_near(garden._plants[-1].at)


func _undo_after_fill() -> void:
	await _face()
	for i: int in 3:
		await _work(false)
	await put(_spot + Vector3(0.0, 0.3, 4.0), 0.0)
	await _stand_block()
	await _face()
	for i: int in 3:
		check("填平第 %d 層" % (i + 1), await _work(true))
	await put(_spot + Vector3(0.0, 0.3, 4.0), 0.0)
	await _undo_once()
	var hit: Dictionary = ground(_spot)
	check("填坑後復原不會把石塊埋進土裡", build.count() == 0 or (hit["collider"] as Node).has_meta("piece"), build.count())
	build.set_active(false)
	build.import_state([])
	await steps(3)


func _take_back() -> void:
	var isle: ShapeIsle = game.shape
	await put(isle.landing_point() + Vector3.UP * 0.5)
	var spot: Vector3 = isle.root_land().to_scene(Vector3(6, isle.root_land().volume.top_at(Vector3(6, 0, 6)), 6))
	for i: int in 3:
		isle.dig(spot)
	check("還原地貌", isle.restore(isle.preview()) == "" and isle.can_take_back())
	var before: PackedByteArray = isle.root_land().volume.data.duplicate()
	build._add_entry("raw_stone", spot, 0, 900)
	await steps(3)
	check("還原後蓋了建物，不能抽換腳下的地形", isle.loaded() and isle.take_back() != "" and isle.root_land().volume.data == before)
	build.import_state([])
	await steps(3)
	check("移走建物後可以取消還原", isle.take_back() == "" and isle.root_land().volume.data != before)


func _bed(at: Vector3) -> int:
	var ray := PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 12.0, 1)
	var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(ray)
	return -100 if hit.is_empty() else roundi((hit["position"] as Vector3).y)


func _melting() -> void:
	var pond: PondWater = scene.world.pond
	var at: Vector3 = Vector3.INF
	for x: int in range(-28, 36, 2):
		for z: int in range(-46, 2, 2):
			var spot := Vector3(x + 0.5, pond.surface_y(), z + 0.5)
			if pond.over_water(spot) and game.fishing._open_water(spot) and roundi(spot.y) - _bed(spot) in range(1, 5) and (not at.is_finite() or pond.depth_at(spot) > pond.depth_at(at)):
				at = spot
	game._place_player(at + Vector3(0.0, 1.0, 9.0), 0.0, true)
	var power: ElementPower = game.life.power
	check("水面結冰", power.freeze(at), power.freeze_reason(at))
	await steps(60)
	game.inventory.add("stone", {"origin": "home"})
	var before: Dictionary = shares()
	build.set_active(true)
	build.begin("raw_stone")
	build._fixed = true
	build._fixed_point = at + Vector3.UP * ElementPower.ICE_LIFT
	build._update_ghost()
	check("在冰面放下石塊", build.confirm(), build.placement_hint())
	build.set_active(false)
	await steps(5)
	var high: float = (build._entries[-1]["position"] as Vector3).y
	power.advance(ElementPower.ICE_SECONDS + 1.0)
	await steps(500)
	check("冰融化後石塊沉到水底", power.ice_count() == 0 and (build._entries[-1]["position"] as Vector3).y < high - 0.5 and build._supported([build._entries[-1]] as Array[Dictionary]), [high, build._entries[-1]["position"]])
	check("融冰後材料不減少", shares() == before)
