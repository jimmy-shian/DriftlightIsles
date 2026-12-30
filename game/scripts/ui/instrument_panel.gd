class_name InstrumentPanel
extends PanelContainer

signal note_played(index: int)

const ROOT: String = "res://assets/audio/instruments/"
const NAMES: Array[String] = ["do", "re", "mi", "fa", "so", "la", "si"]
const REGISTERS: Array[String] = ["低音", "中音", "高音"]
const NOTE_COUNT: int = 21
const HIGH_DO: int = 14
const SEMITONES: Array[int] = [0, 2, 4, 5, 7, 9, 11]
const VOICES: int = 15
# 1280 × 720 的安全區內，面板四邊為 x = 100、1260，y = 282、696。
const LEFT_GAP := 100.0
const RIGHT_GAP := 20.0
const BOTTOM_GAP := 24.0
const KEY_SIZE := Vector2(96.0, 120.0)
const LETTERS: Array[Key] = [
	KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M,
	KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J,
	KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U,
]

var volume: float = 0.8:
	set(next):
		volume = next
		if volume <= 0.0:
			for voice: AudioStreamPlayer in _voices:
				voice.stop()
var make_button: Callable
var make_close: Callable
var close_button: Button
var keys: Array[Button] = []

var _kind: String = "sky_lyre"
var _voices: Array[AudioStreamPlayer] = []
var _next: int = 0
var _streams: Dictionary[String, Array] = {}
var _title: Label
var _instrument_art: TextureRect
var _glow: Array[Tween] = []


func _ready() -> void:
	var sheet := SoftTheme.panel()
	sheet.tone.a = 0.93
	sheet.content_margin_top = 17.0
	sheet.content_margin_bottom = 17.0
	add_theme_stylebox_override("panel", sheet)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for i: int in VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 14)
	add_child(spread)
	var grid := GridContainer.new()
	grid.columns = NAMES.size()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	spread.add_child(grid)
	keys.resize(NOTE_COUNT)
	_glow.resize(NOTE_COUNT)
	# 由高至低排版，訊號索引維持從最低音開始。
	for octave: int in range(REGISTERS.size() - 1, -1, -1):
		for degree: int in NAMES.size():
			_add_key(grid, octave, degree)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 8)
	spread.add_child(side)
	SoftTheme.divide_columns(spread, 0.05)
	close_button = make_close.call(side)
	_instrument_art = TextureRect.new()
	_instrument_art.custom_minimum_size = Vector2(96.0, 96.0)
	_instrument_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_instrument_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_instrument_art.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	side.add_child(_instrument_art)
	_title = Label.new()
	SoftTheme.heading(_title, 24)
	_title.custom_minimum_size.y = 62.0
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(_title)
	set_instrument(_kind)


func _add_key(grid: GridContainer, octave: int, degree: int) -> void:
	var index := octave * NAMES.size() + degree
	var key: Button = make_button.call(grid, "", KEY_SIZE)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.focus_mode = Control.FOCUS_NONE
	SoftTheme.note_key(key, octave)
	SoftTheme.symbol(key, "note_blossom", REGISTERS[octave] + " " + NAMES[degree])
	key.add_theme_constant_override(&"icon_max_width", 44)
	var syllable := _mark(key, NAMES[degree], 18)
	syllable.name = "Syllable"
	syllable.offset_left = 1.0
	syllable.offset_right = 27.0
	syllable.offset_top = -41.0
	syllable.offset_bottom = -15.0
	if not DisplayServer.is_touchscreen_available():
		var letter := _mark(key, OS.get_keycode_string(LETTERS[index]), 15)
		letter.offset_left = -27.0
		letter.offset_right = -7.0
		letter.offset_top = 16.0
		letter.offset_bottom = 38.0
		letter.modulate.a = 1.0
	key.button_down.connect(play.bind(index))
	keys[index] = key


func _mark(key: Button, text: String, size_px: int) -> Label:
	var mark := Label.new()
	mark.text = text
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.add_theme_font_override("font", SoftTheme.bold())
	mark.add_theme_font_size_override("font_size", size_px)
	mark.add_theme_color_override("font_outline_color", SoftTheme.PAPER)
	mark.add_theme_color_override("font_color", SoftTheme.NIGHT)
	mark.add_theme_constant_override("outline_size", 3)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.add_child(mark)
	mark.set_anchors_preset(Control.PRESET_CENTER)
	return mark


func fit(safe: Rect2) -> void:
	custom_minimum_size.x = maxf(safe.size.x - LEFT_GAP - RIGHT_GAP, 0.0)
	if size.x <= custom_minimum_size.x:
		return
	for key: Button in find_children("*", "Button", true, false):
		if key == close_button:
			continue
		for state: StringName in SoftTheme.STATES:
			if key.has_theme_stylebox_override(state):
				var box: StyleBox = key.get_theme_stylebox(state)
				box.content_margin_left = 0.0
				box.content_margin_right = 0.0


func set_instrument(id: String) -> void:
	if not id in ItemCatalog.INSTRUMENTS:
		return
	_kind = id
	if _title != null:
		_title.text = ItemCatalog.label(id)
		_instrument_art.texture = SoftTheme.glyph(ItemCatalog.ITEMS[id]["icon"])
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
	if is_visible_in_tree():
		preload_current()


func kind() -> String:
	return _kind


func preload_current() -> void:
	notes(_kind)


func notes(id: String) -> Array:
	if not _streams.has(id):
		var files: Array = []
		for file: String in ResourceLoader.list_directory(ROOT + id):
			if file.ends_with(".ogg"):
				files.append(file)
		files.sort()
		var loaded: Array = []
		for file: String in files:
			loaded.append(load(ROOT + id + "/" + file))
		_streams[id] = loaded
	return _streams[id]


func play(index: int) -> void:
	if index < 0 or index >= NOTE_COUNT or volume <= 0.0:
		return
	var list: Array = notes(_kind)
	var sample_index := mini(index, HIGH_DO)
	if sample_index >= list.size():
		return
	var voice: AudioStreamPlayer = _voices[_next]
	_next = (_next + 1) % _voices.size()
	# 各樂器已有低音 do 到高音 do 的錄音。用高音 do 補足其餘六音，每次重用聲部都重設音高。
	voice.stream = list[sample_index]
	voice.pitch_scale = pow(2.0, SEMITONES[index - HIGH_DO] / 12.0) if index > HIGH_DO else 1.0
	voice.volume_db = linear_to_db(maxf(volume, 0.001))
	voice.play()
	_flash(index)
	note_played.emit(index)


func _flash(index: int) -> void:
	if _glow[index] != null:
		_glow[index].kill()
	var key: Button = keys[index]
	key.modulate = Color(1.12, 1.07, 0.92, 1.0)
	_glow[index] = create_tween()
	_glow[index].tween_property(key, "modulate", Color.WHITE, 0.32)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not is_visible_in_tree() or key == null or (key.pressed and (key.ctrl_pressed or key.alt_pressed or key.meta_pressed)):
		return
	var index: int = LETTERS.find(key.physical_keycode)
	if index < 0:
		return
	get_viewport().set_input_as_handled()
	if key.echo:
		return
	SoftTheme.press(keys[index], key.pressed)
	if key.pressed:
		play(index)


func _notification(what: int) -> void:
	if what not in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		return
	for voice: AudioStreamPlayer in _voices:
		voice.stop()
	for key: Button in keys:
		SoftTheme.press(key, false)
