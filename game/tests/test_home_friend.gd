extends Persona
func _initialize() -> void:
	title = "TEST_HOME_FRIEND"
	run.call_deferred()
func run() -> void:
	wipe("user://test_home_friend.json")
	await open("user://test_home_friend.json")
	for i: int in 900:
		if game.life._awake: break
		await physics_frame
	var c: Companions = game.life.companions
	var sheep: Wildlife.Animal = scene.scenery.wildlife.animals.filter(func(a: Wildlife.Animal) -> bool: return a.kind == "sheep")[0]
	await put(sheep.at + Vector3(1.6, 0.3, 0.0))
	var id: String = game.life.name_wild(sheep, "小圓")
	c.settle_here(id)
	await steps(20)
	var home: Vector3 = c.recalled(id, "home")
	for turn: int in 3:
		var b: Companions.Body = c.bodies[id]
		var goal: Vector3 = c.find_ground(home + Vector3(4.0 - turn * 2.5, 0, 3.0), 0.8, true)
		c._make(id, goal, 1.2, b.animal.size)
		(c.bodies[id] as Companions.Body).anchor = home
		await steps(10)
		var last: Vector3 = c.position_of(id)
		var face: float = (c.bodies[id] as Companions.Body).animal.heading
		game.save()
		await reopen()
		for i: int in 900:
			if game.life._awake and game.life.companions.body(id) != null: break
			await physics_frame
		c = game.life.companions
		check("home friend stays put %d" % turn, c.position_of(id).distance_to(last) < 0.6, [c.position_of(id).distance_to(last), last.distance_to(home)])
		check("home point kept %d" % turn, c.recalled(id, "home").distance_to(home) < 0.05 and (c.bodies[id] as Companions.Body).anchor.distance_to(home) < 0.05 and game.life.roster.row(id)["place"] == "home")
		check("facing kept %d" % turn, absf(angle_difference((c.bodies[id] as Companions.Body).animal.heading, face)) < 0.6, [face, (c.bodies[id] as Companions.Body).animal.heading])
	wipe("user://test_home_friend.json")
	finish()
