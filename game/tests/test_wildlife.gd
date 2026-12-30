extends SceneTree

const SECONDS: int = 40

var _failures: int = 0
var _scene: MilestoneOne
var _life: Wildlife
var _camera: Camera3D


func _initialize() -> void:
	_run()


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1


func _run() -> void:
	var parts: PackedStringArray = OS.get_cmdline_user_args()
	if parts.is_empty():
		parts = ["home", "isles", "habits"]
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	for i: int in 20:
		await physics_frame
	_life = _scene.scenery.wildlife
	_put("weather", "clear")
	_put("time", "day")
	_scene.follow.process_mode = Node.PROCESS_MODE_DISABLED
	_camera = _scene.follow.get_node("Camera3D")
	_camera.top_level = true
	_check("wildlife ready", _life.roaming())
	var wanted: int = 0
	for herd: Dictionary in Wildlife.HERDS:
		wanted += int(herd["count"])
	_check("every animal has ground", _life.animals.size() == wanted, "%d of %d" % [_life.animals.size(), wanted])
	if "home" in parts:
		await _roam([Vector3(5, 20, 20), _scene.world.point("isle_center") + Vector3(0, 20, 0)])
	if "isles" in parts:
		var stops: Array[Vector3] = []
		for id: String in ["wetland", "windland", "caveland", "coldland"]:
			stops.append(_scene.world.isles.center(id) + Vector3(0, 20, 0))
		await _roam(stops)
	if "habits" in parts:
		await _habits()
	print("TEST_WILDLIFE ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _put(key: String, value: String) -> void:
	_scene.gameplay.settings.put(key, value)


func _wait(seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		await physics_frame


func _herd(index: int) -> Array[Wildlife.Animal]:
	var found: Array[Wildlife.Animal] = []
	for animal: Wildlife.Animal in _life.animals:
		if animal.herd == index:
			found.append(animal)
	return found


func _find(kind: String) -> int:
	for i: int in Wildlife.HERDS.size():
		if Wildlife.HERDS[i]["kind"] == kind:
			return i
	return -1


func _roam(stops: Array[Vector3]) -> void:
	var start: Dictionary = {}
	var moved: Dictionary = {}
	var fell: Array[String] = []
	var wet: Array[String] = []
	var strayed: Array[String] = []
	var ticks: Array[String] = []
	for animal: Wildlife.Animal in _life.animals:
		start[animal] = animal.at
	for stop: Vector3 in stops:
		_camera.global_position = stop
		for i: int in SECONDS * 60:
			await physics_frame
			if i % 30 != 0:
				continue
			for animal: Wildlife.Animal in _life.animals:
				if animal.at.distance_to(stop) > Wildlife.AWAKE or animal.mood == Wildlife.Mood.FLY:
					continue
				var kind: String = _life.kind_of(animal)
				moved[animal] = maxf(moved.get(animal, 0.0), animal.at.distance_to(start[animal]))
				var hit: Dictionary = _life.ground_at(animal.at + Vector3.UP * 1.0, 3.0)
				if hit.is_empty() or absf((hit["position"] as Vector3).y - animal.at.y) > 0.4:
					fell.append("%s %s" % [kind, animal.at])
				if not _life.dry(animal.herd, animal.at + Vector3.UP * 0.1):
					wet.append("%s %s" % [kind, animal.at])
				if Vector2(animal.at.x - start[animal].x, animal.at.z - start[animal].z).length() > float(Wildlife.HERDS[animal.herd]["reach"]) * 2.0 + 4.0:
					strayed.append(kind)
				if animal.beat < 0.0 or animal.beat > TAU:
					ticks.append(kind)
	_check("feet on ground", fell.is_empty(), [fell.size(), fell.slice(0, 4)])
	_check("never in water", wet.is_empty(), [wet.size(), wet.slice(0, 4)])
	_check("stay near home", strayed.is_empty(), strayed.slice(0, 4))
	_check("walk cycle stays precise", ticks.is_empty(), ticks.slice(0, 4))
	var walkers: int = 0
	var lazy: Array[String] = []
	for animal: Wildlife.Animal in moved:
		if moved[animal] > 0.8:
			walkers += 1
		else:
			lazy.append(_life.kind_of(animal))
	_check("most animals walked", walkers >= moved.size() * 0.75, "%d of %d %s" % [walkers, moved.size(), lazy])


func _habits() -> void:
	_camera.global_position = Vector3(20, 14, 34)
	await _wait(25.0)
	for index: int in Wildlife.HERDS.size():
		if Wildlife.HERDS[index]["kind"] in Wildlife.FOLLOWERS and _life._homes[index].distance_to(_camera.global_position) < 90.0:
			var herd: Array[Wildlife.Animal] = _herd(index)
			var worst: float = 0.0
			for animal: Wildlife.Animal in herd:
				worst = maxf(worst, animal.at.distance_to(herd[0].at))
			_check("herd %d keeps together" % index, worst < 11.0, worst)
	await _steps()
	await _aside()
	await _line()
	await _crane()
	await _rain()
	await _dark()
	_check("leaves falling", _scene.scenery.leaves.falling_count() > 0, _scene.scenery.leaves.falling_count())


func _steps() -> void:
	var worst: float = 0.0
	var seen: int = 0
	for animal: Wildlife.Animal in _herd(0):
		animal.mood = Wildlife.Mood.STAND
		animal.nod = 0.0
		animal.clock = 30.0
		_life._walk_to(animal, animal.at, 9.0)
		for i: int in 240:
			var from: Vector3 = animal.at
			var beat: float = animal.beat
			await process_frame
			if animal.walk < 0.999 or animal.mood != Wildlife.Mood.WALK:
				continue
			var gone: float = Vector2(animal.at.x - from.x, animal.at.z - from.z).length()
			var step: float = fposmod(animal.beat - beat, TAU) / TAU * animal.size * _life.cast.stride("sheep", animal.walk)
			worst = maxf(worst, absf(gone - step))
			seen += 1
	_check("feet match ground speed", seen > 100 and worst < 0.002, [seen, worst])


func _aside() -> void:
	var animal: Wildlife.Animal = _herd(0)[0]
	animal.mood = Wildlife.Mood.STAND
	animal.nod = 0.0
	_scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.player.global_position = animal.at + Vector3(0.6, 0.0, 0.0)
	var before: float = animal.at.distance_to(_scene.player.global_position)
	await _wait(4.0)
	_check("steps aside for traveler", animal.at.distance_to(_scene.player.global_position) > before + 0.5, animal.at.distance_to(_scene.player.global_position))
	var beetle: Wildlife.Animal = _herd(_find("beetle"))[0]
	_camera.global_position = beetle.at + Vector3.UP * 8.0
	_scene.player.global_position = beetle.at + Vector3(0.8, 0.0, 0.0)
	await _wait(2.0)
	_check("beetle tucks in", beetle.mood == Wildlife.Mood.REST and beetle.nod < -0.9, beetle.nod)
	_scene.player.global_position = Vector3(0, 300, 0)


func _line() -> void:
	var index: int = _find("penguin")
	var herd: Array[Wildlife.Animal] = _herd(index)
	_camera.global_position = _life._homes[index] + Vector3.UP * 14.0
	var best: int = 0
	for i: int in 70 * 6:
		for k: int in 10:
			await physics_frame
		var lined: int = 0
		for animal: Wildlife.Animal in herd:
			if animal.index > 0:
				var place: Vector3 = _life.slot(index, animal.index)
				if place != Vector3.INF and Vector2(place.x - animal.at.x, place.z - animal.at.z).length() < 0.6:
					lined += 1
		best = maxi(best, lined)
		if best >= 5:
			break
	_check("penguins queue", best >= 4, "%d of %d" % [best, herd.size() - 1])


func _crane() -> void:
	var index: int = 7
	_camera.global_position = _life._homes[index] + Vector3.UP * 14.0
	_life._lift[index] = 1.0
	var flyer: Wildlife.Animal = null
	for i: int in 60 * 40:
		await physics_frame
		for animal: Wildlife.Animal in _herd(index):
			if animal.mood == Wildlife.Mood.FLY:
				flyer = animal
		if flyer != null:
			break
	_check("crane takes off", flyer != null)
	if flyer == null:
		return
	var from: Vector3 = flyer.takeoff
	var top: float = 0.0
	var frames: int = 0
	while flyer.mood == Wildlife.Mood.FLY and frames < 60 * 40:
		await physics_frame
		frames += 1
		top = maxf(top, flyer.at.y - from.y)
	_check("crane circles and lands", top > 8.0 and flyer.mood != Wildlife.Mood.FLY and flyer.at.distance_to(from) < 0.6, [top, frames / 60.0, flyer.at.distance_to(from)])


func _rain() -> void:
	var clear: int = _life.sky_life.aloft()
	_put("weather", "rain")
	await _wait(12.0)
	var wet: int = _life.sky_life.aloft()
	_check("fewer birds in rain", wet < clear * 0.5 and wet > 0, "%d to %d" % [clear, wet])
	_check("crane stays down in rain", not _life._send_up(7, _life.rain()))
	_put("weather", "clear")
	await _wait(12.0)
	_check("birds come back", _life.sky_life.aloft() == clear, _life.sky_life.aloft())


func _dark() -> void:
	_check("owls have perches", _life.owls.owls.size() == WildlifeOwls.ROOSTS.size())
	for owl: WildlifeOwls.Owl in _life.owls.owls:
		_check("owl can change perch", owl.perches.size() >= 2, owl.perches.size())
	_put("time", "night")
	_camera.global_position = Vector3(14, 16, 30)
	var flown: bool = false
	var turned: float = 0.0
	for i: int in 60 * 75:
		await physics_frame
		for owl: WildlifeOwls.Owl in _life.owls.owls:
			flown = flown or owl.mood == WildlifeOwls.Mood.FLY
			turned = maxf(turned, absf(owl.look))
	_check("owl flies at night", flown)
	_check("owl turns its head", turned > 0.8, turned)
	var near: int = 0
	var asleep: int = 0
	for animal: Wildlife.Animal in _life.animals:
		if animal.at.distance_to(_camera.global_position) < 90.0 and _life.kind_of(animal) != "beetle":
			near += 1
			asleep += 1 if animal.mood == Wildlife.Mood.SLEEP and animal.nod < -1.9 else 0
	_check("most sleep at night", asleep >= near * 0.6, "%d of %d" % [asleep, near])
	_check("beetles glow at night", _life.dark > 0.95 and _life._halos[_find("beetle")].visible_instance_count != 0)
	_put("time", "day")
	await _wait(16.0)
	var late: int = 0
	for animal: Wildlife.Animal in _life.animals:
		late += 1 if animal.at.distance_to(_camera.global_position) < 90.0 and animal.mood == Wildlife.Mood.SLEEP else 0
	_check("wake in the morning", late == 0, late)
