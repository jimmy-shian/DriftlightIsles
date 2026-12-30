class_name BootScreen
extends Control

const NEXT_SCENE: String = "res://scenes/world/milestone_one.tscn"
const COVER_PATH: String = "res://assets/ui/boot/cover_%d.jpg"
const COVER_COUNT: int = 7
const BACKDROP := Color("#F2EAE0")
const MIN_SECONDS: float = 1.2
const FADE_SECONDS: float = 0.6

var _label: Label
var _elapsed: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = BACKDROP
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(backdrop)
	var cover := TextureRect.new()
	cover.name = "Cover"
	cover.texture = load(COVER_PATH % randi_range(1, COVER_COUNT)) as Texture2D
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(cover)
	var plate := PanelContainer.new()
	plate.theme = SoftTheme.theme()
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.add_theme_stylebox_override("panel", SoftTheme.inscription())
	plate.set_anchors_preset(PRESET_CENTER_BOTTOM)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.offset_bottom = -28.0
	add_child(plate)
	_label = Label.new()
	_label.text = "載入中"
	_label.add_theme_color_override("font_color", SoftTheme.NIGHT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.custom_minimum_size.x = 150.0
	_label.add_theme_font_override("font", SoftTheme.bold())
	_label.add_theme_font_size_override("font_size", 24)
	plate.add_child(_label)
	ResourceLoader.load_threaded_request(NEXT_SCENE)


func _process(delta: float) -> void:
	_elapsed += delta
	_label.modulate.a = 0.90 + 0.10 * sin(_elapsed * TAU / (FADE_SECONDS * 3.0))
	var status: int = ResourceLoader.load_threaded_get_status(NEXT_SCENE)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or _elapsed < MIN_SECONDS:
		return
	set_process(false)
	if status != ResourceLoader.THREAD_LOAD_LOADED:
		push_error("cannot load " + NEXT_SCENE)
		_label.text = "載入失敗"
		return
	get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(NEXT_SCENE))
