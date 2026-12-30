class_name StoryEvents
extends Node

signal event_found(id: String)
signal event_done(id: String)
signal effect_committed(event_id: String, effect_id: String)
signal ledger_changed

const SAVE_KEY: String = "story_events"
const POLL: float = 0.5
const RETRY: float = 6.0
const FOUND: String = "found"
const DONE: String = "done"

var registry: StoryRegistry
var facts: StoryFacts
var executor: Callable

var _game: Gameplay
var _ledger: Dictionary = {}
var _dirty: Dictionary[String, bool] = {}
var _index: Dictionary[String, Array] = {}
var _wait: float = 0.0
var _retry: float = 0.0


func setup(game: Gameplay, source: StoryRegistry, apply: Callable) -> void:
	_game = game
	registry = source
	executor = apply
	facts = StoryFacts.new(game, completed)
	for id: String in registry.events:
		var event: Dictionary = registry.events[id]
		for name: String in StoryFacts.watched((event["conditions"] as Array) + (event["discover"] as Array)):
			if not _index.has(name):
				_index[name] = []
			_index[name].append(id)


func _ready() -> void:
	add_to_group(Gameplay.SAVE_BLOCK)
	_game.discovery.discovered.connect(func(_id: String, _title: String) -> void: touch("discovery"))
	_game.build.changed.connect(touch.bind("build"))
	(get_parent() as StorySystem).changed.connect(touch.bind("stories"))
	touch_all()


func touch(name: String) -> void:
	for id: String in _index.get(name, []):
		_dirty[id] = true


func touch_all() -> void:
	for id: String in registry.events:
		_dirty[id] = true


func found(id: String) -> bool:
	return str(_row(id).get("status")) in [FOUND, DONE]


func completed(id: String) -> bool:
	return str(_row(id).get("status")) == DONE


func effects_of(id: String) -> Array:
	var kept: Variant = _row(id).get("effects")
	return kept if kept is Array else []


func pending(id: String) -> Array[String]:
	var left: Array[String] = []
	var version: Variant = _row(id).get("version")
	if completed(id) and registry.events.has(id) and (version is int or version is float) and version == registry.events[id]["version"]:
		for effect: Dictionary in registry.events[id]["effects"]:
			if effect["effect_id"] not in effects_of(id):
				left.append(effect["effect_id"])
	return left


func known_clues(region: String) -> Array[String]:
	var lines: Array[String] = []
	for clue: Dictionary in registry.clues.values():
		var open: bool = false
		for id: String in clue["events"]:
			open = open or (registry.events.has(id) and registry.events[id]["region"] == region and not completed(id))
		if open and facts.any_group(clue["known"]):
			lines.append(clue["text"])
	return lines


func region_notes(region: String) -> Array[String]:
	var lines: Array[String] = []
	for id: String in registry.events:
		var event: Dictionary = registry.events[id]
		if event["region"] == region and completed(id) and event["note"] != "" and pending(id).size() < maxi((event["effects"] as Array).size(), 1):
			lines.append(event["note"])
	return lines


func evaluate() -> void:
	var moved: bool = true
	var changed: bool = false
	while moved:
		moved = false
		var ids: Array = _dirty.keys()
		_dirty.clear()
		for id: String in ids:
			if _judge(id):
				moved = true
				changed = true
				touch("events")
	if changed:
		ledger_changed.emit()
		_game.save.call_deferred()


func commit_pending() -> void:
	var changed: bool = false
	for id: String in registry.events:
		changed = _commit(id) or changed
	if changed:
		ledger_changed.emit()
		_game.save.call_deferred()


func save_key() -> String:
	return SAVE_KEY


func export_state() -> Dictionary:
	return _ledger.duplicate(true)


func import_state(data: Variant) -> void:
	_ledger = (data as Dictionary).duplicate(true) if data is Dictionary else {}
	touch_all()
	ledger_changed.emit()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or not (get_parent() as StorySystem).ruins.is_settled:
		return
	_wait = POLL
	touch("place")
	evaluate()
	_retry -= POLL
	if _retry <= 0.0:
		_retry = RETRY
		commit_pending()


func _judge(id: String) -> bool:
	if completed(id):
		return false
	var event: Dictionary = registry.events[id]
	var done: bool = facts.any_group(event["conditions"])
	if not done and (found(id) or not facts.any_group(event["discover"])):
		return false
	var row: Dictionary = _row(id)
	var now: int = int(Time.get_unix_time_from_system())
	if not found(id):
		row["found_at"] = now
	row["pack"] = event["pack"]
	row["pack_version"] = event["pack_version"]
	row["version"] = int(event["version"])
	row["effects"] = effects_of(id)
	row["status"] = DONE if done else FOUND
	if done:
		row["done_at"] = now
	_ledger[id] = row
	if done:
		_commit(id)
		event_done.emit(id)
	else:
		event_found.emit(id)
	return true


func _commit(id: String) -> bool:
	var changed: bool = false
	for effect: Dictionary in registry.events[id]["effects"] if registry.events.has(id) else []:
		if effect["effect_id"] not in pending(id) or not executor.is_valid() or not executor.call(id, effect):
			continue
		var kept: Array = effects_of(id)
		kept.append(effect["effect_id"])
		_ledger[id]["effects"] = kept
		changed = true
		effect_committed.emit(id, effect["effect_id"])
	return changed


func _row(id: String) -> Dictionary:
	var row: Variant = _ledger.get(id)
	return row if row is Dictionary else {}
