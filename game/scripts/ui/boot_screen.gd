class_name BootScreen
extends Control

const NEXT_SCENE: String = "res://scenes/world/milestone_one.tscn"
const COVER_PATH: String = "res://assets/ui/boot/cover_%d.jpg"
const COVER_COUNT: int = 7
const FOCUS: Array[Vector2] = [Vector2(0.49, 0.57), Vector2(0.50, 0.54), Vector2(0.56, 0.56), Vector2(0.50, 0.51), Vector2(0.47, 0.50), Vector2(0.50, 0.59), Vector2(0.44, 0.51)]
const HOLD_SECONDS: float = 4.0
const BLEND_SECONDS: float = 1.2
const MIN_SECONDS: float = 1.2
const FADE_SECONDS: float = 0.6
const SETTLE_FRAMES: int = 6
const LOADED_SHARE: float = 0.4
const FILL_SPEED: float = 1.2
const BUILT_NODES: float = 2300.0
const PULSE_MSEC: int = 80
const BAR_HIGH: float = 6.0
const TEXT_SIZE: int = 28
const TRACK := Color("#D9CCB9")
const FILL := Color("#8A5C2E")
const WORDS := Color("#514337")
const FAILED: String = "載入失敗，點一下畫面重試"

enum Stage { LOADING, FAILED, ENTERING, LEAVING }

var stage: Stage = Stage.LOADING
var shown: float = 0.0
var order: Array[int] = []

var _ink: RID
var _font: Font
var _track: StyleBoxFlat
var _fill: StyleBoxFlat
var _built: int = 0
var _pulsed: int = 0
var _paint: ShaderMaterial
var _elapsed: float = 0.0
var _cover_time: float = 0.0
var _next: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://shaders/boot_cover.gdshader")
	var cover := ColorRect.new()
	cover.name = "Cover"
	cover.material = _paint
	cover.mouse_filter = MOUSE_FILTER_IGNORE
	cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(cover)
	resized.connect(_fit)
	var first: int = _draw_cover()
	_show_art("from", first, load(COVER_PATH % first) as Texture2D)
	_line_up()
	_font = SoftTheme.bold()
	_track = SoftTheme.groove(TRACK, 3)
	_fill = SoftTheme.groove(FILL, 3)
	_ink = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_ink, get_canvas_item())
	RenderingServer.canvas_item_set_z_index(_ink, 1)
	RenderingServer.canvas_item_set_default_texture_filter(_ink, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR)
	_fit()
	ResourceLoader.load_threaded_request(NEXT_SCENE)


func _fit() -> void:
	if not _ink.is_valid() or size.y <= 0.0:
		return
	_paint.set_shader_parameter("view_ratio", size.x / size.y)
	_write()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _ink.is_valid():
		RenderingServer.free_rid(_ink)


func _process(delta: float) -> void:
	_elapsed += delta
	if stage == Stage.LOADING or stage == Stage.FAILED:
		_turn_cover(delta)
	if stage != Stage.LOADING:
		return
	var progress: Array = []
	var status: int = ResourceLoader.load_threaded_get_status(NEXT_SCENE, progress)
	if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		push_error("cannot load " + NEXT_SCENE)
		stage = Stage.FAILED
		_write()
		return
	var part: float = 1.0 if status == ResourceLoader.THREAD_LOAD_LOADED else float(progress[0])
	shown = move_toward(shown, maxf(shown, part * LOADED_SHARE), delta * FILL_SPEED)
	_write()
	if status == ResourceLoader.THREAD_LOAD_LOADED and shown >= LOADED_SHARE - 0.001 and _elapsed >= MIN_SECONDS:
		stage = Stage.ENTERING
		_enter.call_deferred()


func _input(event: InputEvent) -> void:
	if stage == Stage.FAILED and event.is_pressed():
		stage = Stage.LOADING
		shown = 0.0
		ResourceLoader.load_threaded_request(NEXT_SCENE)
	get_viewport().set_input_as_handled()


func _enter() -> void:
	var tree: SceneTree = get_tree()
	await tree.process_frame
	var world: Node = (ResourceLoader.load_threaded_get(NEXT_SCENE) as PackedScene).instantiate()
	var veil := CanvasLayer.new()
	veil.name = "BootVeil"
	veil.layer = 100
	tree.root.add_child(veil)
	reparent(veil, false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_pulsed = Time.get_ticks_msec()
	tree.root.disable_3d = true
	tree.node_added.connect(_pulse)
	tree.root.add_child(world)
	tree.node_added.disconnect(_pulse)
	tree.root.disable_3d = false
	tree.root.move_child(veil, -1)
	tree.current_scene = world
	stage = Stage.LEAVING
	for i: int in SETTLE_FRAMES:
		await tree.process_frame
	shown = 1.0
	_write()
	var fade: Tween = create_tween()
	fade.tween_property(self, "modulate:a", 0.0, FADE_SECONDS).set_delay(0.15)
	await fade.finished
	veil.queue_free()


func _write() -> void:
	RenderingServer.canvas_item_clear(_ink)
	var width: float = minf(size.x * 0.36, 525.0)
	var bar := Rect2((size.x - width) * 0.5, size.y * 0.95 - BAR_HIGH, width, BAR_HIGH)
	_track.draw(_ink, bar)
	if shown > 0.0:
		_fill.draw(_ink, Rect2(bar.position, Vector2(maxf(width * shown, BAR_HIGH), BAR_HIGH)))
	var words: String = FAILED if stage == Stage.FAILED else "載入中 %d%%" % floori(shown * 100.0 + 0.001)
	_font.draw_string(_ink, Vector2(0.0, bar.position.y - 18.0), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, TEXT_SIZE, WORDS)


func _pulse(_node: Node) -> void:
	_built += 1
	var now: int = Time.get_ticks_msec()
	if now - _pulsed < PULSE_MSEC:
		return
	var delta: float = (now - _pulsed) / 1000.0
	_pulsed = now
	_turn_cover(delta)
	shown = maxf(shown, lerpf(LOADED_SHARE, 0.99, minf(_built / BUILT_NODES, 1.0)))
	_write()
	RenderingServer.force_draw(true, delta)


func _draw_cover() -> int:
	if order.is_empty():
		for i: int in COVER_COUNT:
			order.append(i + 1)
		order.shuffle()
		if order[0] == _next:
			order.push_back(order.pop_front())
	return order.pop_front()


func _show_art(slot: String, index: int, art: Texture2D) -> void:
	_paint.set_shader_parameter(slot + "_art", art)
	_paint.set_shader_parameter(slot + "_focus", FOCUS[index - 1])


func _line_up() -> void:
	_next = _draw_cover()
	ResourceLoader.load_threaded_request(COVER_PATH % _next)


func _turn_cover(delta: float) -> void:
	var before: float = _cover_time
	_cover_time += minf(delta, 0.1)
	if _cover_time < HOLD_SECONDS:
		return
	if before < HOLD_SECONDS:
		if ResourceLoader.load_threaded_get_status(COVER_PATH % _next) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_cover_time = before
			return
		_show_art("next", _next, ResourceLoader.load_threaded_get(COVER_PATH % _next) as Texture2D)
	var way: float = clampf((_cover_time - HOLD_SECONDS) / BLEND_SECONDS, 0.0, 1.0)
	_paint.set_shader_parameter("blend", smoothstep(0.0, 1.0, way))
	if way >= 1.0:
		_paint.set_shader_parameter("from_art", _paint.get_shader_parameter("next_art"))
		_paint.set_shader_parameter("from_focus", _paint.get_shader_parameter("next_focus"))
		_paint.set_shader_parameter("blend", 0.0)
		_cover_time = 0.0
		_line_up()
