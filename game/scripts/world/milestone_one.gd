class_name MilestoneOne
extends Node3D

const VIEW_FAR: float = 1500.0
const VIEW_NEAR: float = 0.1

@export var persist: bool = true
@export var save_path: String = SaveStore.DEFAULT_PATH

var gameplay: Gameplay
var cover: FloraCover
var scenery: SceneryMotion

@onready var world: IslandWorld = $World
@onready var player: Player = $Player
@onready var follow: FollowCamera = $FollowCamera
@onready var touch: TouchControls = $TouchControls
@onready var desktop: DesktopControls = $DesktopControls
@onready var meter: Label = $Meter/Label

var _elapsed: float = 0.0


func _ready() -> void:
	player.global_position = world.point("spawn")
	player.safe_point = world.point("spawn")
	var ahead: Vector3 = world.point("look") - player.global_position
	player.visual.rotation.y = atan2(-ahead.x, -ahead.z)
	_dress_player()
	player.reset_physics_interpolation()
	touch.intent = player.intent
	desktop.intent = player.intent
	player.state_changed.connect(_on_state_changed)
	_on_state_changed(player.state)
	var camera: Camera3D = follow.get_node("Camera3D")
	camera.far = VIEW_FAR
	camera.near = VIEW_NEAR
	follow.snap()
	gameplay = Gameplay.new()
	gameplay.name = "Gameplay"
	gameplay.persist = persist
	gameplay.main_path = save_path
	gameplay.save_path = WorldShelf.active_path(save_path) if persist else save_path
	gameplay.setup(world, player, touch)
	gameplay.follow = follow
	gameplay.desktop = desktop
	add_child(gameplay)
	gameplay.world_replaced.connect(_on_world_replaced)
	scenery = SceneryMotion.new()
	scenery.name = "Scenery"
	scenery.setup(world, player, gameplay.sky)
	add_child(scenery)
	var contact := ContactShadows.new()
	contact.name = "ContactShadows"
	contact.setup(player, scenery.wildlife, gameplay.build)
	cover = FloraCover.new()
	cover.name = "FloraCover"
	cover.setup(gameplay.build, scenery.flora, gameplay.dig.pits, scenery.meadow_grass)
	add_child(cover)
	add_child(contact)
	$Meter.visible = bool(gameplay.settings.value("show_fps"))


func _on_world_replaced() -> void:
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file.call_deferred("res://scenes/boot/boot_screen.tscn")


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.5 or not $Meter.visible:
		return
	_elapsed = 0.0
	meter.text = "%d FPS" % roundi(Engine.get_frames_per_second())


func _dress_player() -> void:
	var rig := TravelerRig.new()
	rig.player = player
	rig.rotation.y = 0.0
	var turned := Node3D.new()
	turned.rotation.y = PI
	turned.name = "body"
	turned.add_child(rig)
	player.visual.add_child(turned)


func _on_state_changed(_state: int) -> void:
	var open_wing: bool = player.state == Player.State.OPEN_WING
	touch.set_flight(player.is_flying(), open_wing)
	desktop.set_flight(player.is_flying(), open_wing)
	touch.set_water(player.state == Player.State.SWIM, player.state == Player.State.DIVE)
	desktop.set_water(player.state == Player.State.SWIM, player.state == Player.State.DIVE)
