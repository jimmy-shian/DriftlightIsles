class_name ItemCatalog
extends RefCounted

const CATEGORIES: Dictionary = {"plant": "花草", "stone": "石", "wood": "木", "mineral": "礦物", "soil": "土", "fish": "魚", "instrument": "樂器"}
const ITEMS: Dictionary = {
	"flower": {"label": "花草", "category": "plant", "icon": "life_meadow"},
	"stone": {"label": "石塊", "category": "stone", "icon": "raw_stone"},
	"wood": {"label": "木枝", "category": "wood", "icon": "raw_wood"},
	"soil": {"label": "土", "category": "soil", "icon": "raw_soil"},
	"sand": {"label": "砂", "category": "soil", "icon": "raw_sand"},
	"plank": {"label": "木板", "category": "wood", "icon": "plank"},
	"brick": {"label": "石磚", "category": "stone", "icon": "brick"},
	"thatch": {"label": "草束", "category": "plant", "icon": "thatch"},
	"flight_stone": {"label": "飛行石", "category": "mineral", "icon": "flight_stone"},
	"sky_lyre": {"label": "豎琴", "category": "instrument", "icon": "lyre"},
	"stone_chime": {"label": "石磬", "category": "instrument", "icon": "chime"},
	"wind_flute": {"label": "風笛", "category": "instrument", "icon": "flute"},
}
const MINERALS: Dictionary = {
	"quartz": {"label": "石英", "tint": Color("ece6d8")},
	"amethyst": {"label": "紫水晶", "tint": Color("bda4d0")},
	"copper_ore": {"label": "銅礦石", "tint": Color("d08a62")},
	"iron_ore": {"label": "鐵礦石", "tint": Color("a8705c")},
	"jade": {"label": "玉石", "tint": Color("a4cbaa")},
	"ore_chip": {"label": "小礦石", "tint": Color("dcb878")},
}
const CONVERT: Dictionary = {
	"wood": ["plank", 4],
	"stone": ["brick", 4],
	"soil": ["brick", 2],
	"sand": ["brick", 2],
	"flower": ["thatch", 2],
	"quartz": ["flight_stone", 1],
	"amethyst": ["flight_stone", 1],
	"copper_ore": ["flight_stone", 1],
	"iron_ore": ["flight_stone", 1],
	"jade": ["flight_stone", 1],
	"ore_chip": ["flight_stone", 1],
}
const AUTO_SOURCES: Dictionary = {"plank": ["wood"], "brick": ["stone", "soil", "sand"], "thatch": ["flower"]}
const SCRAP: String = "scrap_"
const INSTRUMENTS: Array[String] = ["sky_lyre", "stone_chime", "wind_flute"]


static func label(kind: String) -> String:
	if kind.begins_with(SCRAP):
		return label(kind.trim_prefix(SCRAP)) + "碎料"
	if MINERALS.has(kind):
		return MINERALS[kind]["label"]
	return str((ITEMS.get(kind, {}) as Dictionary).get("label", kind))


static func category(kind: String) -> String:
	return str((ITEMS.get(kind.trim_prefix(SCRAP), {}) as Dictionary).get("category", "mineral"))


static func category_label(id: String) -> String:
	return str(CATEGORIES.get(id, id))


static func icon_key(kind: String) -> String:
	kind = kind.trim_prefix(SCRAP)
	if MINERALS.has(kind) and SoftTheme.INDEX.REGIONS.has("raw_" + kind):
		return "raw_" + kind
	return str((ITEMS.get(kind, {}) as Dictionary).get("icon", "bag"))


static func icon(kind: String) -> Texture2D:
	return SoftTheme.icon(icon_key(kind))
