class_name TravelerOutfits
extends RefCounted

const DEFAULT_ID: String = "dawn_light"
const ORDER: Array[String] = ["dawn_light", "meadow_explorer", "starlight_night"]
const CATALOG: Dictionary = {
	"dawn_light": {
		"label": "晨光",
		"model": "res://assets/models/traveler/traveler_rig.glb",
		"atlas": "res://assets/models/traveler/traveler_dawn.png",
		"shade_tint": Color(0.925, 0.869, 0.841),
	},
	"meadow_explorer": {
		"label": "草野",
		"model": "res://assets/models/traveler/traveler_meadow.glb",
		"atlas": "res://assets/models/traveler/traveler_meadow.png",
		"shade_tint": Color(0.845, 0.875, 0.835),
	},
	"starlight_night": {
		"label": "星夜",
		"model": "res://assets/models/traveler/traveler_starlight.glb",
		"atlas": "res://assets/models/traveler/traveler_starlight.png",
		"shade_tint": Color(0.805, 0.815, 0.905),
	},
}
const CONFIG_PATH: String = "user://traveler_outfit.cfg"


static func valid_id(id: String) -> String:
	return id if CATALOG.has(id) else DEFAULT_ID


static func next_id(id: String) -> String:
	return ORDER[(ORDER.find(id) + 1) % ORDER.size()]


static func entry(id: String) -> Dictionary:
	return CATALOG[valid_id(id)]


static func model_path(id: String) -> String:
	return entry(id)["model"]


static func atlas_path(id: String) -> String:
	return entry(id)["atlas"]


static func shade_tint(id: String) -> Color:
	return entry(id)["shade_tint"]


static func label(id: String) -> String:
	return entry(id)["label"]


static func load_choice() -> String:
	var config: ConfigFile = ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return DEFAULT_ID
	var choice: Variant = config.get_value("traveler", "outfit", DEFAULT_ID)
	return valid_id(choice) if choice is String else DEFAULT_ID


static func save_choice(id: String) -> void:
	var config: ConfigFile = ConfigFile.new()
	config.set_value("traveler", "outfit", valid_id(id))
	var result: Error = config.save(CONFIG_PATH)
	if result != OK:
		push_warning("無法儲存旅人服裝偏好：%s" % error_string(result))
