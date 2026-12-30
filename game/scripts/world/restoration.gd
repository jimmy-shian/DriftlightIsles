class_name Restoration
extends Node3D

const GROW: float = 5.0
const GOLDEN: float = 2.399963
const HIGH: float = 14.0
const DROP: float = 30.0
const CLEAR: float = 0.55
const SUNK: float = 0.35
const WET: Dictionary = {"reed": 0.7}
const GLIMMER_SEEN: float = 90.0
const FEWEST: int = 4
const AROUND: float = 0.9
const BUMP: float = 0.3
const THROUGH: int = 24

var plots: Dictionary[String, Dictionary] = {}
var swarms: Dictionary[String, bool] = {}
var glimmers: Dictionary[String, CPUParticles3D] = {}

var _game: Gameplay
var _stale: float = -1.0
var _events: StoryEvents


func setup(game: Gameplay) -> void:
	_game = game


func _ready() -> void:
	_game.build.changed.connect(refresh_later)
	_connect_dig.call_deferred()


func _connect_dig() -> void:
	if _game.dig != null:
		_game.dig.dug.connect(func(_kind: String) -> void: refresh_later())
		_game.dig.filled.connect(refresh_later)
		_game.dig.pits.settled.connect(refresh_later)


func refresh_later() -> void:
	_stale = 0.4


func ready_to_grow() -> bool:
	var scenery: SceneryMotion = _scenery()
	return scenery != null and scenery.flora != null and scenery.wildlife != null and scenery.wildlife.roaming()


func apply(event_id: String, effect: Dictionary) -> bool:
	return _show(event_id, effect, 0.0)


func restore(events: StoryEvents) -> void:
	if not ready_to_grow():
		return
	_events = events
	for id: String in events.registry.events:
		for effect: Dictionary in events.registry.events[id]["effects"]:
			if effect["effect_id"] in events.effects_of(id):
				_show(id, effect, 1.0)


func shown(event_id: String, effect_id: String) -> bool:
	var key: String = event_id + "/" + effect_id
	return plots.has(key) or swarms.has(key) or glimmers.has(key)


func visible_plants(event_id: String, effect_id: String) -> int:
	var plot: Dictionary = plots.get(event_id + "/" + effect_id, {})
	return (plot["open"] as Array).count(true) if plot.has("open") else 0


func _process(delta: float) -> void:
	if _stale >= 0.0:
		_stale -= delta
		if _stale < 0.0:
			for plot: Dictionary in plots.values():
				_weed(plot)
				_pose(plot)
			if _events != null:
				restore(_events)
	for plot: Dictionary in plots.values():
		if float(plot["grown"]) < 1.0:
			plot["grown"] = minf(float(plot["grown"]) + delta / GROW, 1.0)
			_pose(plot)


func _show(event_id: String, effect: Dictionary, grown: float) -> bool:
	var key: String = event_id + "/" + str(effect["effect_id"])
	if plots.has(key) or swarms.has(key) or glimmers.has(key):
		return true
	if not ready_to_grow():
		return false
	match str(effect["kind"]):
		"plants":
			return _plant(key, effect, grown)
		"butterflies":
			var hit: Dictionary = _ground(OuterIsles.vector(effect["at"]))
			if hit.is_empty():
				return false
			_scenery().wildlife.sky_life.add_swarm(hit["position"], int(effect["count"]), _scenery().wildlife.moth_floors(hit["position"]))
			swarms[key] = true
			return true
		"glimmer":
			glimmers[key] = _glimmer(effect)
			return true
	return false


func _plant(key: String, effect: Dictionary, grown: float) -> bool:
	var flora: Flora = _scenery().flora
	var kind: String = effect["plant"]
	if not flora.book.has(kind):
		return false
	var random := RandomNumberGenerator.new()
	random.seed = hash(key)
	var middle: Vector3 = OuterIsles.vector(effect["at"])
	var tone: Array = _nearest(flora, middle)
	var rows: Array = []
	var count: int = effect["count"]
	for i: int in count * 2:
		if rows.size() >= count:
			break
		var out: float = sqrt((i + 0.5) / (count * 2.0)) * float(effect["reach"])
		var turn: float = i * GOLDEN + random.randf_range(-0.3, 0.3)
		var hit: Dictionary = _ground(middle + Vector3(cos(turn) * out, 0.0, sin(turn) * out))
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.8 or not _smooth(hit) or not _dry(hit["position"], kind) or _built(hit["position"], false):
			continue
		var at: Vector3 = hit["position"]
		var normal: Vector3 = hit["normal"]
		rows.append([at.x, at.y - 0.03, at.z, random.randf() * TAU, random.randf_range(0.8, 1.15), float(tone[5]) * random.randf_range(0.8, 1.1), tone[6], tone[7], tone[8], normal.x, normal.z])
	if rows.size() < mini(FEWEST, count):
		return false
	var open: Array[bool] = []
	open.resize(rows.size())
	open.fill(true)
	_weed({"rows": rows, "open": open})
	if open.count(true) < mini(FEWEST, count):
		return false
	var mesh: ArrayMesh = null
	for patch: Flora.Patch in flora.patches:
		if patch.crowd.mesh.surface_get_material(0) == flora.skin(kind):
			mesh = patch.crowd.mesh
			break
	if mesh == null:
		return false
	flora._plant(kind, mesh, rows)
	var made: Flora.Patch = flora.patches[-1]
	var sizes := PackedFloat32Array()
	sizes.resize(rows.size())
	sizes.fill(-1.0)
	plots[key] = {"rows": rows, "crowd": made.crowd, "open": open, "grown": grown, "kind": kind, "sizes": sizes}
	_weed(plots[key])
	_pose(plots[key])
	if _game.life != null:
		_game.life.power.relink()
	return true


func _pose(plot: Dictionary) -> void:
	var rows: Array = plot["rows"]
	var open: Array = plot["open"]
	var crowd: MultiMesh = plot["crowd"]
	var sizes: PackedFloat32Array = plot["sizes"]
	var power: ElementPower = _game.life.power if _game.life != null else null
	for i: int in rows.size():
		var row: Array = rows[i]
		var late: float = 0.4 * i / rows.size()
		var size: float = float(row[4]) * smoothstep(late, late + 0.6, float(plot["grown"])) if open[i] else 0.0
		if is_equal_approx(sizes[i], size):
			continue
		if open[i] and power != null and power.burnt_count() > 0 and power.holds(crowd, i):
			if sizes[i] == 0.0:
				sizes[i] = -1.0
				_place(crowd, i, row, ElementPower.HIDDEN)
			continue
		sizes[i] = size
		_place(crowd, i, row, maxf(size, 0.001) if open[i] else ElementPower.TUCKED * 0.2)
	plot["sizes"] = sizes


func _place(crowd: MultiMesh, index: int, row: Array, size: float) -> void:
	crowd.set_instance_transform(index, Transform3D(Basis(Vector3.UP, float(row[3])).scaled(Vector3.ONE * size), Vector3(row[0], row[1], row[2])))


func _weed(plot: Dictionary) -> void:
	var rows: Array = plot["rows"]
	for i: int in rows.size():
		var at := Vector3(rows[i][0], rows[i][1], rows[i][2])
		var hit: Dictionary = _ground(at, false)
		plot["open"][i] = not hit.is_empty() and absf((hit["position"] as Vector3).y - at.y) < SUNK and not _built(at)


func _nearest(flora: Flora, at: Vector3) -> Array:
	var best: Array = []
	var gap: float = INF
	for kind: String in flora.book:
		if kind in Flora.FLAT:
			continue
		for spot: Array in flora.spots(kind):
			var far: float = at.distance_squared_to(Vector3(spot[0], spot[1], spot[2]))
			if far < gap:
				gap = far
				best = spot
	return best


func _ground(at: Vector3, through: bool = true) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * HIGH, at + Vector3.DOWN * (DROP - HIGH), 1)
	var skipped: Array[RID] = []
	for i: int in THROUGH:
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return {}
		if _natural(hit["collider"]):
			return hit
		if not through or not _piece(hit["collider"]):
			return {}
		skipped.append(hit["rid"])
		query.exclude = skipped
	return {}


func _smooth(hit: Dictionary) -> bool:
	var at: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var side: Dictionary = _ground(at + way * AROUND)
		var rise: float = -normal.dot(way) * AROUND / normal.y
		if side.is_empty() or absf((side["position"] as Vector3).y - at.y - rise) > BUMP:
			return false
	return true


func _natural(body: Node) -> bool:
	return _game.world.is_ancestor_of(body) or (_game.dig != null and _game.dig.is_ancestor_of(body))


func _piece(body: Node) -> bool:
	return body is CollisionObject3D and (body as CollisionObject3D).collision_layer & BuildSystem.PIECE_LAYER != 0


func _built(at: Vector3, pieces: bool = true) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = CLEAR
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = at + Vector3.UP * (CLEAR + 0.1)
	query.collision_mask = 1
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, THROUGH):
		if not _natural(hit["collider"]) and (pieces or not _piece(hit["collider"])):
			return true
	return false


func _dry(at: Vector3, kind: String) -> bool:
	var water: WaterBody = WaterBody.find(get_tree(), at + Vector3.UP * 0.05)
	return water == null or water.level_at(at) - at.y < float(WET.get(kind, 0.02))


func _glimmer(effect: Dictionary) -> CPUParticles3D:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/story_glow.gdshader")
	paint.set_shader_parameter("tint", Color(str(effect["tint"])).lerp(Color("ebe0be"), 0.18))
	paint.set_shader_parameter("power", 0.68)
	paint.set_shader_parameter("near_fade", Vector2(GLIMMER_SEEN * 0.6, GLIMMER_SEEN))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.20
	quad.material = paint
	var bits := CPUParticles3D.new()
	bits.mesh = quad
	bits.amount = int(effect["count"])
	bits.lifetime = 6.0
	bits.preprocess = 3.0
	bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bits.emission_box_extents = OuterIsles.vector(effect["box"])
	bits.gravity = Vector3.ZERO
	bits.direction = Vector3.UP
	bits.spread = 40.0
	bits.initial_velocity_min = 0.08
	bits.initial_velocity_max = 0.24
	var life := Curve.new()
	for point: Vector2 in [Vector2(0.0, 0.0), Vector2(0.25, 1.0), Vector2(0.75, 1.0), Vector2(1.0, 0.0)]:
		life.add_point(point)
	bits.scale_amount_curve = life
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bits.visibility_range_end = GLIMMER_SEEN
	bits.position = OuterIsles.vector(effect["at"])
	add_child(bits)
	return bits


func _scenery() -> SceneryMotion:
	var holder: MilestoneOne = _game.get_parent() as MilestoneOne
	return holder.scenery if holder != null else null
