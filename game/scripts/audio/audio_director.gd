class_name AudioDirector
extends Node

const ROOT: String = "res://assets/audio/"
const FADE_SEC: float = 3.0
const SILENT_DB: float = -60.0
const AUTO: String = "auto"
const HURRY: float = 4.0
const CATALOG: Dictionary = {
	"home_sunlit": {"title": "晴光家園", "file": "bgm/bgm_home_sunlit.ogg"},
	"home_sunlit_b": {"title": "草坡午後", "file": "bgm/bgm_home_sunlit_b.ogg"},
	"home_starlight": {"title": "星光家園", "file": "bgm/bgm_home_starlight.ogg"},
	"home_starlight_b": {"title": "靜夜微光", "file": "bgm/bgm_home_starlight_b.ogg"},
	"island_forest": {"title": "林間小徑", "file": "bgm/bgm_island_forest.ogg"},
	"island_forest_b": {"title": "葉影低語", "file": "bgm/bgm_island_forest_b.ogg"},
	"island_water": {"title": "水光漣漪", "file": "bgm/bgm_island_water.ogg"},
	"island_water_b": {"title": "湖心倒影", "file": "bgm/bgm_island_water_b.ogg"},
	"island_sky": {"title": "雲上微風", "file": "bgm/bgm_island_sky.ogg"},
	"island_sky_b": {"title": "高空漫遊", "file": "bgm/bgm_island_sky_b.ogg"},
	"island_cold": {"title": "霜晨", "file": "bgm/bgm_island_cold.ogg"},
	"island_cold_b": {"title": "薄雪", "file": "bgm/bgm_island_cold_b.ogg"},
}
const TRACKS: Dictionary = {
	"home_day": ["home_sunlit", "home_sunlit_b"],
	"home_night": ["home_starlight", "home_starlight_b"],
	"forest": ["island_forest", "island_forest_b"],
	"water": ["island_water", "island_water_b"],
	"sky": ["island_sky", "island_sky_b"],
	"cold": ["island_cold", "island_cold_b"],
}
const BEDS: Dictionary = {
	"home_day": "ambience/amb_home_meadow.ogg",
	"home_night": "ambience/amb_home_night.ogg",
	"forest": "ambience/amb_island_forest.ogg",
	"water": "ambience/amb_island_water.ogg",
	"sky": "ambience/amb_island_sky.ogg",
	"cold": "ambience/amb_island_cold.ogg",
	"underwater": "ambience/amb_underwater_loop.ogg",
}

var music_volume: float = 0.7
var ambience_volume: float = 0.7
var sound_volume: float = 0.8
var zone: String = ""
var bed: String = ""
var current_track: String = ""
var track_choice: String = AUTO:
	set(next):
		if next == track_choice:
			return
		track_choice = next
		_refresh_music()

var _music: Array[AudioStreamPlayer] = []
var _beds: Array[AudioStreamPlayer] = []
var _music_live: int = 0
var _bed_live: int = 0
var _turn: int = 0
var _pending: bool = false
var _splash: AudioStreamPlayer
var _bed_names: Array[String] = ["", ""]
var _ducked: float = 1.0
var _duck_target: float = 1.0


static func available_tracks() -> Array:
	return CATALOG.keys().filter(has_track)


static func has_track(track_id: String) -> bool:
	return CATALOG.has(track_id) and ResourceLoader.exists(ROOT + str(CATALOG[track_id]["file"]))


static func title(track_id: String) -> String:
	return str(CATALOG[track_id]["title"]) if CATALOG.has(track_id) else ""


func _ready() -> void:
	for i: int in 2:
		_music.append(_voice())
		_beds.append(_voice())
		_music[i].finished.connect(_on_music_finished.bind(i))
	_splash = AudioStreamPlayer.new()
	_splash.stream = load(ROOT + "creature_splash_fish.ogg")
	add_child(_splash)
	_refresh_music()


func _voice() -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	voice.volume_db = SILENT_DB
	add_child(voice)
	return voice


func set_zone(next_zone: String, next_bed: String) -> void:
	if next_zone != zone:
		zone = next_zone
		_refresh_music()
	if next_bed != bed:
		bed = next_bed
		_turn_bed()


func _turn_bed() -> void:
	if _bed_names[_bed_live] == bed:
		return
	var other: int = 1 - _bed_live
	if _beds[other].playing and _bed_names[other] != bed:
		return
	_bed_live = other
	if _beds[other].playing:
		return
	var stream := load(ROOT + str(BEDS[bed])) as AudioStreamOggVorbis
	stream.loop = true
	_bed_names[other] = bed
	_beds[other].stream = stream
	_beds[other].volume_db = SILENT_DB
	_beds[other].play()


func duck(value: bool) -> void:
	_duck_target = 0.25 if value else 1.0


func splash(strength: float) -> void:
	if sound_volume <= 0.0 or _splash.stream == null:
		return
	_splash.volume_db = linear_to_db(sound_volume * clampf(strength / 10.0, 0.3, 1.0))
	_splash.pitch_scale = randf_range(0.85, 1.05)
	_splash.play()


func hush() -> void:
	if _splash != null:
		_splash.stop()


func _playlist() -> Array:
	if has_track(track_choice):
		return [track_choice]
	return (TRACKS.get(zone, []) as Array).filter(has_track)


func _refresh_music() -> void:
	if _music.is_empty():
		return
	var list: Array = _playlist()
	_pending = not list.has(current_track) and (not list.is_empty() or current_track != "")
	_start_pending()


func _start_pending() -> void:
	if not _pending or _music[1 - _music_live].playing:
		return
	_pending = false
	_music_live = 1 - _music_live
	_play_track(_music_live)


func _play_track(index: int) -> void:
	_pending = false
	var list: Array = _playlist()
	if list.is_empty():
		current_track = ""
		return
	current_track = list[_turn % list.size()]
	var stream := load(ROOT + str(CATALOG[current_track]["file"])) as AudioStreamOggVorbis
	stream.loop = false
	_music[index].stream = stream
	_music[index].volume_db = SILENT_DB
	_music[index].play()


func _on_music_finished(index: int) -> void:
	if index == _music_live:
		_turn += 1
		_play_track(index)


func _process(delta: float) -> void:
	_ducked = move_toward(_ducked, _duck_target, delta * 2.0)
	_fade(_music, _music_live, music_volume * _ducked, delta * (HURRY if _pending else 1.0))
	_start_pending()
	var waiting: bool = bed != "" and _bed_names[_bed_live] != bed
	_fade(_beds, _bed_live, ambience_volume, delta * (HURRY if waiting else 1.0))
	if waiting:
		_turn_bed()


func _fade(voices: Array[AudioStreamPlayer], live: int, volume: float, delta: float) -> void:
	for i: int in voices.size():
		var voice: AudioStreamPlayer = voices[i]
		var target: float = volume if i == live else 0.0
		var now: float = db_to_linear(voice.volume_db) if voice.volume_db > SILENT_DB else 0.0
		now = move_toward(now, target, delta / FADE_SEC) if volume > 0.0 else 0.0
		voice.volume_db = linear_to_db(now) if now > 0.001 else SILENT_DB
		if i != live and now <= 0.001 and voice.playing:
			voice.stop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		hush()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		for voice: AudioStreamPlayer in _music + _beds:
			voice.stream_paused = what == NOTIFICATION_APPLICATION_PAUSED
		hush()
