class_name LifeSystem
extends Node3D

signal changed

const KEY: String = "life"
const RESTORATION_PACK: String = "driftlight_restoration"
const VERSION: int = 1
const TICK: float = 5.0
const LOOK: float = 0.15
const SETTLE: float = 1.0
const MAX_AWAY: float = 30.0 * 86400.0
const NEWS_AFTER: float = 6.0 * 3600.0
const WILD_REACH: float = 3.0
const POND_ROOM: float = 12.0
const FIND_REACH: Dictionary = {"ice": 14.0, "fire": 12.0}
const POWER_REACH: float = 16.0
const NAMES: Array[String] = ["小滿", "阿棉", "雲朵", "米露", "豆豆", "青青", "晚風", "糖糖", "小葉", "月牙", "星子", "暖暖", "阿霧", "露珠", "團子", "小溪"]

var game: Gameplay
var roster := CompanionRoster.new()
var companions: Companions
var ecology: Ecology
var garden: Garden
var power: ElementPower
var near: Dictionary = {}
var now_call: Callable = Time.get_unix_time_from_system
var clock_at: float = 0.0
var ahead: float = 0.0
var last_news: Array = []

var _raw: Dictionary = {}
var _awake: bool = false
var _pending: bool = true
var _wait: float = 0.0
var _look: float = 0.0
var _tidy: float = 0.0
var _turn: int = 0


func setup(gameplay: Gameplay) -> void:
	game = gameplay


func _ready() -> void:
	name = "Life"
	ecology = Ecology.new()
	ecology.name = "Ecology"
	add_child(ecology)
	for id: String in SpeciesBook.FISH:
		ecology.add_water(pond_id(id), id, 0.0, POND_ROOM, [], true)
	companions = Companions.new()
	companions.name = "Companions"
	companions.player = game.player
	companions.world = game.world
	companions.fishing = game.fishing
	companions.pits = game.dig.pits
	companions.roster = roster
	add_child(companions)
	companions.notice.connect(_say)
	companions.moved.connect(_keep)
	garden = Garden.new()
	garden.name = "Garden"
	garden.player = game.player
	garden.inventory = game.inventory
	garden.build = game.build
	garden.pits = game.dig.pits
	add_child(garden)
	power = ElementPower.new()
	power.name = "Power"
	power.player = game.player
	power.build = game.build
	add_child(power)
	add_to_group(&"save_block")
	if game.stories != null and game.stories.events != null:
		game.stories.events.ledger_changed.connect(_sync_bloom)
		_sync_bloom()


func _sync_bloom() -> void:
	var events: StoryEvents = game.stories.events
	var regions: Array[String] = []
	for id: String in events.registry.events:
		var event: Dictionary = events.registry.events[id]
		if event["pack"] == RESTORATION_PACK and events.completed(id) and not regions.has(event["region"]):
			regions.append(event["region"])
	ecology.set_bloom(regions)


static func pond_id(species: String) -> String:
	return "pond:" + species


func save_key() -> String:
	return KEY


func export_state() -> Dictionary:
	if _awake:
		advance_to_now()
		companions.keep_spots()
	var state: Dictionary = _raw.duplicate(true)
	state["version"] = maxi(VERSION, int(CompanionRoster._number(state.get("version"), 0.0)))
	state["clock"] = clock_at
	state["ahead"] = ahead
	state["roster"] = roster.export_state()
	state["ecology"] = ecology.export_state()
	state["garden"] = garden.export_state()
	state["power"] = power.export_state()
	return state


func import_state(data: Variant) -> void:
	_raw = (data as Dictionary).duplicate(true) if data is Dictionary else {}
	clock_at = maxf(CompanionRoster._number(_raw.get("clock"), 0.0), 0.0)
	ahead = maxf(CompanionRoster._number(_raw.get("ahead"), 0.0), 0.0)
	roster.import_state(_raw.get("roster"))
	ecology.import_state(_raw.get("ecology"))
	garden.import_state(_raw.get("garden"))
	power.import_state(_raw.get("power"))
	_pending = true
	if _awake:
		_wake()


func _wake() -> void:
	_awake = true
	_pending = false
	var before: Dictionary = ecology.counts()
	var away: float = advance_to_now()
	last_news = ecology.summary(before) if away >= NEWS_AFTER else []
	var wildlife: Wildlife = game._wildlife()
	for index: int in Wildlife.HERDS.size():
		var goal: int = ecology.count_of(ecology.id_of_herd(index))
		for i: int in wildlife.herd_room(index) + 1:
			if not wildlife.settle(index, goal, false):
				break
	companions.restore()
	if not last_news.is_empty():
		_say("你不在的時候，" + str(last_news[0]))
	changed.emit()


func advance_to_now() -> float:
	var now: float = float(now_call.call())
	if not is_finite(now) or now <= 0.0:
		return 0.0
	if clock_at <= 0.0:
		clock_at = now
		return 0.0
	var gone: float = now - clock_at
	if gone <= 0.0:
		return 0.0
	clock_at = now
	var fresh: float = maxf(gone - ahead, 0.0)
	ahead = maxf(ahead - gone, 0.0)
	_live(minf(fresh, MAX_AWAY))
	return fresh


func _pond_resident(id: String) -> Vector3:
	var pond: PondWater = game.fishing.home_pond
	if pond == null or roster.row(id)["place"] != "home" or not SpeciesBook.is_fish(roster.row(id)["species"]):
		return Vector3.INF
	var at: Vector3 = companions.recalled(id, "home")
	return at if at.is_finite() and pond.covers(at) else Vector3.INF


func home_fish_count() -> int:
	var count: int = 0
	for id: String in roster.ids():
		if _pond_resident(id).is_finite():
			count += 1
	return count


func _live(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var residents: Dictionary = {}
	var sources: Dictionary = {}
	for id: String in roster.ids():
		var row: Dictionary = roster.row(id)
		if row["place"] != "home":
			continue
		var species: String = row["species"]
		var patch: String = ""
		if SpeciesBook.is_fish(species):
			var at: Vector3 = _pond_resident(id)
			if not at.is_finite():
				continue
			patch = pond_id(species)
			sources[species] = at
		else:
			patch = ecology.home_patch(species, roster.spot(id, "home"))
		if patch != "":
			residents[patch] = int(residents.get(patch, 0)) + 1
	for id: String in SpeciesBook.FISH:
		if ecology.count_of(pond_id(id)) != game.fishing.home_count(id):
			ecology.set_amount(pond_id(id), game.fishing.home_count(id))
	ecology.advance(seconds, residents)
	for id: String in SpeciesBook.FISH:
		var count: int = ecology.count_of(pond_id(id))
		if count > game.fishing.home_count(id):
			game.fishing.set_home_count(id, count, sources.get(id, Vector3.INF))
	garden.advance(seconds)
	power.advance(seconds)


func _physics_process(delta: float) -> void:
	if not _awake:
		var wildlife: Wildlife = game._wildlife()
		if wildlife == null or not wildlife.roaming():
			return
		if not _isle_ready():
			return
		companions.wildlife = wildlife
		power.bind_flora((game.get_parent() as MilestoneOne).scenery.flora)
		_wake()
	_wait += delta
	if _wait >= TICK:
		if float(now_call.call()) <= clock_at:
			ahead += _wait
			_live(_wait)
		else:
			advance_to_now()
		_wait = 0.0
	_look -= delta
	if _look <= 0.0:
		_look = LOOK
		_scan()
	_tidy -= delta
	if _tidy <= 0.0:
		_tidy = SETTLE
		_turn = (_turn + 1) % Wildlife.HERDS.size()
		companions.wildlife.settle(_turn, ecology.count_of(ecology.id_of_herd(_turn)))
		_find_forms()


func _isle_ready() -> bool:
	if game.shape == null or game.shape.is_quiet():
		return true
	for id: String in roster.ids():
		for key: String in ["home", "at"]:
			var at: Vector3 = companions.recalled(id, key)
			if at.is_finite() and game.shape.land_at(at + Vector3.UP * 0.2) != null:
				return false
	return true


func _scan() -> void:
	near = {}
	if companions.riding != "":
		near = {"id": companions.riding}
		return
	var player: Player = game.player
	if player.state != Player.State.GROUND and not player.in_water():
		return
	var id: String = companions.nearest()
	if id != "":
		near = {"id": id}
		return
	if player.state != Player.State.GROUND:
		return
	var best: float = WILD_REACH
	for animal: Wildlife.Animal in companions.wildlife.animals:
		if animal.mood == Wildlife.Mood.FLY:
			continue
		var gap: float = animal.at.distance_to(player.global_position)
		if gap < best:
			best = gap
			near = {"animal": animal}


func can_greet() -> bool:
	return _awake and not near.is_empty()


func context_title() -> String:
	if near.has("id"):
		return "下來" if near["id"] == companions.riding else str(roster.row(near["id"]).get("name", ""))
	return "靠近" + SpeciesBook.label((near["animal"] as Wildlife.Animal).kind) if near.has("animal") else ""


func greet() -> void:
	if near.has("id"):
		companions.greet(near["id"])
	elif near.has("animal"):
		calm(near["animal"])


func calm(animal: Wildlife.Animal) -> void:
	if animal.mood != Wildlife.Mood.FLY:
		animal.mood = Wildlife.Mood.REST
		animal.clock = 8.0


func pet(target: Dictionary, wave: bool = false) -> String:
	var who: String = ""
	var species: String = ""
	if target.has("id") and roster.has(target["id"]):
		companions.greet(target["id"])
		who = roster.row(target["id"])["name"]
		species = roster.row(target["id"])["species"]
	elif target.has("animal"):
		calm(target["animal"])
		species = (target["animal"] as Wildlife.Animal).kind
		who = SpeciesBook.label(species)
	else:
		return ""
	if game.sfx != null:
		game.sfx.play("bite" if SpeciesBook.is_fish(species) else "catch")
	if wave:
		return who + "抬起頭看著你"
	return who + ("繞著你的手轉了一圈" if SpeciesBook.is_fish(species) else "輕輕靠了過來")


func suggest() -> String:
	var used: Array[String] = []
	for id: String in roster.ids():
		used.append(roster.row(id)["name"])
	var free: Array = NAMES.filter(func(name: String) -> bool: return name not in used)
	return (free if not free.is_empty() else NAMES).pick_random()


func name_wild(animal: Wildlife.Animal, title: String) -> String:
	if not _awake or CompanionRoster.clean_name(title).is_empty() or animal not in companions.wildlife.animals or animal.mood == Wildlife.Mood.FLY:
		return ""
	var patch: String = ecology.id_of_herd(animal.herd)
	if not ecology.take(patch):
		if ecology.count_of(patch) < 1:
			return ""
		ecology.set_amount(patch, ecology.count_of(patch) - 1)
	if not companions.wildlife.detach(animal):
		ecology.give(patch)
		return ""
	var id: String = roster.add(animal.kind, title, {"size": animal.size, "place": "home", "from": patch})
	companions.remember(id, "home", animal.at)
	companions.remember(id, "at", animal.at)
	companions.adopt(id, animal)
	_keep()
	return id


func name_fish(species: String, title: String, from_pond: bool) -> String:
	if not SpeciesBook.is_fish(species) or CompanionRoster.clean_name(title).is_empty():
		return ""
	var pool: Vector3 = game.fishing.school_point(species) if from_pond else Vector3.INF
	if not game.fishing.take_one(species, from_pond):
		return ""
	var id: String = roster.add(species, title, {"from": "pond" if from_pond else "bag"})
	ecology.set_amount(pond_id(species), game.fishing.home_count(species))
	if pool != Vector3.INF:
		companions.remember(id, "home", pool)
		if not _awake:
			roster.put(id, "home")
		elif companions.order(id, "home"):
			return id
	_keep()
	return id


func command(id: String, place: String) -> String:
	if not _awake:
		return "稍等一下，島還在醒來"
	if companions.order(id, place):
		return ""
	if place == "home":
		return "家園那裡暫時沒有合適的位置"
	return "這裡沒有合適的落腳處，換個開闊的地方再叫牠"


func _form_spot(form: String) -> Vector3:
	if form == "ice":
		return game.world.isles.spot("coldland", "pond")
	return game.world.isles.center("caveland") + Vector3(0.0, 2.0, 0.0)


func beside(id: String) -> bool:
	var row: Dictionary = roster.row(id)
	if row.is_empty():
		return false
	if companions.riding == id:
		return true
	if row["place"] == "follow" and SpeciesBook.is_fish(row["species"]):
		return true
	return companions.position_of(id).distance_to(game.player.global_position) < POWER_REACH


func _find_forms() -> void:
	for form: String in SpeciesBook.FORMS:
		if game.player.global_position.distance_to(_form_spot(form)) > float(FIND_REACH[form]):
			continue
		for id: String in roster.ids():
			if beside(id) and roster.unlock(id, form):
				_say("%s遇見了%s，學會%s" % [roster.row(id)["name"], "霜光" if form == "ice" else "洞裡的暖光", SpeciesBook.FORMS[form]["label"]])
				if game.sfx != null:
					game.sfx.play("catch")
				_keep()


func use_power(id: String) -> String:
	var row: Dictionary = roster.row(id)
	var form: String = str(row.get("form", ""))
	if form == "" or form not in SpeciesBook.forms(row["species"]) or form not in row["forms"]:
		return "先切換到特殊形態"
	if not beside(id):
		return "%s離得太遠了" % roster.row(id)["name"]
	if _awake:
		advance_to_now()
	var player: Player = game.player
	var way: Vector3 = Vector3(-sin(player.visual.global_rotation.y), 0.0, -cos(player.visual.global_rotation.y))
	var reason: String = ""
	for reach: float in [3.0, 4.5, 2.2, 6.0]:
		var at: Vector3 = player.global_position + way * reach
		if form == "ice":
			var why: String = power.freeze_reason(at)
			if why == "" and power.freeze(at):
				_keep()
				return ""
			reason = why if reason == "" else reason
		else:
			var hit: Dictionary = companions._floor(at + Vector3.UP * 3.0, 7.0)
			var spot: Vector3 = hit["position"] if not hit.is_empty() else at
			var why: String = power.burn_reason(spot)
			if why == "" and power.burn(spot):
				_keep()
				return ""
			reason = why if reason == "" else reason
	return reason


func plant(kind: String) -> String:
	var at: Vector3 = garden.spot_ahead(game.player)
	var reason: String = garden.plant_reason(kind, at)
	if reason != "":
		return reason
	if _awake:
		advance_to_now()
	if not garden.plant(kind, at):
		return "現在種不下去"
	_keep()
	return ""


func unplant() -> bool:
	if not garden.pick_near(game.player.global_position):
		return false
	_keep()
	return true


func _say(text: String) -> void:
	if game.hud != null:
		game.hud.toast(text, 4.0)


func _keep() -> void:
	changed.emit()
	if _awake:
		game.save.call_deferred()
