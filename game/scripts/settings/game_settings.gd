class_name GameSettings
extends RefCounted

signal changed(key: String)

const DEFAULT_PATH: String = "user://settings.json"
const DEFAULTS: Dictionary = {
	"button_scale": 1.0,
	"mirrored": false,
	"sensitivity": 1.0,
	"invert_pitch": false,
	"comfort_camera": false,
	"show_hud": true,
	"music": 0.7,
	"ambience": 0.7,
	"sound": 0.8,
	"time": "auto",
	"weather": "auto",
	"shadows": true,
	"show_fps": false,
	"track": "auto",
	"quality": "mid",
	"frame_rate": "60",
	"camera_distance": 1.0,
	"camera_follow": 1.0,
}
const CHOICES: Dictionary = {
	"time": ["auto", "dawn", "day", "dusk", "night"],
	"weather": ["auto", "clear", "cloudy", "rain", "petals"],
	"track": ["auto"],
	"quality": ["low", "mid", "high"],
	"frame_rate": ["30", "60", "120"],
}
const RANGES: Dictionary = {
	"button_scale": Vector3(0.8, 1.3, 0.1),
	"sensitivity": Vector3(0.4, 2.0, 0.2),
	"music": Vector3(0.0, 1.0, 0.1),
	"ambience": Vector3(0.0, 1.0, 0.1),
	"sound": Vector3(0.0, 1.0, 0.1),
	"camera_distance": Vector3(0.7, 1.5, 0.1),
	"camera_follow": Vector3(0.0, 2.0, 0.2),
}

var path: String = ""
var _values: Dictionary = DEFAULTS.duplicate()
var _unknown: Dictionary = {}


static func choices(key: String) -> Array:
	var list: Array = (CHOICES[key] as Array).duplicate()
	if key == "track":
		list.append_array(AudioDirector.available_tracks())
	elif key == "frame_rate" and not QualityProfile.supports_high_rate():
		list.erase("120")
	return list


func load_file(file_path: String = DEFAULT_PATH) -> void:
	path = file_path
	var data: Dictionary = SaveStore.load_from(path)
	for key: Variant in data:
		if not DEFAULTS.has(key):
			_unknown[key] = data[key]
	for key: String in DEFAULTS:
		if not data.has(key) or typeof(data[key]) != typeof(DEFAULTS[key]):
			continue
		if RANGES.has(key):
			_values[key] = clampf(float(data[key]), (RANGES[key] as Vector3).x, (RANGES[key] as Vector3).y)
		else:
			_values[key] = data[key]


func value(key: String) -> Variant:
	if CHOICES.has(key) and not choices(key).has(_values[key]):
		return DEFAULTS[key]
	return _values[key]


func put(key: String, next: Variant) -> void:
	if RANGES.has(key):
		var span: Vector3 = RANGES[key]
		next = clampf(snappedf(float(next), span.z), span.x, span.y)
	if CHOICES.has(key) and not choices(key).has(next):
		return
	if _values[key] == next:
		return
	_values[key] = next
	_save()
	changed.emit(key)


func step(key: String, direction: int) -> void:
	if RANGES.has(key):
		put(key, float(_values[key]) + direction * (RANGES[key] as Vector3).z)
	elif CHOICES.has(key):
		var list: Array = choices(key)
		put(key, list[posmod(list.find(value(key)) + direction, list.size())])
	else:
		put(key, not bool(_values[key]))


func _save() -> void:
	if path == "":
		return
	var stored: Dictionary = _unknown.duplicate(true)
	stored.merge(_values, true)
	SaveStore.save_to(path, stored)
