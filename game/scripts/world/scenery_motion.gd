class_name SceneryMotion
extends Node3D

const WIND: Dictionary = {"clear": 0.75, "cloudy": 1.0, "petals": 1.2, "rain": 1.55}
const CLOUD_TURN: float = 0.0009
const MIST_RANGE: float = 130.0
const SPRAYS: Array[Dictionary] = [
	{"at": Vector3(-375.2, 12.3, -100.0), "spread": Vector3(1.8, 0.2, 1.8), "size": 0.8, "amount": 10, "seen": 110.0},
	{"at": Vector3(-31.8, -1.6, 96.4), "spread": Vector3(4.0, 0.8, 0.8), "size": 0.9, "amount": 8, "seen": 120.0},
	{"at": Vector3(-34.7, -75.0, 104.1), "spread": Vector3(6.0, 5.0, 2.5), "size": 7.0, "amount": 22, "seen": 340.0},
	{"at": Vector3(-313.6, 10.2, -97.4), "spread": Vector3(0.8, 0.8, 3.0), "size": 0.8, "amount": 7, "seen": 110.0},
	{"at": Vector3(-309.9, -32.5, -96.5), "spread": Vector3(2.0, 2.0, 4.5), "size": 5.0, "amount": 18, "seen": 280.0},
	{"isle": "wetland", "at": Vector3(48.1, -0.2, 33.5), "spread": Vector3(1.8, 0.7, 2.2), "size": 0.8, "amount": 7, "seen": 110.0},
	{"isle": "wetland", "at": Vector3(50.7, -44.5, 35.3), "spread": Vector3(2.6, 2.0, 3.2), "size": 5.0, "amount": 18, "seen": 280.0},
]

var wildlife: Wildlife
var leaves: LeafFall
var flora: Flora
var shore: FloraShore
var meadow_grass: MeadowGrass
var leaf_canopy: LeafCanopy
var seaweed_bed: SeaweedBed
var river_critters: RiverCritters
var _settings: GameSettings
var _sun_direction := Vector3.ZERO

var _world: IslandWorld
var _player: Player
var _sky: DayWeather
var _wind: float = 0.75
var _clouds: Node3D
var _mist: Array[CPUParticles3D] = []
var _mist_seen: PackedFloat32Array = PackedFloat32Array()


func setup(world: IslandWorld, player: Player, sky: DayWeather) -> void:
	_world = world
	_player = player
	_sky = sky


func _ready() -> void:
	wildlife = Wildlife.new()
	wildlife.name = "Wildlife"
	wildlife.setup(_world, _player, _sky)
	add_child(wildlife)
	leaves = LeafFall.new()
	leaves.name = "LeafFall"
	add_child(leaves)
	flora = Flora.new()
	flora.name = "Flora"
	flora.setup(_player, _sky)
	add_child(flora)
	shore = FloraShore.new()
	shore.name = "Shore"
	add_child(shore)
	meadow_grass = MeadowGrass.new()
	meadow_grass.name = "MeadowGrass"
	meadow_grass.setup(_world, flora.grove, _player)
	leaf_canopy = LeafCanopy.new()
	leaf_canopy.name = "LeafCanopy"
	leaf_canopy.setup(flora.grove, _player, _world)
	seaweed_bed = SeaweedBed.new()
	seaweed_bed.name = "SeaweedBed"
	seaweed_bed.setup(_world)
	river_critters = RiverCritters.new()
	river_critters.name = "RiverCritters"
	river_critters.setup(_world, _player)
	var scene := get_parent() as MilestoneOne
	if scene != null and scene.gameplay != null:
		_settings = scene.gameplay.settings
	if _settings != null:
		_settings.changed.connect(_on_setting_changed)
	apply_quality(str(_settings.value("quality")) if _settings != null else "mid")
	add_child(meadow_grass)
	add_child(leaf_canopy)
	add_child(seaweed_bed)
	add_child(river_critters)
	_clouds = _world.get_node_or_null("clouds") as Node3D
	var fall: Vector3 = _world.point("look")
	_add_mist(self, Vector3(fall.x, 0.4, fall.z + 8.0), Vector3(4.0, 0.3, 1.2), 1.0, 14, MIST_RANGE)
	var spray := Node3D.new()
	spray.name = "Spray"
	add_child(spray)
	for row: Dictionary in SPRAYS:
		var origin: Vector3 = _world.isles.center(row["isle"]) if row.has("isle") else Vector3.ZERO
		_add_mist(spray, origin + (row["at"] as Vector3), row["spread"], row["size"], row["amount"], row["seen"])


func _on_setting_changed(key: String) -> void:
	if key == "quality":
		apply_quality(str(_settings.value(key)))


func apply_quality(level: String) -> void:
	meadow_grass.apply_quality(level)
	leaf_canopy.apply_quality(level)
	seaweed_bed.apply_quality(level)
	river_critters.apply_quality(level)
	ShaderFeed.send("rock_detail_scale", {"low": 0.0, "mid": 0.7, "high": 1.0}.get(level, 0.7))


func mist_count() -> int:
	return _mist.size()


func _process(delta: float) -> void:
	var weather: String = _sky.weather if _sky != null else "clear"
	_wind = lerpf(_wind, float(WIND.get(weather, 0.75)), 1.0 - exp(-0.35 * delta))
	ShaderFeed.send("wind_power", _wind)
	if _sky != null and _sky.sun != null:
		var direction: Vector3 = _sky.sun.global_basis.z
		if _sun_direction.distance_squared_to(direction) > 0.0001:
			_sun_direction = direction
			ShaderFeed.send("sun_direction", direction)
	leaves.wind = _wind
	if _clouds != null:
		_clouds.rotate_y(CLOUD_TURN * _wind * delta)
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	for i: int in _mist.size():
		_mist[i].emitting = camera.global_position.distance_to(_mist[i].global_position) < _mist_seen[i]


func _add_mist(holder: Node3D, at: Vector3, spread: Vector3, size: float, amount: int, seen: float) -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.32), Color(1, 1, 1, 0.0)])
	var disc := GradientTexture2D.new()
	disc.gradient = gradient
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	disc.width = 64
	disc.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = disc
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.0) * size
	quad.material = material
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.colors = PackedColorArray([Color(0.94, 0.98, 1.0, 0.0), Color(0.94, 0.98, 1.0, clampf(0.28 + size * 0.06, 0.34, 0.6)), Color(0.94, 0.98, 1.0, 0.0)])
	var mist := CPUParticles3D.new()
	mist.amount = amount
	mist.lifetime = 3.2
	mist.preprocess = 3.2
	mist.mesh = quad
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = spread
	mist.direction = Vector3(0.2, 1.0, 0.5)
	mist.spread = 30.0
	mist.gravity = Vector3.ZERO
	mist.initial_velocity_min = 0.25 * size
	mist.initial_velocity_max = 0.7 * size
	mist.scale_amount_min = 0.7
	mist.scale_amount_max = 1.4
	mist.color_ramp = ramp
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position = at
	holder.add_child(mist)
	_mist.append(mist)
	_mist_seen.append(seen)
