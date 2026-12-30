extends SceneTree

var _scene: MilestoneOne
var _life: LifeSystem
var _player: Player


func _initialize() -> void:
	_run()


func _steps(count: int) -> void:
	for i: int in count:
		await physics_frame
	await process_frame


func _shot(title: String) -> void:
	await _steps(4)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://../docs/screens_life/%s.png" % title)


func _animal(kind: String) -> Wildlife.Animal:
	for animal: Wildlife.Animal in _scene.scenery.wildlife.animals:
		if animal.kind == kind and animal.mood != Wildlife.Mood.FLY:
			return animal
	return null


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../docs/screens_life"))
	_scene = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	_scene.persist = false
	root.add_child(_scene)
	await _steps(60)
	_life = _scene.gameplay.life
	_player = _scene.player
	_scene.gameplay.settings.put("time", "day")
	_scene.gameplay.settings.put("weather", "clear")
	var sheep: String = _life.name_wild(_animal("sheep"), "雪球")
	var crane: String = _life.name_wild(_animal("crane"), "晚風")
	_life.name_wild(_animal("fox"), "暖暖")
	_life.command(sheep, "follow")
	_life.command(crane, "follow")
	await _steps(500)
	await _shot("follow")
	_scene.gameplay.hud.open_life()
	await _shot("panel")
	_scene.gameplay.hud.go_back()
	print("MOUNT ", _life.companions.ride_reason(crane))
	_life.companions.mount(crane)
	await _steps(20)
	_player.intent.climb = 1.0
	await _steps(110)
	_player.intent.climb = 0.0
	await _steps(60)
	await _shot("ride_hover")
	_player.intent.request_toggle_wing()
	await _steps(4)
	_player.intent.thrust = true
	await _steps(70)
	await _shot("ride_fly")
	_player.intent.thrust = false
	_life.companions.dismount()
	await _steps(120)
	await _shot("beside")
	var fox: String = _life.roster.ids()[2]
	_life.roster.unlock(fox, "fire")
	var flora: Flora = _scene.scenery.flora
	var spot: Array = flora.spots("starbloom")[0]
	var at := Vector3(spot[0], spot[1], spot[2])
	_scene.gameplay._place_player(at + Vector3(0.0, 0.4, 3.0), 0.0, false)
	await _steps(20)
	_life.command(fox, "follow")
	await _steps(90)
	_player.visual.global_rotation.y = 0.0
	print("FIRE [", _life.use_power(fox), "] ", _life.power.burnt_count())
	await _steps(40)
	await _shot("fire")
	quit()
