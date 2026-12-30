class_name TravelerRig
extends Node3D

signal stepped(run: float)

const PATH: String = "res://assets/models/traveler/traveler_rig.glb"
const _REQUIRED_BONES: Array[String] = [
	"root", "hips", "chest", "head", "halo",
	"cape_l", "cape_r", "cape_b", "cape_tail",
	"hem_f", "hem_b", "hem_l", "hem_r", "foot_l", "foot_r",
]
const FISHING_POSES: Dictionary = {
	FishingSystem.Phase.CASTING: "cast",
	FishingSystem.Phase.WAITING: "wait",
	FishingSystem.Phase.BITE: "bite",
	FishingSystem.Phase.REELING: "reel",
	FishingSystem.Phase.CAUGHT: "caught",
}

@export var response: float = 12.0
@export var squash_spring: float = 260.0
@export var squash_damping: float = 19.0
@export var pause_speed: float = 7.5
@export var pause_time: float = 0.06

var player: Player
var action: String = "idle"
var outfit_id: String = TravelerOutfits.DEFAULT_ID
var skeleton: Skeleton3D

var _model: Node3D
var _halo_material: ShaderMaterial
var _bones: Dictionary = {}
var _rest: Dictionary = {}
var _current: Dictionary = {}
var _pose: Dictionary = {}
var _scale: Dictionary = {}
var _widths: Dictionary = {}
var _flight_fold: float = 0.0
var _clock: float = 0.0
var _stride: float = 0.0
var _squash: float = 0.0
var _squash_rate: float = 0.0
var _pause: float = 0.0
var _stretch: float = 0.0
var _burst: float = 0.0
var _leap: float = 0.0
var _place: float = 0.0
var _pluck: float = 0.0
var _pluck_side: float = 1.0
var _note: int = (InstrumentPanel.NOTE_COUNT - 1) / 2
var _groove: float = 0.0
var _rock: float = 0.0
var _raise: float = 0.0
var _last_speed: float = 0.0
var _slowing: float = 0.0
var _previous: Player.State = Player.State.GROUND
var _game: Gameplay
var _lift: float = 0.0
var _lift_rate: float = 0.0
var _side: float = 0.0
var _side_rate: float = 0.0
var _heading: float = 0.0
var _ledge: Vector3 = Vector3.ZERO


func _ready() -> void:
	name = "rig"
	_halo_material = ShaderMaterial.new()
	_halo_material.shader = preload("res://shaders/traveler_halo.gdshader")
	var aura := ShaderMaterial.new()
	aura.shader = _halo_material.shader
	aura.set_shader_parameter("aura", true)
	_halo_material.next_pass = aura
	var preferred: String = TravelerOutfits.load_choice()
	if not set_outfit(preferred) and preferred != TravelerOutfits.DEFAULT_ID:
		set_outfit(TravelerOutfits.DEFAULT_ID)
	if skeleton == null:
		push_error("無法載入旅人骨架，已停用姿勢更新。")
	player.state_changed.connect(_on_state_changed)
	player.flapped.connect(func() -> void: _burst = 1.0)
	player.landed.connect(_on_landed)
	player.wall_impact.connect(_on_wall_impact)
	player.ledge_grabbed.connect(func(point: Vector3) -> void: _ledge = point)
	_previous = player.state


func set_outfit(id: String, persist: bool = false) -> bool:
	var chosen: String = TravelerOutfits.valid_id(id)
	var mounted: bool = chosen == outfit_id and is_instance_valid(_model) and is_instance_valid(skeleton)
	if not mounted and not _mount_outfit(chosen):
		return false
	outfit_id = chosen
	if persist:
		TravelerOutfits.save_choice(chosen)
	return true


func _mount_outfit(id: String) -> bool:
	var packed := load(TravelerOutfits.model_path(id)) as PackedScene
	var atlas := load(TravelerOutfits.atlas_path(id)) as Texture2D
	if packed == null or atlas == null:
		return false
	var instance := packed.instantiate()
	if instance == null:
		return false
	var model := instance as Node3D
	var found_skeletons := instance.find_children("*", "Skeleton3D", true, false)
	if model == null or found_skeletons.is_empty():
		instance.free()
		return false
	var candidate := found_skeletons[0] as Skeleton3D
	var bones: Dictionary = {}
	for i: int in candidate.get_bone_count():
		var bone: String = candidate.get_bone_name(i)
		bones[bone] = i
	if not bones.has_all(_REQUIRED_BONES):
		model.free()
		return false
	if is_instance_valid(_model):
		remove_child(_model)
		_model.queue_free()
	_model = model
	add_child(model)
	var materials := SoftMaterials.new(true, 1.2)
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://shaders/ink_line_skinned.gdshader")
	materials.surface_ink.shader = preload("res://shaders/traveler_cloth.gdshader")
	materials.surface.shader = materials.surface_ink.shader
	var shade: Color = TravelerOutfits.shade_tint(id)
	for cloth: ShaderMaterial in [materials.surface, materials.surface_ink]:
		cloth.set_shader_parameter("dawn", atlas)
		cloth.set_shader_parameter("shade_tint", Vector3(shade.r, shade.g, shade.b))
		ShaderFeed.watch(cloth)
	materials.surface_ink.next_pass = ink
	ShaderFeed.watch(ink)
	materials.glow = _halo_material
	for found: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i: int in found.mesh.get_surface_count():
			var source: Material = found.mesh.surface_get_material(i)
			found.set_surface_override_material(i, materials.pick(source.resource_name if source else "", true))
	skeleton = candidate
	_bones = bones
	_rest.clear()
	var previous_pose: Dictionary = _current
	var previous_widths: Dictionary = _widths
	_current = {}
	_widths = {}
	for bone: String in _bones:
		_rest[bone] = skeleton.get_bone_rest(_bones[bone]).origin
		_current[bone] = previous_pose.get(bone, [Vector3.ZERO, Vector3.ZERO])
		_widths[bone] = previous_widths.get(bone, 0.0)
	_apply_bones(0.0)
	return true


func _on_state_changed(state: Player.State) -> void:
	var wet: bool = _previous == Player.State.SWIM or _previous == Player.State.DIVE
	if state == Player.State.JUMP or (_previous == Player.State.GROUND and player.is_flying()):
		_stretch = 1.0
	if state != Player.State.CLOSED_MOVE and state != Player.State.CLOSED_HOVER:
		_leap = 0.0
	elif wet:
		_leap = 0.8
	_previous = state


func _on_wall_impact(speed: float) -> void:
	if speed >= pause_speed:
		_pause = pause_time


func _on_landed(speed: float) -> void:
	_squash = clampf(speed / 8.0, 0.25, 1.0)
	_squash_rate = 0.0
	_stretch = 0.0
	if speed >= pause_speed and skeleton != null:
		_pause = pause_time
		_pose.clear()
		_scale.clear()
		_choose(player.horizontal_speed(), 0.0)
		_apply(1.0)


func _hook_game() -> void:
	for child: Node in player.get_parent().get_children():
		if child is Gameplay and (child as Gameplay).hud != null:
			_game = child
			_game.build.placed_piece.connect(func() -> void: _place = 0.6)
			_game.hud.instrument().note_played.connect(_on_note)


func _on_note(index: int) -> void:
	_pluck = 1.0
	_pluck_side = -_pluck_side
	_note = index
	_groove = minf(_groove + 0.34, 1.0)


func _physics_process(delta: float) -> void:
	if skeleton == null:
		return
	var speed: float = player.horizontal_speed()
	var slowdown: float = (_last_speed - speed) / maxf(delta, 0.001)
	_last_speed = speed
	if _pause <= 0.0:
		_slowing = move_toward(_slowing, 1.0 if player.is_flying() and slowdown > 3.0 and speed > 1.0 else 0.0, delta * 5.0)


func _process(delta: float) -> void:
	if skeleton == null:
		return
	if _game == null:
		_hook_game()
	if _pause > 0.0:
		_pause -= delta
		return
	_clock += delta
	_settle(delta)
	_stretch = move_toward(_stretch, 0.0, delta * 2.5)
	_burst = move_toward(_burst, 0.0, delta * 1.8)
	_leap = move_toward(_leap, 0.0, delta)
	_place = move_toward(_place, 0.0, delta)
	_pluck = move_toward(_pluck, 0.0, delta * 3.5)
	_groove = move_toward(_groove, 0.0, delta * 0.28)
	_rock = lerpf(_rock, _pluck_side * _groove, 1.0 - exp(-7.0 * delta))
	_raise = lerpf(_raise, (2.0 * _note / (InstrumentPanel.NOTE_COUNT - 1) - 1.0) * _groove, 1.0 - exp(-6.0 * delta))
	_pose.clear()
	_scale.clear()
	_choose(player.horizontal_speed(), delta)
	PoseActions.flutter(self, delta)
	if player.state == Player.State.GROUND and player.is_on_floor() and action in ["idle", "walk", "run", "cast", "wait", "bite", "reel", "caught"]:
		PoseLocomotion.slope_clearance(self, global_basis.inverse() * player.get_floor_normal())
	_apply(1.0 - exp(-response * delta))


func _settle(delta: float) -> void:
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var step: float = minf(left, 1.0 / 120.0)
		_squash_rate += (-_squash * squash_spring - _squash_rate * squash_damping) * step
		_squash += _squash_rate * step
		left -= step
	if absf(_squash) < 0.002 and absf(_squash_rate) < 0.02:
		_squash = 0.0
		_squash_rate = 0.0


func _choose(speed: float, delta: float) -> void:
	var focus: Vector3 = Vector3.INF
	if _game != null and _game.life != null and _game.life.companions != null and _game.life.companions.riding != "":
		action = "ride"
		PoseActions.ride(self, clampf(speed / player.thrust_speed, 0.0, 1.0))
	elif player.is_climbing():
		action = "climb"
		focus = _ledge
		PoseActions.climb(self, 1.0 - smoothstep(0.0, 1.35, _ledge.y - player.global_position.y))
	elif _game != null and _game.hud.instrument().visible:
		action = "play"
		PoseActions.play(self, _game.instruments.sounding_kind())
	elif _game != null and FISHING_POSES.has(_game.fishing.phase):
		action = FISHING_POSES[_game.fishing.phase]
		focus = _game.fishing.bobber_target
		PoseActions.fish(self, action)
	elif _game != null and _game.dig.action != "" and player.state == Player.State.GROUND:
		action = _game.dig.action
		PoseActions.work(self, _game.dig.work_progress())
	elif _leap > 0.0:
		action = "leap"
		PoseWater.leap(self)
	else:
		match player.state:
			Player.State.GROUND:
				if speed < 0.2:
					action = "idle"
					PoseLocomotion.idle(self, _game != null and _game.instruments.is_shown())
				else:
					var run: float = clampf(inverse_lerp(player.walk_speed, player.run_speed, speed), 0.0, 1.0)
					action = "run" if run > 0.5 else "walk"
					var beat: int = floori(_stride / PI - 0.5)
					_stride += delta * lerpf(8.0, 13.0, run)
					if floori(_stride / PI - 0.5) != beat:
						stepped.emit(run)
					PoseLocomotion.walk_run(self, run)
			Player.State.JUMP:
				action = "jump" if player.velocity.y > 0.0 else "fall"
				PoseAir.air(self, clampf(player.velocity.y / 5.0, -1.0, 1.0))
			Player.State.CLOSED_MOVE, Player.State.CLOSED_HOVER:
				action = "hover" if speed < 1.0 else "slide"
				PoseFlight.hover(self, clampf(speed / 5.0, 0.0, 1.0))
			Player.State.OPEN_WING:
				if player.is_open_hovering():
					action = "open_hover"
					PoseFlight.open_hover(self)
				else:
					action = "thrust" if player.intent.thrust else "glide"
					PoseFlight.glide(self, 1.0 if player.intent.thrust else 0.0)
			Player.State.SWIM:
				action = "swim" if speed > 0.5 else "float"
				PoseWater.swim(self, speed, delta)
			Player.State.DIVE:
				action = "dive"
				PoseWater.dive(self, delta)
	_face(focus, delta)


func _face(focus: Vector3, delta: float) -> void:
	var yaw: float = 0.0
	if focus.is_finite() and focus != Vector3.ZERO:
		var toward: Vector3 = focus - player.global_position
		yaw = wrapf(atan2(-toward.x, -toward.z) - player.visual.global_rotation.y, -PI, PI)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-8.0 * delta))


func _turn(bone: String, x: float, y: float = 0.0, z: float = 0.0) -> void:
	var entry: Array = _pose.get(bone, [Vector3.ZERO, Vector3.ZERO])
	entry[0] += Vector3(x, y, z)
	_pose[bone] = entry


func _move(bone: String, x: float, y: float, z: float) -> void:
	var entry: Array = _pose.get(bone, [Vector3.ZERO, Vector3.ZERO])
	entry[1] += Vector3(x, y, z)
	_pose[bone] = entry


func _cape(spread: float, forward: float = 0.0, back: float = 0.0, ripple: float = 0.0) -> void:
	var wave: float = sin(_clock * 7.0)
	_turn("cape_l", 0.0, forward, -spread - wave * ripple * 0.6)
	_turn("cape_r", 0.0, -forward, spread + sin(_clock * 7.0 + 1.3) * ripple * 0.6)
	_turn("cape_b", back + wave * ripple * 0.5)
	_turn("cape_tail", back * 0.45 + sin(_clock * 7.0 - 1.4) * ripple)
	_widen("cape_l", spread)
	_widen("cape_r", spread)


func _widen(bone: String, amount: float) -> void:
	_scale[bone] = maxf(_scale.get(bone, 0.0), clampf(amount, 0.0, 1.3) * 0.45)


func _hem(back: float, flare: float, ripple: float = 0.0) -> void:
	_turn("hem_b", back + flare + sin(_clock * 9.0) * ripple)
	_turn("hem_f", back - flare + sin(_clock * 9.0 + 1.6) * ripple)
	_turn("hem_l", back, 0.0, -flare - sin(_clock * 8.0 + 3.1) * ripple)
	_turn("hem_r", back, 0.0, flare + sin(_clock * 8.0 + 4.7) * ripple)


func _lean(angle: float, height: float = 0.6) -> void:
	_turn("root", angle)
	var pivot := Vector3(0.0, height, 0.0)
	var offset: Vector3 = pivot - Basis(Vector3.RIGHT, angle) * pivot
	_move("root", offset.x, offset.y, offset.z)


func _apply(weight: float) -> void:
	_flight_fold = lerpf(_flight_fold, 1.0 if action in ["open_hover", "glide", "thrust"] else 0.0, weight)
	if action != "ride" and action != "climb":
		PoseActions.place_overlay(self)
		PoseAir.takeoff_overlay(self)
		PoseAir.landing_overlay(self)
	_apply_bones(weight)


func _apply_bones(weight: float) -> void:
	for bone: String in _bones:
		var target: Array = _pose.get(bone, [Vector3.ZERO, Vector3.ZERO])
		var entry: Array = _current[bone]
		entry[0] = (entry[0] as Vector3).lerp(target[0], weight)
		entry[1] = (entry[1] as Vector3).lerp(target[1], weight)
		var index: int = _bones[bone]
		skeleton.set_bone_pose_rotation(index, Quaternion.from_euler(entry[0]))
		skeleton.set_bone_pose_position(index, _rest[bone] + entry[1])
		_widths[bone] = lerpf(_widths[bone], _scale.get(bone, 0.0), weight)
		if bone.begins_with("cape_"):
			var wide: float = 1.0 + _widths[bone]
			var depth := lerpf(wide, 1.0 + (wide - 1.0) * 0.42, _flight_fold)
			skeleton.set_bone_pose_scale(index, Vector3(wide, 1.0, depth))
	_update_halo()


func _update_halo() -> void:
	var index: int = _bones["halo"]
	var pose: Transform3D = skeleton.get_bone_global_pose(index) * skeleton.get_bone_global_rest(index).affine_inverse()
	_halo_material.set_shader_parameter("halo_pose", pose)
	(_halo_material.next_pass as ShaderMaterial).set_shader_parameter("halo_pose", pose)
