class_name StorySystem
extends Node3D

signal near_changed(id: String)
signal changed
signal show_started(id: String)
signal show_ended(id: String)

const IMAGE_DIR: String = "res://assets/stories/"
const REACH: float = 3.0
const LET_GO: float = 3.8
const SCAN: float = 0.2
const ISLANDS: Dictionary = {"home": "主島", "forest": "森林島", "water": "水域島", "sky": "高空島", "cold": "寒地島"}
const UNKNOWN: String = "尚未發現"
const RESTORE_WAIT: float = 0.5

static var pack_roots: Array[String] = [StoryRegistry.ROOT]

var game: Gameplay
var ruins: Ruins
var stories: Dictionary[String, Dictionary] = {}
var order: Array[String] = []
var summary: Dictionary = {}
var near_id: String = ""
var performance: StoryShow
var registry := StoryRegistry.new()
var events: StoryEvents
var restoration: Restoration

var _heard: Dictionary = {}
var _presented: Dictionary = {}
var _sites: Dictionary = {}
var _wait: float = 0.0
var _restore_wait: float = 0.0
var _restored: bool = false


func setup(gameplay: Gameplay) -> void:
	game = gameplay


func _ready() -> void:
	registry.load_from(pack_roots)
	summary = registry.summary
	stories = registry.stories
	for island: String in ISLANDS:
		for id: String in registry.order:
			if stories[id]["island"] == island:
				order.append(id)
	ruins = Ruins.new()
	ruins.name = "Ruins"
	ruins.extra = stories
	add_child(ruins)
	restoration = Restoration.new()
	restoration.name = "Restoration"
	restoration.setup(game)
	add_child(restoration)
	events = StoryEvents.new()
	events.name = "Events"
	events.setup(game, registry, restoration.apply)
	add_child(events)
	events.ledger_changed.connect(func() -> void: _restored = false)


func story(id: String) -> Dictionary:
	return stories.get(id, {})


func picture(id: String) -> Texture2D:
	var path: String = IMAGE_DIR + str(story(id).get("image", "")) + ".webp"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func of_island(island: String) -> Array[String]:
	var ids: Array[String] = []
	for id: String in order:
		if stories[id]["island"] == island:
			ids.append(id)
	return ids


func heard(id: String) -> bool:
	return _heard.has(id)


func heard_count(island: String = "") -> int:
	var total: int = 0
	for id: String in order:
		if _heard.has(id) and (island == "" or stories[id]["island"] == island):
			total += 1
	return total


func landmarks(island: String) -> Array[String]:
	var titles: Array[String] = []
	for site: Dictionary in ruins.sites:
		if site["island"] == island and site["title"] != "":
			titles.append(site["title"] if _sites.has(site["id"]) else UNKNOWN)
	return titles


func summary_parts() -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for part: Dictionary in summary.get("sections", []):
		var open: bool = true
		for need: String in part["requires"]:
			open = open and _heard.has(need)
		if open:
			parts.append(part)
	return parts


func can_listen() -> bool:
	return near_id != "" and performance == null and game.player.state in [Player.State.GROUND, Player.State.CLOSED_HOVER]


func mark_heard(id: String) -> void:
	if not stories.has(id) or _heard.has(id):
		return
	_heard[id] = true
	ruins.mark_heard(id)
	changed.emit()


func has_show(id: String) -> bool:
	return ruins.shows.has(id)


func can_show(id: String) -> bool:
	return has_show(id) and near_id == id and performance == null


func play_show(id: String) -> bool:
	if not can_show(id):
		return false
	var row: Dictionary = ruins.shows[id]
	performance = StoryShow.new()
	performance.player = game.player
	performance.volume = float(game.settings.value("ambience"))
	performance.position = row["at"]
	performance.rotation.y = float(row["yaw"])
	add_child(performance)
	var quote: String = stories[id]["quote"]
	performance.begin(row["kind"], "「%s」" % quote if quote != "" else str(stories[id]["title"]))
	performance.finished.connect(_on_show_finished.bind(id))
	_presented[id] = true
	show_started.emit(id)
	changed.emit()
	return true


func stop_show() -> void:
	if performance != null:
		performance.stop()


func presentation_seen(id: String) -> bool:
	return _presented.has(id)


func export_state() -> Dictionary:
	return {"heard": _heard.keys(), "presented": _presented.keys(), "sites": _sites.keys()}


func import_state(data: Variant) -> void:
	_heard = _ids(data, "heard")
	_presented = _ids(data, "presented")
	_sites = _ids(data, "sites")
	for id: String in _heard:
		ruins.mark_heard(id)


func scan() -> void:
	var at: Vector3 = game.player.global_position
	var best: String = ""
	var closest: float = REACH
	for id: String in ruins.stones:
		var limit: float = LET_GO if id == near_id else REACH
		var gap: float = at.distance_to(ruins.stones[id]["at"]) - (LET_GO - REACH if id == near_id else 0.0)
		if gap < closest and at.distance_to(ruins.stones[id]["at"]) < limit:
			closest = gap
			best = id
	if best != near_id:
		near_id = best
		near_changed.emit(best)
	for site: Dictionary in ruins.sites:
		if site["title"] != "" and not (_sites.has(site["id"]) and game.discovery.known("site:" + str(site["id"]))) and Ruins.holds(site, at):
			_sites[site["id"]] = true
			game.discovery.add("site:" + str(site["id"]), site["title"], "古蹟", site["at"])
			changed.emit()


func _physics_process(delta: float) -> void:
	_restore_wait -= delta
	if not _restored and _restore_wait <= 0.0:
		_restore_wait = RESTORE_WAIT
		if restoration.ready_to_grow():
			_restored = true
			restoration.restore(events)
	_wait -= delta
	if _wait > 0.0 or game == null or not ruins.is_settled:
		return
	_wait = SCAN
	scan()


func _on_show_finished(id: String) -> void:
	performance = null
	show_ended.emit(id)


func _ids(data: Variant, key: String) -> Dictionary:
	var result: Dictionary = {}
	if data is Dictionary and (data as Dictionary).get(key) is Array:
		for id: Variant in data[key]:
			if id is String:
				result[id] = true
	return result
