class_name StoryFacts
extends RefCounted

const SIGNALS: Dictionary = {
	"visited": "discovery", "heard": "stories", "at_site": "place", "time": "place", "weather": "place",
	"home_fish": "place", "pieces_near": "build", "water_near": "place", "event": "events",
}

var _game: Gameplay
var _done: Callable


func _init(game: Gameplay, done: Callable) -> void:
	_game = game
	_done = done


func any_group(groups: Array) -> bool:
	for group: Array in groups:
		if group.all(holds):
			return true
	return false


func holds(test: Dictionary) -> bool:
	match str(test["fact"]):
		"visited":
			return _game.discovery.known(test["id"])
		"heard":
			return _game.stories.heard(test["id"])
		"at_site":
			var site: Dictionary = _game.stories.ruins.site(test["id"])
			return not site.is_empty() and Ruins.holds(site, _game.player.global_position)
		"time":
			return _game.sky != null and _game.sky.phase() == test["phase"]
		"weather":
			return _game.sky != null and _game.sky.weather == test["kind"]
		"home_fish":
			var total: int = _game.life.home_fish_count() if _game.life != null else 0
			for row: Dictionary in _game.fishing.export_home().values():
				total += int(row["count"])
			return total >= int(test["count"])
		"pieces_near":
			var near: int = 0
			for piece: Dictionary in _game.build.export_state():
				if Vector3(float(piece.get("x", INF)), float(piece.get("y", INF)), float(piece.get("z", INF))).distance_to(OuterIsles.vector(test["at"])) < float(test["reach"]):
					near += 1
			return near >= int(test["count"])
		"water_near":
			return WaterBody.find(_game.get_tree(), OuterIsles.vector(test["at"])) != null
		"event":
			return _done.call(test["id"])
	return false


static func watched(groups: Array) -> Array[String]:
	var names: Array[String] = []
	for group: Array in groups:
		for test: Dictionary in group:
			var name: String = SIGNALS[test["fact"]]
			if name not in names:
				names.append(name)
	return names
