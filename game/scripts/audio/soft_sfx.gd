class_name SoftSfx
extends Node

const _MIX_RATE: int = 22050
const _POOL_SIZE: int = 4
const _VOLUME_DB: float = -6.0
const _USUAL: float = 0.8
const _ROOT: String = "res://assets/audio/sfx/"
const _FILES: Dictionary = {
	"undo": ["build_undo"],
	"ui_tap": ["ui_tap"],
	"toggle": ["ui_toggle"],
	"close": ["ui_close"],
	"step_grass": ["step_grass_0", "step_grass_1"],
	"step_stone": ["step_stone_0", "step_stone_1", "step_stone_2", "step_stone_3"],
	"step_snow": ["step_snow_0", "step_snow_1", "step_snow_2", "step_snow_3"],
	"step_water": ["step_water_0", "step_water_1"],
}
const _DEEDS: Array[String] = ["undo", "place", "remove", "dig", "scrape", "chink", "catch", "cast", "reel"]
const _FILE_DB: float = 0.0
const _STEP_DB: float = 0.0

var _muted: bool = false
var _streams: Dictionary[String, AudioStreamWAV] = {}
var _pool: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _clips: Dictionary[String, Array] = {}
var _voices: Dictionary[String, AudioStreamPlayer] = {}
var _turns: Dictionary[String, int] = {}
var _level_db: float = 0.0
var _spoke: int = -1
var _desk: Node


func _ready() -> void:
	_ensure_setup()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_EXIT_TREE:
			_stop_all()
			if what == NOTIFICATION_EXIT_TREE and get_tree().node_added.is_connected(_listen):
				get_tree().node_added.disconnect(_listen)


func play(id: String) -> void:
	if _muted:
		return
	_ensure_setup()
	if id in _DEEDS:
		_spoke = Engine.get_process_frames()
	if _clips.has(id):
		_play_clip(id, id, _FILE_DB, 1.0)
		return
	if not _streams.has(id):
		return
	if not is_inside_tree():
		return
	var player: AudioStreamPlayer = _acquire_player()
	if player == null:
		return
	player.stream = _streams[id]
	player.play()


func step(surface: String, run: float) -> void:
	if _muted:
		return
	_ensure_setup()
	var hollow: bool = surface == "wood"
	var id: String = "step_stone" if hollow else "step_" + surface
	_play_clip(id, "step", _STEP_DB + lerpf(-3.0, 0.0, run), (0.78 if hollow else 1.0) * randf_range(0.95, 1.05))


func watch(desk: Node) -> void:
	_desk = desk
	for button: Node in desk.find_children("*", "BaseButton", true, false):
		_listen(button)
	get_tree().node_added.connect(_listen)


func _listen(node: Node) -> void:
	if node is BaseButton and is_instance_valid(_desk) and _desk.is_ancestor_of(node) and not node.has_meta(&"paper_tint") and not node.has_meta(&"heard"):
		node.set_meta(&"heard", true)
		(node as BaseButton).pressed.connect(_tap.bind(node))


func _tap(button: BaseButton) -> void:
	var id: String = "toggle" if button.get_meta(&"kind", "") == "switch" else ("close" if button.get_meta(&"glyph", "") == "close" else "ui_tap")
	_answer.call_deferred(id, Engine.get_process_frames())


func _answer(id: String, frame: int) -> void:
	if _spoke != frame:
		play(id)


func _play_clip(id: String, voice: String, level: float, pitch: float) -> void:
	if not is_inside_tree():
		return
	var takes: Array = _clips[id]
	_turns[id] = (_turns.get(id, -1) + (randi_range(1, takes.size() - 1) if takes.size() > 2 else 1)) % takes.size()
	var player: AudioStreamPlayer = _voices[voice]
	player.stream = takes[_turns[id]]
	player.volume_db = _level_db + level
	player.pitch_scale = pitch
	player.play()


func set_volume(value: float) -> void:
	_ensure_setup()
	set_muted(value <= 0.0)
	if value > 0.0:
		_level_db = linear_to_db(value / _USUAL)
		for player: AudioStreamPlayer in _pool:
			player.volume_db = _VOLUME_DB + linear_to_db(value / _USUAL)


func set_muted(value: bool) -> void:
	_muted = value
	if _muted:
		_stop_all()


func _ensure_setup() -> void:
	if _streams.is_empty():
		_build_streams()
	if _clips.is_empty():
		_load_clips()
	if _pool.is_empty():
		for i: int in range(_POOL_SIZE):
			var player: AudioStreamPlayer = AudioStreamPlayer.new()
			player.name = "SoftSfxPlayer%d" % i
			player.bus = &"Master"
			player.volume_db = _VOLUME_DB
			add_child(player)
			_pool.append(player)


func _acquire_player() -> AudioStreamPlayer:
	for player: AudioStreamPlayer in _pool:
		if not player.playing:
			return player
	if _pool.is_empty():
		return null
	var chosen: AudioStreamPlayer = _pool[_next_player % _pool.size()]
	_next_player = (_next_player + 1) % _pool.size()
	return chosen


func _load_clips() -> void:
	for id: String in _FILES:
		_clips[id] = (_FILES[id] as Array).map(func(file: String) -> AudioStream: return load(_ROOT + file + ".ogg"))
	for id: String in ["undo", "ui_tap", "toggle", "close", "step"]:
		var player := AudioStreamPlayer.new()
		player.name = "Clip_" + id
		add_child(player)
		_voices[id] = player


func _stop_all() -> void:
	for player: AudioStreamPlayer in _pool + _voices.values():
		if player.playing:
			player.stop()


func _build_streams() -> void:
	_streams["jump"] = _make_glide(330.0, 520.0, 0.13, 0.25, 0.18)
	_streams["land"] = _make_glide(165.0, 95.0, 0.11, 0.10, 0.18)
	_streams["takeoff"] = _make_glide(294.0, 587.0, 0.24, 0.30, 0.17)
	_streams["wing_open"] = _make_chord_glide(392.0, 523.0, 1.5, 0.22, 0.20, 0.16)
	_streams["wing_close"] = _make_glide(466.0, 311.0, 0.18, 0.20, 0.16)
	_streams["cast"] = _make_arc(260.0, 440.0, 340.0, 0.20, 0.45, 0.16)
	_streams["bite"] = _make_steps(PackedFloat32Array([587.0, 784.0]), 0.14, 0.15, 0.18)
	_streams["reel"] = _make_glide(370.0, 415.0, 0.09, 0.55, 0.14)
	_streams["catch"] = _make_steps(PackedFloat32Array([523.0, 659.0, 784.0]), 0.32, 0.15, 0.18)
	_streams["escape"] = _make_steps(PackedFloat32Array([440.0, 330.0, 262.0]), 0.24, 0.10, 0.16)
	_streams["place"] = _make_glide(240.0, 320.0, 0.12, 0.40, 0.18)
	_streams["remove"] = _make_glide(320.0, 210.0, 0.12, 0.40, 0.17)


func _make_glide(start_hz: float, end_hz: float, duration: float, tri_mix: float, gain: float) -> AudioStreamWAV:
	var count: int = maxi(int(roundf(duration * float(_MIX_RATE))), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	var inv_rate: float = 1.0 / float(_MIX_RATE)
	var inv_count: float = 1.0 / float(count)
	for i: int in range(count):
		var u: float = float(i) * inv_count
		var hz: float = lerpf(start_hz, end_hz, u)
		phase += TAU * hz * inv_rate
		var wave: float = _blend_wave(phase, tri_mix)
		var env: float = _soft_envelope(u, 0.16, 0.38)
		var sample_i16: int = clampi(int(roundf(wave * env * gain * 32767.0)), -32767, 32767)
		bytes.encode_s16(i * 2, sample_i16)
	return _wrap_wav(bytes)


func _make_chord_glide(start_hz: float, end_hz: float, ratio: float, duration: float, tri_mix: float, gain: float) -> AudioStreamWAV:
	var count: int = maxi(int(roundf(duration * float(_MIX_RATE))), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase_a: float = 0.0
	var phase_b: float = 0.0
	var inv_rate: float = 1.0 / float(_MIX_RATE)
	var inv_count: float = 1.0 / float(count)
	for i: int in range(count):
		var u: float = float(i) * inv_count
		var hz: float = lerpf(start_hz, end_hz, u)
		phase_a += TAU * hz * inv_rate
		phase_b += TAU * hz * ratio * inv_rate
		var wave: float = _blend_wave(phase_a, tri_mix) * 0.70 + sin(phase_b) * 0.30
		var env: float = _soft_envelope(u, 0.18, 0.40)
		var sample_i16: int = clampi(int(roundf(wave * env * gain * 32767.0)), -32767, 32767)
		bytes.encode_s16(i * 2, sample_i16)
	return _wrap_wav(bytes)


func _make_arc(start_hz: float, peak_hz: float, end_hz: float, duration: float, tri_mix: float, gain: float) -> AudioStreamWAV:
	var count: int = maxi(int(roundf(duration * float(_MIX_RATE))), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var phase: float = 0.0
	var inv_rate: float = 1.0 / float(_MIX_RATE)
	var inv_count: float = 1.0 / float(count)
	for i: int in range(count):
		var u: float = float(i) * inv_count
		var hz: float = lerpf(start_hz, peak_hz, u * 2.0) if u < 0.5 else lerpf(peak_hz, end_hz, (u - 0.5) * 2.0)
		phase += TAU * hz * inv_rate
		var wave: float = _blend_wave(phase, tri_mix)
		var env: float = _soft_envelope(u, 0.18, 0.40)
		var sample_i16: int = clampi(int(roundf(wave * env * gain * 32767.0)), -32767, 32767)
		bytes.encode_s16(i * 2, sample_i16)
	return _wrap_wav(bytes)


func _make_steps(notes: PackedFloat32Array, duration: float, tri_mix: float, gain: float) -> AudioStreamWAV:
	var count: int = maxi(int(roundf(duration * float(_MIX_RATE))), 1)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(count * 2)
	var note_count: int = maxi(notes.size(), 1)
	var phase: float = 0.0
	var inv_rate: float = 1.0 / float(_MIX_RATE)
	var inv_count: float = 1.0 / float(count)
	for i: int in range(count):
		var u: float = float(i) * inv_count
		var scaled: float = u * float(note_count)
		var idx: int = mini(int(scaled), note_count - 1)
		var local_u: float = scaled - float(idx)
		var hz: float = notes[idx]
		phase += TAU * hz * inv_rate
		var wave: float = _blend_wave(phase, tri_mix)
		var note_env: float = _soft_envelope(local_u, 0.14, 0.35)
		var master_env: float = _soft_envelope(u, 0.08, 0.25)
		var sample_i16: int = clampi(int(roundf(wave * note_env * master_env * gain * 32767.0)), -32767, 32767)
		bytes.encode_s16(i * 2, sample_i16)
	return _wrap_wav(bytes)


func _blend_wave(phase: float, tri_mix: float) -> float:
	var s: float = sin(phase)
	if tri_mix <= 0.0:
		return s
	var norm: float = fposmod(phase / TAU, 1.0)
	var tri: float = 4.0 * absf(norm - 0.5) - 1.0
	return lerpf(s, tri, tri_mix)


func _soft_envelope(u: float, attack: float, release: float) -> float:
	var env: float = 1.0
	if attack > 0.0 and u < attack:
		env = 0.5 - 0.5 * cos(PI * (u / attack))
	if release > 0.0 and u > 1.0 - release:
		var r: float = clampf((u - (1.0 - release)) / release, 0.0, 1.0)
		env = minf(env, 0.5 + 0.5 * cos(PI * r))
	return env


func _wrap_wav(bytes: PackedByteArray) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = _MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = bytes
	return wav
