class_name BuildCatalog
extends RefCounted

const DIR: String = "res://assets/models/build/"
const ORDER: Array[String] = [
	"floor_wood", "floor_stone", "wall_wood", "wall_window", "wall_door", "wall_stone", "pillar_wood", "pillar_stone",
	"roof_thatch", "roof_dome", "roof_slats", "fence", "lantern_post", "bench", "table", "planter",
]
const PIECES: Dictionary = {
	"floor_wood": {"label": "木地板", "snap": "floor"},
	"floor_stone": {"label": "石地板", "snap": "floor"},
	"wall_wood": {"label": "木牆", "snap": "wall"},
	"wall_window": {"label": "圓窗牆", "snap": "wall"},
	"wall_door": {"label": "拱門牆", "snap": "wall"},
	"wall_stone": {"label": "石牆", "snap": "wall"},
	"pillar_wood": {"label": "木柱", "snap": "pillar"},
	"pillar_stone": {"label": "石柱", "snap": "pillar"},
	"roof_thatch": {"label": "茅頂", "snap": "roof"},
	"roof_dome": {"label": "穹頂", "snap": "roof"},
	"roof_slats": {"label": "藤棚頂", "snap": "roof"},
	"fence": {"label": "圍欄", "snap": "wall"},
	"lantern_post": {"label": "燈柱", "snap": "free"},
	"bench": {"label": "長椅", "snap": "free"},
	"table": {"label": "圓桌", "snap": "free"},
	"planter": {"label": "盆栽", "snap": "free"},
	"raw_soil": {"label": "土塊", "snap": "block", "raw": "soil"},
	"raw_sand": {"label": "砂塊", "snap": "block", "raw": "sand"},
	"raw_stone": {"label": "石塊", "snap": "block", "raw": "stone"},
	"raw_wood": {"label": "原木", "snap": "log", "raw": "wood"},
	"raw_quartz": {"label": "石英塊", "snap": "gem", "raw": "quartz"},
	"raw_amethyst": {"label": "紫晶塊", "snap": "gem", "raw": "amethyst"},
	"raw_copper_ore": {"label": "銅礦塊", "snap": "gem", "raw": "copper_ore"},
	"raw_iron_ore": {"label": "鐵礦塊", "snap": "gem", "raw": "iron_ore"},
	"raw_jade": {"label": "玉石塊", "snap": "gem", "raw": "jade"},
	"raw_ore_chip": {"label": "小礦塊", "snap": "gem", "raw": "ore_chip"},
	"flight_stone": {"label": "飛行石", "snap": "block", "raw": "flight_stone"},
}
const RAW_ORDER: Array[String] = [
	"raw_soil", "raw_sand", "raw_stone", "raw_wood", "flight_stone",
	"raw_quartz", "raw_amethyst", "raw_copper_ore", "raw_iron_ore", "raw_jade", "raw_ore_chip",
]
const COSTS: Dictionary = {
	"floor_wood": {"plank": 1}, "floor_stone": {"brick": 1},
	"wall_wood": {"plank": 1}, "wall_window": {"plank": 1}, "wall_door": {"plank": 1}, "wall_stone": {"brick": 1},
	"pillar_wood": {"plank": 1}, "pillar_stone": {"brick": 1},
	"roof_thatch": {"thatch": 2, "plank": 2}, "roof_dome": {"brick": 4}, "roof_slats": {"plank": 2},
	"fence": {"plank": 1}, "lantern_post": {"plank": 1}, "bench": {"plank": 1}, "table": {"plank": 1},
	"planter": {"brick": 1, "thatch": 1},
}
const TEMPLATE_ORDER: Array[String] = ["hut", "stone_house", "pergola", "deck"]
const TEMPLATE_LABELS: Dictionary = {
	"hut": "圓茅舍",
	"stone_house": "穹頂石屋",
	"pergola": "藤蔓棚架",
	"deck": "賞景平台",
}


static func path(id: String) -> String:
	return DIR + id + ".glb"


static func available(id: String) -> bool:
	return is_raw(id) or ResourceLoader.exists(path(id))


static func is_raw(id: String) -> bool:
	return PIECES.has(id) and (PIECES[id] as Dictionary).has("raw")


static func cost(id: String) -> Dictionary:
	return {PIECES[id]["raw"]: 1} if is_raw(id) else COSTS.get(id, {})


static func total_cost(list: Array[Dictionary]) -> Dictionary:
	var total: Dictionary = {}
	for item: Dictionary in list:
		var need: Dictionary = cost(item["id"])
		for kind: String in need:
			total[kind] = int(total.get(kind, 0)) + int(need[kind])
	return total


static func label(id: String) -> String:
	if PIECES.has(id):
		return PIECES[id]["label"]
	return TEMPLATE_LABELS.get(id, id)


static func snap_kind(id: String) -> String:
	if PIECES.has(id):
		return PIECES[id]["snap"]
	return "template"


static func part(id: String, x: float, y: float, z: float, turn: int = 0) -> Dictionary:
	return {"id": id, "offset": Vector3(x, y, z), "turn": turn}


static func parts(id: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	match id:
		"hut":
			list = _house("floor_wood", "wall_wood", "pillar_wood", "roof_thatch")
		"stone_house":
			list = _house("floor_stone", "wall_stone", "pillar_stone", "roof_dome")
		"pergola":
			for x: float in [-2.0, 2.0]:
				for z: float in [-2.0, 2.0]:
					list.append(part("pillar_wood", x, 0.0, z))
			list.append(part("roof_slats", 0.0, 2.2, 0.0))
			list.append(part("bench", 0.0, 0.0, -1.4, 2))
			list.append(part("planter", 1.5, 0.0, 1.5))
		"deck":
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					list.append(part("floor_wood", x, 0.0, z))
				list.append(part("fence", x, 0.2, -2.0))
				list.append(part("fence", -2.0, 0.2, x, 1))
				list.append(part("fence", 2.0, 0.2, x, 3))
			list.append(part("lantern_post", -1.6, 0.2, -1.6))
			list.append(part("bench", 0.6, 0.2, -1.3, 2))
		_:
			list.append(part(id, 0.0, 0.0, 0.0))
	return list


static func _house(floor_id: String, wall_id: String, pillar_id: String, roof_id: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			list.append(part(floor_id, x, 0.0, z))
	list.append(part("wall_door", -1.0, 0.2, 2.0, 2))
	list.append(part("wall_window", 1.0, 0.2, 2.0, 2))
	list.append(part(wall_id, -1.0, 0.2, -2.0, 0))
	list.append(part("wall_window", 1.0, 0.2, -2.0, 0))
	list.append(part("wall_window", 2.0, 0.2, -1.0, 3))
	list.append(part(wall_id, 2.0, 0.2, 1.0, 3))
	list.append(part(wall_id, -2.0, 0.2, -1.0, 1))
	list.append(part("wall_window", -2.0, 0.2, 1.0, 1))
	for x: float in [-2.0, 2.0]:
		for z: float in [-2.0, 2.0]:
			list.append(part(pillar_id, x, 0.2, z))
	list.append(part(roof_id, 0.0, 2.4, 0.0))
	return list
