class_name SpeciesBook
extends RefCounted

const DAY: float = 86400.0
const LAND: Dictionary = {
	"sheep": {"label": "圓毛羊", "move": "walk", "level": 2, "food": ["plant"], "habitats": ["grass"], "room": 1.6, "birth": 0.10, "grow_days": 4.0, "life_days": 40.0, "forms": []},
	"deer": {"label": "鹿", "move": "walk", "level": 2, "food": ["plant"], "habitats": ["forest", "grass"], "room": 1.6, "birth": 0.08, "grow_days": 6.0, "life_days": 50.0, "forms": []},
	"crane": {"label": "鶴", "move": "fly", "level": 2, "food": ["plant", "beetle"], "habitats": ["wet", "grass"], "room": 1.5, "birth": 0.07, "grow_days": 6.0, "life_days": 60.0, "forms": [], "ride": true, "roams": true},
	"penguin": {"label": "企鵝", "move": "walk", "level": 2, "food": ["plant"], "habitats": ["snow"], "room": 1.5, "birth": 0.09, "grow_days": 5.0, "life_days": 45.0, "forms": ["ice"]},
	"bear": {"label": "熊", "move": "walk", "level": 3, "food": ["penguin"], "habitats": ["snow"], "room": 1.5, "birth": 0.03, "grow_days": 12.0, "life_days": 90.0, "forms": ["ice"]},
	"fox": {"label": "狐", "move": "walk", "level": 3, "food": ["penguin"], "habitats": ["snow"], "room": 1.5, "birth": 0.05, "grow_days": 6.0, "life_days": 40.0, "forms": ["fire"]},
	"beetle": {"label": "甲蟲", "move": "walk", "level": 2, "food": ["plant"], "habitats": ["grass", "forest"], "room": 2.0, "birth": 0.25, "grow_days": 1.0, "life_days": 8.0, "forms": ["fire"]},
}
const FISH: Dictionary = {
	"fish_0": {"label": "月白小魚", "move": "swim", "level": 2, "food": ["plant"], "habitats": ["water"], "room": 1.5, "birth": 0.12, "grow_days": 3.0, "life_days": 30.0, "forms": ["ice"]},
	"fish_1": {"label": "暖橘圓鰭", "move": "swim", "level": 2, "food": ["plant"], "habitats": ["water"], "room": 1.5, "birth": 0.10, "grow_days": 3.0, "life_days": 30.0, "forms": ["ice"]},
	"fish_2": {"label": "青苔斑斑", "move": "swim", "level": 2, "food": ["plant"], "habitats": ["water"], "room": 1.5, "birth": 0.10, "grow_days": 3.0, "life_days": 30.0, "forms": ["ice"]},
	"fish_3": {"label": "暮紫長尾", "move": "swim", "level": 2, "food": ["plant"], "habitats": ["water"], "room": 1.5, "birth": 0.06, "grow_days": 4.0, "life_days": 40.0, "forms": ["ice"]},
}
const FORMS: Dictionary = {
	"ice": {"label": "霜形態", "act": "結冰", "isle": "coldland", "hint": "帶牠到寒地島走走"},
	"fire": {"label": "暖焰形態", "act": "燒草", "isle": "caveland", "hint": "帶牠穿過洞窟島的通道"},
}


static func row(species: String) -> Dictionary:
	return LAND.get(species, FISH.get(species, {}))


static func known(species: String) -> bool:
	return LAND.has(species) or FISH.has(species)


static func is_fish(species: String) -> bool:
	return FISH.has(species)


static func label(species: String) -> String:
	return str(row(species).get("label", species))


static func can_ride(species: String) -> bool:
	return bool(row(species).get("ride", false))


static func forms(species: String) -> Array:
	return row(species).get("forms", [])
