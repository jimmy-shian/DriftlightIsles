extends SceneTree

const RADIUS: float = 120.0
const STEP: float = 0.0467
const TICK: float = 1.0 / 60.0

var _failed: int = 0
var _passed: int = 0
var _space: LabSpace
var _body: LabSkyBody
var _player: Player


func _initialize() -> void:
	_run()


func _check(good: bool, what: String) -> void:
	if good:
		_passed += 1
		print("PASS ", what)
	else:
		_failed += 1
		print("FAIL ", what)


func _run() -> void:
	_space = LabSpace.new()
	var from: int = Time.get_ticks_usec()
	_body = LabSkyBody.new()
	root.add_child(_body)
	var out: Vector3 = Vector3(-0.62, 0.30, -0.72).normalized() * 2400.0
	_body.setup(_space, LabSpace.far(out.x, out.y, out.z), RADIUS, 11)
	print("SETUP ms ", (Time.get_ticks_usec() - from) / 1000.0, " ball tris ", _body.ball.mesh.surface_get_array_index_len(0) / 3.0)
	_test_hours()
	await _test_views(out)
	_test_precision()
	await _test_flight(out)
	_test_state()
	print("RESULT passed ", _passed, " failed ", _failed)
	_body.queue_free()
	_player.queue_free()
	await process_frame
	quit(1 if _failed > 0 else 0)


func _test_hours() -> void:
	var node: int = _body.get_instance_id()
	var ball: int = _body.ball.get_instance_id()
	var place: PackedFloat64Array = _body.place.duplicate()
	var same: bool = true
	var jump: float = 0.0
	_body.set_hour(0.0)
	var last: Color = _body.light_color
	var last_energy: float = _body.light_energy
	for i: int in range(1, 1201):
		_body.set_hour(i / 1200.0)
		same = same and _body.body_id == "sky:first_light" and _body.get_instance_id() == node and _body.ball.get_instance_id() == ball and _body.place == place
		jump = maxf(jump, maxf(absf(_body.light_energy - last_energy), absf(_body.light_color.b - last.b)))
		last = _body.light_color
		last_energy = _body.light_energy
	_body.set_hour(0.3)
	var day: Color = _body.light_color
	_body.set_hour(0.89)
	print("HOUR max change per second of day ", jump, " day ", day.to_html(false), " night ", _body.light_color.to_html(false))
	_check(same, "sun and moon stay one body, one node, one place")
	_check(jump < 0.01 and not day.is_equal_approx(_body.light_color), "light changes smoothly through the day and across midnight")
	_body.set_hour(0.3)


func _angle(eye: Vector3, middle: Vector3, radius: float) -> float:
	return 2.0 * asin(clampf(radius / eye.distance_to(middle), 0.0, 1.0))


func _test_views(out: Vector3) -> void:
	var middle: Vector3 = _space.to_scene(_body.place)
	var toward: Vector3 = out.normalized()
	var size_error: float = 0.0
	var aim_error: float = 0.0
	var back_size: float = 0.0
	var back_aim: float = 0.0
	var jump: float = 0.0
	var back_jump: float = 0.0
	var last: Vector2 = Vector2.ZERO
	var last_true: Vector2 = Vector2.ZERO
	var reach: float = 0.0
	var stages: Dictionary = {}
	var back: Vector3 = Vector3.UP * 2.2 - toward * 5.6
	var away: float = 2400.0
	while away > RADIUS + 20.0:
		var eye: Vector3 = middle - toward * away
		_body.follow(eye)
		if not stages.has(_body.stage):
			stages[_body.stage] = away
		var shown: float = RADIUS * _body.ball.scale.x
		var real: float = _angle(eye, middle, RADIUS)
		var fake: float = _angle(eye, _body.ball.position, shown)
		size_error = maxf(size_error, absf(fake / real - 1.0))
		aim_error = maxf(aim_error, (_body.ball.position - eye).angle_to(middle - eye))
		reach = maxf(reach, eye.distance_to(_body.ball.position) + shown)
		var real_back: float = _angle(eye + back, middle, RADIUS)
		var fake_back: float = _angle(eye + back, _body.ball.position, shown)
		back_size = maxf(back_size, absf(fake_back / real_back - 1.0))
		back_aim = maxf(back_aim, (_body.ball.position - eye - back).angle_to(middle - eye - back))
		if last != Vector2.ZERO:
			jump = maxf(jump, absf((fake - last.x) - (real - last_true.x)))
			back_jump = maxf(back_jump, absf((fake_back - last.y) - (real_back - last_true.y)))
		last = Vector2(fake, fake_back)
		last_true = Vector2(real, real_back)
		away -= 20.0 * TICK
	print("VIEW size error % ", size_error * 100.0, " aim error deg ", rad_to_deg(aim_error), " max extra jump per tick deg ", rad_to_deg(jump), " farthest drawn m ", reach)
	print("VIEW camera 6 m behind viewer: size error % ", back_size * 100.0, " aim error deg ", rad_to_deg(back_aim), " max extra jump per tick deg ", rad_to_deg(back_jump))
	print("STAGES first seen at m ", stages)
	_check(size_error < 0.01 and aim_error < 0.001, "stand-in matches the real size and direction")
	_check(back_size < 0.01, "stand-in still matches for a camera behind the player")
	_check(reach < _body.view_far, "stand-in stays inside the camera far plane")
	_check(stages.size() == 3 and jump < 0.0002 and back_jump < 0.0002, "three stages hand over without a jump")
	var camera := Camera3D.new()
	camera.far = _body.view_far
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	root.add_child(camera)
	camera.current = true
	await process_frame
	var pixels: float = 0.0
	for distance: float in [2400.0, 1800.0, 1201.0, 1199.0, 700.0, 300.0]:
		var eye: Vector3 = middle - toward * distance
		_body.follow(eye)
		camera.look_at_from_position(eye, middle)
		for turn: int in 8:
			var limb: Vector3 = (camera.basis.x * cos(turn * TAU / 8.0) + camera.basis.y * sin(turn * TAU / 8.0)) * RADIUS
			pixels = maxf(pixels, camera.unproject_position(middle + limb).distance_to(camera.unproject_position(_body.ball.transform * limb)))
	print("VIEW largest limb offset px ", pixels, " in ", root.get_visible_rect().size)
	_check(pixels < 0.5, "stand-in outline lands on the same pixels")
	camera.queue_free()
	_body.follow(middle - toward * 2400.0)
	print("DEPTH near 0.1 far 1500, 24 bit fixed: step at 100/750/1200/1500 m = ", [100.0, 750.0, 1200.0, 1500.0].map(func(z: float) -> String: return "%.4f" % (z * z * (1500.0 - 0.1) / (1500.0 * 0.1 * 16777215.0))))


func _slip(base: float, step: float) -> float:
	var direct := Vector3(base, 0.0, 0.0)
	for i: int in 10000:
		direct.x += step
	return absf((float(direct.x) - base) - step * 10000.0)


func _drift(base: float, step: float, start: float) -> Vector2:
	var space := LabSpace.new()
	space.center = LabSpace.far(base - start, 0.0, 0.0)
	var at: Vector3 = space.to_scene(LabSpace.far(base, 0.0, 0.0))
	var shifts: int = 0
	for i: int in 10000:
		at.x += step
		var by: Vector3 = space.recenter(at)
		if by != Vector3.ZERO:
			at -= by
			shifts += 1
	return Vector2(absf((space.to_place(at)[0] - base) - step * 10000.0), shifts)


func _test_precision() -> void:
	print("PRECISION 10000 steps, error in metres")
	print("  km | step m | float32 direct | float64 + recenter (scene 1900 m) | recenters | same, scene 100 m")
	var worst: float = 0.0
	for km: float in [2.4, 10.0, 50.0, 200.0]:
		for step: float in [STEP, 0.02]:
			var moved: Vector2 = _drift(km * 1000.0, step, 1900.0)
			worst = maxf(worst, moved.x)
			print("  %5.1f | %.4f | %.6f | %.6f | %d | %.6f" % [km, step, _slip(km * 1000.0, step), moved.x, int(moved.y), _drift(km * 1000.0, step, 100.0).x])
	_check(worst < 0.5, "floating origin error stays small at any distance")
	var space := LabSpace.new()
	var path := LabSpace.far(0.0, 0.0, 0.0)
	var goal := LabSpace.far(1488.0, 720.0, -1740.0)
	var velocity: Vector3 = LabSpace.between(path, goal).normalized() * 16.0
	var at := Vector3.ZERO
	var ticks: int = 0
	var recenters: int = 0
	while LabSpace.distance(space.to_place(at), goal) > RADIUS:
		at += velocity * TICK
		ticks += 1
		var by: Vector3 = space.recenter(at)
		at -= by
		recenters += 1 if by != Vector3.ZERO else 0
		if ticks > 20000:
			break
	var ideal: PackedFloat64Array = LabSpace.moved(path, velocity * TICK * ticks)
	print("PATH ticks ", ticks, " seconds ", ticks * TICK, " recenters ", recenters, " error m ", LabSpace.distance(ideal, space.to_place(at)))
	_check(LabSpace.distance(ideal, space.to_place(at)) < 0.25, "a full 2400 m trip arrives where it should")


func _shift(by: Vector3) -> void:
	_player.global_position -= by
	_player._hover_anchor -= by
	_player._climb_from -= by
	_player._climb_to -= by
	_player._climb_seen -= by
	if _player._stuck_anchor.is_finite():
		_player._stuck_anchor -= by
	if _player.safe_point.is_finite():
		_player.safe_point -= by
	_player.reset_physics_interpolation()
	_body.shifted(by)


func _force_shift(by: Vector3) -> void:
	_space.center = LabSpace.moved(_space.center, by)
	_shift(by)


func _test_flight(out: Vector3) -> void:
	_player = Player.new()
	var hull := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.7
	hull.shape = capsule
	hull.position.y = 0.85
	_player.add_child(hull)
	var visual := Node3D.new()
	_player.add_child(visual)
	_player.visual = visual
	_player.world_radius = 1.0e9
	_player.soft_floor = -1.0e9
	_player.sky_open = true
	root.add_child(_player)
	_player.global_position = Vector3.ZERO
	_player.camera_yaw = atan2(-out.x, -out.z)
	await physics_frame
	_player.intent.request_takeoff()
	await physics_frame
	_player.intent.climb = 1.0
	for i: int in 30:
		await physics_frame
	_player.intent.climb = 0.0
	_player.intent.request_toggle_wing()
	await physics_frame
	_check(_player.state == Player.State.OPEN_WING and _body.fixed_point().is_empty(), "leaves on open wings with no travel point yet")
	var memory: int = OS.get_static_memory_usage()
	var clock: int = Time.get_ticks_msec()
	var natural: int = 0
	var forced: int = 0
	var next_force: float = 330.0
	var worst_jump: float = 0.0
	var worst_speed: float = 0.0
	var worst_link: float = 0.0
	var worst_scene: float = 0.0
	var mesh_ms: Array[float] = []
	var apply_ms: Array[float] = []
	var most: int = 0
	var fastest: float = 0.0
	var ticks: int = 0
	var landing: bool = false
	var last_place: PackedFloat64Array = _space.to_place(_player.global_position)
	var last_mesh: float = -1.0
	var last_apply: float = -1.0
	var early: bool = false
	while ticks < 16000 and _player.state != Player.State.GROUND:
		await physics_frame
		ticks += 1
		var now: PackedFloat64Array = _space.to_place(_player.global_position)
		var went: Vector3 = LabSpace.between(last_place, now)
		worst_jump = maxf(worst_jump, (went - _player.velocity * TICK).length()) if not landing else worst_jump
		var speed: Vector3 = _player.velocity
		var link: Vector3 = _player.global_position - _body.landing_point()
		var by: Vector3 = _space.recenter(_player.global_position)
		if by != Vector3.ZERO:
			_shift(by)
			natural += 1
		elif link.length() < next_force:
			next_force -= 60.0
			forced += 1
			by = (_player.global_position / 64.0).round() * 64.0
			_force_shift(by)
		if by != Vector3.ZERO:
			worst_speed = maxf(worst_speed, (_player.velocity - speed).length())
			worst_link = maxf(worst_link, (_player.global_position - _body.landing_point() - link).length())
		last_place = _space.to_place(_player.global_position)
		worst_scene = maxf(worst_scene, _player.global_position.length())
		fastest = maxf(fastest, _player.velocity.length())
		_body.follow(_player.global_position)
		early = early or _body.touched(_player.global_position)
		if _body.last_mesh_ms != last_mesh:
			last_mesh = _body.last_mesh_ms
			mesh_ms.append(last_mesh)
		if _body.last_apply_ms != last_apply:
			last_apply = _body.last_apply_ms
			apply_ms.append(last_apply)
		most = maxi(most, _body.chunk_total())
		_steer(landing)
		var gap: Vector3 = _body.landing_point() - _player.global_position
		if not landing and Vector2(gap.x, gap.z).length() < 34.0:
			landing = true
			_player.intent.thrust = false
			_player.intent.move = Vector2.ZERO
			_player.intent.request_toggle_wing()
	print("FLIGHT ticks ", ticks, " game seconds ", ticks * TICK, " real ms ", Time.get_ticks_msec() - clock, " top speed ", fastest, " recenters natural ", natural, " forced ", forced)
	print("FLIGHT max move residue m ", worst_jump, " velocity change at shift ", worst_speed, " relative change at shift m ", worst_link, " farthest scene coordinate ", worst_scene)
	_check(_player.state == Player.State.GROUND and _player.is_on_floor(), "player flies there and lands on the body")
	_check(natural >= 1 and forced >= 3, "flight crosses several origin shifts")
	_check(worst_jump < 0.002 and worst_speed == 0.0 and worst_link < 0.002, "speed and relative position never jump")
	_player.intent.climb = 0.0
	var touched: bool = _body.touched(_player.global_position)
	var point: Dictionary = _body.fixed_point()
	print("LANDED at ", _player.global_position - _space.to_scene(_body.place), " touched ", touched, " before floor ", early, " point ", point)
	_check(touched and _body.reached and point.get("body_id") == "sky:first_light", "landing unlocks the fixed point")
	for i: int in 60:
		await physics_frame
		_body.follow(_player.global_position)
	_check(_body.is_settled(), "ground settles around the player")
	most = maxi(most, _body.chunk_total())
	var grown: int = OS.get_static_memory_usage() - memory
	await _test_walk()
	var fit: float = 0.0
	var hits: int = 0
	for i: int in 200:
		var turn: float = i * 2.399
		var at: Vector3 = _player.global_position + Vector3(cos(turn), 0.0, sin(turn)) * sqrt(i) * 1.6
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 20.0, at + Vector3.DOWN * 40.0, 1)
		var hit: Dictionary = _body.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			hits += 1
			fit = maxf(fit, absf((hit["position"] as Vector3).y - _body.ground_at(at.x, at.z)))
	print("GROUND hits ", hits, "/200 max height difference ", fit)
	_check(hits == 200 and fit < 0.12, "collision follows the promised height")
	var coarse: TriangleMesh = _body.ball.mesh.generate_triangle_mesh()
	var rough: float = 0.0
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	for i: int in 600:
		var toward := Vector3(dice.randfn(), dice.randfn(), dice.randfn()).normalized()
		var hit: Dictionary = coarse.intersect_ray(toward * RADIUS * 2.0, -toward)
		if not hit.is_empty():
			rough = maxf(rough, absf((hit["position"] as Vector3).length() - RADIUS - _body._relief(toward).x))
	print("HANDOVER whole ball against fine ground max m ", rough, " share of radius % ", rough / RADIUS * 100.0, " seen from 48 m deg ", rad_to_deg(rough / 48.0))
	_check(rough / RADIUS < 0.01, "whole ball and fine ground agree in size")
	mesh_ms.sort()
	apply_ms.sort()
	print("CHUNK mesh ms median ", mesh_ms[mesh_ms.size() >> 1], " max ", mesh_ms.back(), " apply ms per tick median ", apply_ms[apply_ms.size() >> 1], " max ", apply_ms.back())
	print("CHUNK most at once ", most, " tris each ", LabSkyBody.CELLS * LabSkyBody.CELLS * 2, " static memory growth KB ", grown / 1024.0)
	_body.follow(_player.global_position + Vector3.UP * 400.0)
	await process_frame
	_check(_body.chunk_total() == 0 and _body.stage == LabSkyBody.Stage.MIDDLE, "leaving frees every chunk")


func _steer(landing: bool) -> void:
	if landing:
		_player.intent.climb = -1.0
		return
	var aim: Vector3 = _body.landing_point() + Vector3.UP * 14.0 - _player.global_position
	var turn: float = angle_difference(_player._flight_heading, atan2(-aim.x, -aim.z))
	var pitch: float = atan2(aim.y, Vector2(aim.x, aim.z).length())
	_player.intent.thrust = true
	_player.intent.move = Vector2(clampf(-turn * 3.0, -1.0, 1.0), _stick(pitch))


func _stick(pitch: float) -> float:
	var limit: float = deg_to_rad(_player.climb_pitch_limit_degrees if pitch > 0.0 else _player.dive_pitch_limit_degrees)
	return signf(pitch) * pow(clampf(absf(pitch) / limit, 0.0, 1.0), 1.0 / _player.steer_curve)


func _test_walk() -> void:
	var low: float = INF
	var high: float = -INF
	var off: int = 0
	var start: Vector3 = _player.global_position - _space.to_scene(_body.place)
	_player.intent.move = Vector2(0.0, 1.0)
	for i: int in 300:
		await physics_frame
		if i % 75 == 40:
			_force_shift(Vector3(64.0 if i % 2 == 0 else -64.0, 0.0, 64.0))
		_body.follow(_player.global_position)
		var gap: float = _player.global_position.y - _body.ground_at(_player.global_position.x, _player.global_position.z)
		low = minf(low, gap)
		high = maxf(high, gap)
		off += 0 if _player.is_on_floor() else 1
	_player.intent.move = Vector2.ZERO
	var went: float = (_player.global_position - _space.to_scene(_body.place)).distance_to(start)
	print("WALK 5 s metres ", went, " foot gap min ", low, " max ", high, " ticks off floor ", off, " chunks ", _body.chunk_total())
	_check(went > 20.0 and low > -0.05 and high < 0.2 and off == 0 and _player.state == Player.State.GROUND, "player walks 5 s across shifts without falling or sinking")


func _test_state() -> void:
	var text: String = JSON.stringify(_body.export_state())
	print("SAVE bytes ", text.length(), " ", text)
	var again := LabSkyBody.new()
	root.add_child(again)
	again.setup(_space, LabSpace.far(0.0, 0.0, 0.0), RADIUS, 11)
	var good: bool = again.import_state(JSON.parse_string(text))
	_check(good and again.reached and LabSpace.distance(again.place, _body.place) < 1.0e-6 and not again.fixed_point().is_empty(), "arrival survives saving")
	_check(not again.import_state({"body_id": "sky:other", "reached": true, "place": [0, 0, 0]}), "another body's save is refused")
	again.free()
