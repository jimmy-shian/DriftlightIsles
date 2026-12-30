class_name InstrumentPlay
extends Node

signal equipped(kind: String)

const KINDS: Array[String] = ["sky_lyre", "stone_chime", "wind_flute"]
const STILL_SPEED: float = 0.25
const STILL_TIME: float = 0.35
const FOV: float = 40.0
const BLEND_TIME: float = 0.75
const SUBJECT_HEIGHT: float = 1.78
const TOP_MARGIN: float = 0.035
const ANGLES: Array[float] = [-0.38, 0.38, -0.12, -0.70, 0.70, -1.05, 1.05, -1.5, 1.5]
const FRAMES: Dictionary = {
	"sky_lyre": [0.10, 1.4],
	"stone_chime": [0.54, 2.5],
	"wind_flute": [0.14, 1.7],
}

var kind: String = ""
var held_view: HeldInstrument
var camera: Camera3D

var _game: Gameplay
var _panel: InstrumentPanel
var _still: float = 0.0
var _blend: float = 0.0
var _angle: float = 0.0
var _stage := Transform3D.IDENTITY
var _solid: float = 1.2


func setup(gameplay: Gameplay) -> void:
	_game = gameplay


func _ready() -> void:
	process_priority = 20
	_panel = _game.hud.instrument()
	_panel.note_played.connect(_on_note)
	_panel.visibility_changed.connect(_on_panel_changed)
	_game.touch.layout_changed.connect(_fit_panel)
	_solid = _game.follow.hide_visual_distance if _game.follow != null else 1.2
	camera = Camera3D.new()
	camera.name = "PlayCamera"
	camera.fov = FOV
	camera.near = 0.1
	camera.far = 1500.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	_game.inventory.held_changed.connect(_on_held)
	_fit_panel()
	refresh()


func refresh() -> void:
	_on_held("")


func sounding_kind() -> String:
	return kind if kind != "" else _panel.kind()


func is_playing() -> bool:
	return _panel != null and _panel.visible


func is_shown() -> bool:
	return kind != "" and held_view != null and not held_view.stowed


func can_play() -> bool:
	return kind != "" and _is_free()


func open() -> void:
	if can_play():
		_game.hud.open_instrument()


func _is_free() -> bool:
	var player: Player = _game.player
	return player.state == Player.State.GROUND and player.horizontal_speed() < 0.6 and not _game.build.active and not _game.fishing.is_busy() and not _game.dig.busy()


func _on_held(_id: String) -> void:
	var row: Dictionary = _game.inventory.held()
	var next: String = str(row.get("kind", ""))
	if next not in KINDS:
		next = ""
	if next == kind:
		return
	kind = next
	if kind != "":
		_panel.set_instrument(kind)
	elif is_playing():
		_panel.close_button.pressed.emit()
	_still = STILL_TIME
	equipped.emit(kind)


func _fit_panel() -> void:
	_panel.fit(_game.touch.get_safe_rect())


func _on_note(index: int) -> void:
	if held_view != null:
		held_view.strike(index)


func _hook_view() -> void:
	var rig := _game.player.visual.get_node_or_null("body/rig") as TravelerRig
	if rig == null:
		return
	held_view = HeldInstrument.new()
	held_view.rig = rig
	rig.add_child(held_view)


func _process(delta: float) -> void:
	if held_view == null:
		_hook_view()
		if held_view == null:
			return
	if is_playing() and (_game.player.in_water() or _game.player.is_flying()):
		_panel.close_button.pressed.emit()
	var playing: bool = is_playing()
	_still = _still + delta if _is_free() and _game.player.horizontal_speed() < STILL_SPEED else 0.0
	var shown: String = sounding_kind() if playing else kind
	if shown != "":
		held_view.show_kind(shown)
	held_view.playing = playing
	held_view.stowed = shown == "" or not (playing or _still >= STILL_TIME)
	_move_camera(delta, playing)


func _on_panel_changed() -> void:
	if _game.follow == null:
		return
	if is_playing():
		_fit_panel()
		_game.follow.hide_visual_distance = -1.0
		if _blend <= 0.0:
			_pick_angle()
	else:
		_game.follow.hide_visual_distance = _solid


func _center() -> Vector3:
	var row: Array = FRAMES[sounding_kind()]
	var visual: Node3D = _game.player.visual
	return visual.get_global_transform_interpolated().origin + _facing() * Vector3(row[0], SUBJECT_HEIGHT * 0.5 - 0.02, 0.0)


func _facing() -> Basis:
	return Basis(Vector3.UP, _game.player.visual.global_rotation.y + PI)


func _free_share() -> float:
	var height: float = _panel.get_viewport_rect().size.y
	var top: float = _panel.get_global_rect().position.y
	return clampf(top / maxf(height, 1.0), 0.36, 1.0)


func _shot(angle: float) -> Transform3D:
	var row: Array = FRAMES[sounding_kind()]
	var size: Vector2 = _panel.get_viewport_rect().size
	var free: float = _free_share()
	var span: float = tan(deg_to_rad(FOV) * 0.5) * 2.0
	var tall: float = SUBJECT_HEIGHT / (free - TOP_MARGIN * 2.0)
	var wide: float = float(row[1]) / 0.8 * size.y / maxf(size.x, 1.0)
	var distance: float = maxf(tall, wide) / span
	var aim: Vector3 = _center()
	var way: Vector3 = _facing() * Vector3(sin(angle), 0.13, cos(angle)).normalized()
	var eye: Vector3 = aim + way * distance
	var view := Transform3D(Basis.IDENTITY, eye).looking_at(aim, Vector3.UP)
	var shift: float = (0.5 - free * 0.5) * span
	view.basis = view.basis * Basis(Vector3.RIGHT, -atan(shift))
	return view


func _clear(aim: Vector3, eye: Vector3) -> float:
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform = Transform3D(Basis.IDENTITY, aim)
	query.motion = eye - aim
	query.collision_mask = 1
	query.exclude = [_game.player.get_rid()]
	var parts: PackedFloat32Array = _game.get_world_3d().direct_space_state.cast_motion(query)
	return parts[0] if parts.size() >= 2 else 1.0


func _pick_angle() -> void:
	var best: float = -1.0
	for angle: float in ANGLES:
		var share: float = _clear(_center(), _shot(angle).origin)
		if share > best + 0.02:
			best = share
			_angle = angle
		if share >= 1.0:
			return


func _move_camera(delta: float, playing: bool) -> void:
	if _game.follow == null:
		return
	var home := _game.follow.get_node_or_null("Camera3D") as Camera3D
	if home == null:
		return
	_blend = move_toward(_blend, 1.0 if playing else 0.0, delta / BLEND_TIME)
	if _blend <= 0.0:
		if camera.current:
			home.make_current()
		return
	if playing:
		_stage = _shot(_angle)
		var aim: Vector3 = _center()
		var share: float = _clear(aim, _stage.origin)
		if share < 1.0:
			_stage.origin = aim.lerp(_stage.origin, maxf(share, 0.25))
	var ease: float = smoothstep(0.0, 1.0, _blend)
	var view := Transform3D(Basis(home.global_basis.get_rotation_quaternion().slerp(_stage.basis.get_rotation_quaternion(), ease)), home.global_position.lerp(_stage.origin, ease))
	camera.global_transform = view
	camera.fov = lerpf(home.fov, FOV, ease)
	if not camera.current:
		camera.make_current()
