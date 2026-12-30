extends SceneTree

const SIZE := Vector2i(1280, 720)

var _out: String = ""


func _initialize() -> void:
	_run()


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	var scene: MilestoneOne = (load("res://scenes/world/milestone_one.tscn") as PackedScene).instantiate()
	scene.persist = false
	root.add_child(scene)
	for i: int in 40:
		await process_frame
	scene.get_node("Meter").visible = false
	var game: Gameplay = scene.gameplay
	game.hints.dismiss("move")
	var page: MapPanel = game.hud._map
	game.hud._open_page(page)
	await _shot("map_01_first")
	game.discovery.add("coldland", "寒地島", "島嶼")
	game.discovery.add("windland", "高風島", "島嶼")
	game.discovery.add("water:pond", "主島池塘", "水域", scene.world.pond.global_position)
	game.discovery.add("water:skypool", "天池", "水域", Gameplay.POOL_AT)
	game.discovery.add("cave:core", "地下控制室", "洞穴", scene.world.core_room.spot("core"))
	page.refresh()
	await _shot("map_02_known")
	page.side_button.pressed.emit()
	await _shot("map_03_marks_empty")
	var at: Vector3 = scene.player.global_position
	page.add_here()
	await _shot("map_04_added")
	page.begin_rename()
	await _shot("map_05_rename")
	page.name_field.text = "我的小丘名字剛好十二個字"
	page.finish_rename()
	page._toggle_favorite()
	await _shot("map_06_favorite")
	page._ask_delete()
	await _shot("map_07_confirm")
	var marks: MapMarks = game.travel_points.marks
	marks.add("晨光草坡", at + Vector3(-14.0, 0.0, 10.0))
	marks.add("看海的石頭", at + Vector3(-14.0, 0.0, 12.0))
	marks.add("雲上", at + Vector3(12.0, 70.0, -22.0))
	marks.add("池底", Gameplay.POOL_AT + Vector3(0.0, -2.0, 0.0))
	page._to_list()
	page.zoom = 1.0
	page.recenter()
	await _shot("map_08_middle")
	page.zoom = 2.2
	page.recenter()
	await _shot("map_09_near")
	page.tap(page.to_screen(at + Vector3(-14.0, 0.0, 11.0)))
	await _shot("map_10_overlap")
	page._to_list()
	page.set_layer("water")
	page.zoom = 1.0
	await _shot("map_11_water")
	page.set_layer("")
	var landing: Vector3 = game.discovery.place("coldland")["landing"]
	var pile := StaticBody3D.new()
	pile.collision_layer = BuildSystem.WORLD_LAYER | BuildSystem.PIECE_LAYER
	var heap := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = Vector3(26.0, 12.0, 26.0)
	heap.shape = block
	pile.add_child(heap)
	pile.position = landing
	game.build.add_child(pile)
	for i: int in 5:
		await physics_frame
	page.zoom = 0.42
	page.refresh()
	page._scroll.scroll_vertical = 220
	await _shot("map_12_blocked", false)
	page.close()
	for id: String in ["site:forest_stream", "site:cold_pool", "site:cold_cave"]:
		game.discovery.add(id, id, "古蹟")
	for i: int in 90:
		await physics_frame
	game.hud._open_page(game.hud._story)
	game.hud._story.show_island(StoryPanel.SUMMARY_TAB)
	await _shot("story_changes")
	game.hud._story._summary_scroll.scroll_vertical = 600
	await _shot("story_changes_end")
	game.hud._story.close()
	game.hud._open_page(game.hud._codex)
	game.hud._codex.show_category(CodexPanel.REVIEW)
	await _shot("codex_review")
	quit()


func _shot(view: String, wait_layout: bool = true) -> void:
	for i: int in 8 if wait_layout else 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(view + ".png"))
	print("VIEW ", view)
