class_name SoftTheme
extends RefCounted

const SAND: Color = Color("e7dece")
const LIGHT: Color = Color("faf6ed")
const SIDE: Color = Color("a69278")
const INK: Color = Color("5c5145")
const PINE: Color = Color("374e45")
const NIGHT: Color = Color("453c34")
const GOLD: Color = Color("d8b774")
const CLAY: Color = Color("9c5a3c")
const CREAM: Color = LIGHT
const COCOA: Color = INK
const SAGE: Color = Color("4f6d5c")
const MIST: Color = Color("899ea6")
const PAPER: Color = Color("f8f4eb")
const DOWN: Color = NIGHT
const PEACH: Color = CLAY
const FIELD: Color = Color("fffdf6c9")

const FONT: FontFile = preload("res://assets/fonts/NotoSerifTC-Medium.ttf")
const DIR: String = "res://assets/ui/sandstone/"
const JOURNAL := DIR + "journal/"
const INDEX = preload("res://scripts/ui/story_regions.gd")
const STAMPS := preload("res://assets/ui/sandstone/journal/icons.png")
const LIT_STAMPS := preload("res://assets/ui/sandstone/journal/icons_on.png")
const PAD: float = 18.0
const PLATES: Dictionary[String, Vector3] = {
	"tile": Vector3(3.0, 34.0, 2.0),
	"card": Vector3(2.5, 27.0, 2.0),
	"bar": Vector3(2.5, 26.0, 2.0),
	"note": Vector3(2.0, 24.0, 8.0),
	"panel": Vector3(1.5, 44.0, 16.0),
}
const SHAPES: Dictionary[String, Vector2] = {
	"disc": Vector2(184.0, 204.0),
	"orb": Vector2(96.0, 96.0),
	"arc_top": Vector2(220.0, 128.0),
	"arc_left": Vector2(120.0, 200.0),
}
const SHAPE_DEPTH: Dictionary[String, float] = {"disc": 20.0, "orb": 11.0, "arc_top": 17.0, "arc_left": 17.0}
const ICON_SPOT: Dictionary[String, Rect2] = {
	"disc": Rect2(0.15, 0.11, 0.7, 0.68),
	"orb": Rect2(0.17, 0.17, 0.66, 0.66),
	"arc_top": Rect2(0.28, 0.02, 0.5, 0.8),
	"arc_left": Rect2(0.10, 0.25, 0.68, 0.44),
}
const STATES: Array[StringName] = [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]
const FONT_STATES: Array[StringName] = [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]
const HOVER: Color = Color(0.97, 0.985, 0.96)
const FAINT: Color = Color(0.98, 0.98, 0.98, 0.56)

static var _paints: Dictionary[String, Texture2D] = {}
static var _boxes: Dictionary[String, PaintedBox] = {}
static var _bold: FontVariation
static var _theme: Theme
static var _actions: Dictionary = _action_index()


static func _action_index() -> Dictionary:
	var result := {}
	for group: Array in INDEX.SECTIONS.values():
		for key: String in group:
			result[key] = true
	return result


static func bold() -> FontVariation:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = FONT
		_bold.variation_embolden = 0.28
	return _bold


static func theme() -> Theme:
	var result: Theme = Theme.new()
	result.default_font = FONT
	result.default_font_size = 24
	result.set_font(&"font", &"Button", bold())
	result.set_font_size(&"font_size", &"Button", 24)
	result.set_font_size(&"font_size", &"Label", 24)
	result.set_color(&"font_color", &"Label", INK)
	result.set_stylebox(&"normal", &"LineEdit", field())
	result.set_stylebox(&"read_only", &"LineEdit", field())
	result.set_stylebox(&"focus", &"LineEdit", field(true))
	result.set_color(&"font_color", &"LineEdit", INK)
	result.set_color(&"font_placeholder_color", &"LineEdit", Color(INK, 0.70))
	result.set_color(&"caret_color", &"LineEdit", PINE)
	result.set_color(&"selection_color", &"LineEdit", PINE)
	result.set_color(&"font_selected_color", &"LineEdit", PAPER)
	for state: StringName in STATES:
		result.set_stylebox(state, &"Button", _box("bar", state == &"pressed", state))
	result.set_stylebox(&"focus", &"Button", StyleBoxEmpty.new())
	for state: StringName in FONT_STATES:
		result.set_color(state, &"Button", INK)
	result.set_color(&"font_pressed_color", &"Button", PINE)
	result.set_color(&"font_disabled_color", &"Button", Color(INK, 0.45))
	result.set_stylebox(&"panel", &"PanelContainer", panel())
	result.set_stylebox(&"background", &"ProgressBar", groove(Color(INK, 0.20)))
	result.set_stylebox(&"fill", &"ProgressBar", groove(GOLD))
	result.set_color(&"font_color", &"ProgressBar", INK)
	result.set_font_size(&"font_size", &"ProgressBar", 18)
	for bar: StringName in [&"VScrollBar", &"HScrollBar"]:
		var rail: StyleBoxFlat = groove(Color(SIDE, 0.19))
		rail.set_content_margin_all(4.0)
		result.set_stylebox(&"scroll", bar, rail)
		for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
			result.set_stylebox(state, bar, groove(Color(SAGE, 0.76)))
	var sheet: StyleBoxFlat = groove(LIGHT, 0)
	sheet.set_content_margin_all(20.0)
	result.set_stylebox(&"panel", &"AcceptDialog", sheet)
	for state: StringName in [&"embedded_border", &"embedded_unfocused_border"]:
		var frame: StyleBoxFlat = groove(LIGHT, 10)
		frame.set_expand_margin_all(12.0)
		frame.expand_margin_top = 48.0
		result.set_stylebox(state, &"Window", frame)
	result.set_color(&"title_color", &"Window", NIGHT)
	var blank := ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RGBA8))
	for state: StringName in [&"close", &"close_pressed"]:
		result.set_icon(state, &"Window", blank)
	return result


static func field(active: bool = false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = FIELD
	box.draw_center = not active
	box.border_color = PINE if active else Color(INK, 0.78)
	box.border_width_bottom = 2 if active else 1
	box.anti_aliasing = true
	box.content_margin_left = 20.0
	box.content_margin_right = 20.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	return box


static func paint(name: String) -> Texture2D:
	return _load("res://assets/ui/paint/%s.png" % name)


static func framed(texture: Texture2D) -> Texture2D:
	var key: String = "framed " + texture.resource_path
	if not _paints.has(key):
		var full: Vector2 = texture.get_size()
		var side: float = maxf(full.x, full.y)
		var box := AtlasTexture.new()
		box.atlas = texture
		box.region = Rect2(Vector2.ZERO, full)
		box.margin = Rect2((Vector2.ONE * side - full) * 0.5, Vector2.ONE * side - full)
		_paints[key] = box
	return _paints[key]


static func slab(name: String) -> Texture2D:
	return _load(JOURNAL + name + ".png")


static func glyph(name: String, dark: bool = false) -> Texture2D:
	var key: String = "ink/" + name + ("_on" if dark else "")
	if not _paints.has(key):
		if not INDEX.REGIONS.has(name):
			return _load(DIR + "glyphs/" + name + ("_on" if dark else "") + ".png")
		var image := AtlasTexture.new()
		if _actions.has(name):
			image.atlas = slab("actions_on" if dark else "actions")
		else:
			image.atlas = LIT_STAMPS if dark else STAMPS
		image.region = INDEX.REGIONS[name]
		image.filter_clip = true
		_paints[key] = image
	return _paints[key]


# 常用動作不印字，鍵盤、滑鼠和螢幕閱讀器仍有對應的操作名稱。
static func describe(btn: Button, title: String) -> void:
	if btn.accessibility_name != title:
		btn.accessibility_name = title
		btn.tooltip_text = title


static func stamp(icon_name: String, span: int) -> TextureRect:
	var image := TextureRect.new()
	image.texture = glyph(icon_name)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2.ONE * span
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image


static func symbol(btn: Button, icon_name: String, title: String = "") -> void:
	describe(btn, title if title != "" else btn.text)
	btn.text = ""
	if btn.get_meta(&"kind", "") == "bar" and not icon_name.begins_with("send_"):
		dress(btn, "bare")
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if btn.has_theme_constant_override(&"icon_max_width"):
		btn.remove_theme_constant_override(&"icon_max_width")
	wear(btn, icon_name)


static func captioned(btn: Button, icon_name: String, span: int) -> void:
	if btn.get_meta(&"kind", "") in ["orb", "bare", "bare_side"]:
		dress(btn, "bar")
	wear(btn, icon_name)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override(&"icon_max_width", span)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override(&"h_separation", 14)


static func art(name: String) -> Texture2D:
	return glyph("close" if name == "close_seal" else name)


static func icon(name: String) -> Texture2D:
	return art(name)


static func _load(path: String) -> Texture2D:
	if not _paints.has(path):
		_paints[path] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _paints[path]


static func sink(depth: float) -> float:
	return minf(depth, 1.5)


static func plate(name: String, dark: bool = false) -> PaintedBox:
	var spec: Vector3 = PLATES[name]
	var box := PaintedBox.new()
	box.texture = slab(name + ("_on" if dark else ""))
	box.cut = (PAD + spec.y) * spec.x
	box.edge = PAD + spec.y
	box.bleed = PAD
	box.linen = name in ["panel", "note"]
	if not box.linen:
		box.rule_color = Color(INK, 0.22)
		if dark:
			box.accent = GOLD
			box.texture = null
			box.back = Color(SAGE, 0.52)
	var drop: float = sink(spec.z) if dark else 0.0
	box.content_margin_left = 12.0
	box.content_margin_right = 12.0
	var air: float = 7.0 if name == "tile" else 5.0
	box.content_margin_top = air + drop
	box.content_margin_bottom = air + spec.z - drop
	return box


static func shape(name: String, dark: bool = false, flipped: bool = false) -> PaintedBox:
	var box := PaintedBox.new()
	box.texture = slab(name + ("_on" if dark else ""))
	box.body = SHAPES[name]
	box.bleed = PAD
	box.flipped = flipped
	return box


static func panel(adorned: bool = false) -> PaintedBox:
	var box: PaintedBox = plate("panel")
	box.content_margin_left = 24.0
	box.content_margin_right = 24.0
	box.content_margin_top = 18.0
	box.content_margin_bottom = 24.0
	if adorned:
		box.content_margin_left = 38.0
		box.content_margin_right = 38.0
		box.content_margin_top = 24.0
		box.content_margin_bottom = 28.0
	return box


static func rule(row: Control, y: float, strength: float = 0.45) -> void:
	PaintedBox.pencil(row.get_canvas_item(), Vector2(0.0, y), row.size.x, Color(INK, strength))


static func divider(row: Control, x: float, inset: float = 0.18) -> void:
	PaintedBox.pencil(row.get_canvas_item(), Vector2(x, row.size.y * inset), row.size.y * (1.0 - inset * 2.0), Color(INK, 0.38), true)


static func spine(row: Control, x: float) -> void:
	var top := row.size.y * 0.025
	for offset: float in [-2.5, 2.5]:
		PaintedBox.pencil(row.get_canvas_item(), Vector2(x + offset, top), row.size.y - top * 2.0, Color(INK, 0.32 if offset < 0.0 else 0.2), true)


static func columns(row: Container, inset: float = 0.25) -> void:
	var previous: Control
	for child: Node in row.get_children():
		if not child is Control or not child.visible:
			continue
		var cell := child as Control
		if previous != null and cell.position.x > previous.position.x:
			var x := (previous.get_rect().end.x + cell.position.x) * 0.5
			PaintedBox.pencil(row.get_canvas_item(), Vector2(x, cell.position.y + cell.size.y * inset), cell.size.y * (1.0 - 2.0 * inset), Color(INK, 0.32), true)
		previous = cell


static func divide_columns(row: Container, inset: float = 0.25) -> void:
	row.draw.connect(columns.bind(row, inset))
	row.sort_children.connect(row.queue_redraw)


static func table_heading(label: Label) -> void:
	heading(label, 25)
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.border_width_bottom = 1
	edge.border_color = Color(INK, 0.36)
	edge.content_margin_bottom = 5
	label.add_theme_stylebox_override(&"normal", edge)


static func heading(label: Label, size_px: int = 32) -> void:
	label.add_theme_font_override(&"font", bold())
	label.add_theme_font_size_override(&"font_size", size_px)
	label.add_theme_color_override(&"font_color", NIGHT)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


static func note(dark: bool = false) -> PaintedBox:
	var box: PaintedBox = plate("note", dark)
	box.content_margin_left = 24.0
	box.content_margin_right = 24.0
	box.content_margin_top = 12.0
	box.content_margin_bottom = 12.0
	return box


static func inscription() -> PaintedBox:
	var box := note()
	box.inscription = true
	box.texture = slab("orb")
	box.cut = (PAD + 24.0) * 3.0
	box.tone.a = 0.91
	return box


static func groove(tone: Color, radius: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = tone
	box.set_corner_radius_all(radius)
	box.corner_detail = 10
	box.anti_aliasing = true
	return box


static func peg(item: RID, center: Vector2, tint: Color) -> void:
	knob(item, center, 46.0, Color(INK, 0.36))
	RenderingServer.canvas_item_add_circle(item, center, 15.0, INK, true)
	RenderingServer.canvas_item_add_circle(item, center, 13.5, tint, true)
	RenderingServer.canvas_item_add_circle(item, center + Vector2(-4, -5), 4.0, Color(PAPER, 0.65), true)
	PaintedBox.pencil(item, center + Vector2(-8, 7), 16, Color(GOLD, 0.92), false, 1.6)


static func knob(item: RID, center: Vector2, width: float, tint: Color = Color.WHITE) -> void:
	var reach := Vector2.ONE * width * (0.5 + PAD / SHAPES["orb"].x)
	slab("orb").draw_rect(item, Rect2(center - reach, reach * 2.0), false, tint)


static func toggle(btn: Button, on: bool) -> void:
	var box := btn.get_theme_stylebox(&"normal") as SwitchBox
	if box == null:
		box = SwitchBox.new()
		box.position = float(on)
	elif box.lit != on:
		var previous := btn.get_meta(&"slide", null) as Tween if btn.has_meta(&"slide") else null
		if previous != null:
			previous.kill()
		var slide := btn.create_tween()
		btn.set_meta(&"slide", slide)
		slide.tween_method(func(value: float) -> void:
			box.position = value
			btn.queue_redraw(), box.position, float(on), 0.14).set_trans(Tween.TRANS_SINE)
	box.lit = on
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	for state: StringName in STATES:
		btn.add_theme_stylebox_override(state, box)
	btn.icon = null
	btn.text = ""
	describe(btn, str(btn.get_meta(&"switch_label", "")) + ("，開啟" if on else "，關閉"))
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT if on else HORIZONTAL_ALIGNMENT_RIGHT
	for state: StringName in FONT_STATES:
		btn.add_theme_color_override(state, PINE if on else INK)


static func button(text: String, min_size: Vector2 = Vector2(96, 96)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	if _theme == null:
		_theme = theme()
	btn.theme = _theme
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	dress(btn, "bar")
	return btn


static func round_button(icon: String, size: float) -> Button:
	var btn: Button = button("", Vector2(size, size))
	symbol(btn, icon, {"close_seal": "關閉", "prev": "前一項", "next": "下一項"}.get(icon, icon))
	return btn


static func tile_button(icon: String, caption: String, size: Vector2) -> Button:
	var btn: Button = button(caption, size)
	symbol(btn, icon, caption)
	return btn


static func dress(btn: Button, kind: String) -> void:
	btn.set_meta(&"kind", kind)
	if not btn.has_meta(&"wired"):
		btn.set_meta(&"wired", true)
		btn.button_down.connect(press.bind(btn, true))
		btn.button_up.connect(press.bind(btn, false))
		btn.visibility_changed.connect(_let_go.bind(btn))
		btn.resized.connect(_resized.bind(btn))
	_repaint(btn)


static func wear(btn: Button, icon: String) -> void:
	if btn.get_meta(&"glyph", "") == icon:
		return
	btn.set_meta(&"glyph", "close" if icon == "close_seal" else icon)
	btn.expand_icon = true
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.icon = glyph(btn.get_meta(&"glyph"), is_dark(btn))


static func ribbon(btn: Button) -> void:
	dress(btn, "bar")


static func note_key(btn: Button, octave: int) -> void:
	# 只染圓形紙底，中央的葉形音符與右上角唱名維持原色。
	btn.set_meta(&"paper_tint", [Color("f5ce9e"), Color("b9d7c3"), Color("bad8eb")][octave])
	dress(btn, "wash_dot")


static func mark(btn: Button, on: bool) -> void:
	if btn.get_meta(&"lit", false) != on:
		btn.set_meta(&"lit", on)
		_repaint(btn)


static func press(btn: Button, on: bool) -> void:
	if btn.get_meta(&"held", false) != on:
		btn.set_meta(&"held", on)
		_repaint(btn)


static func is_dark(btn: Button) -> bool:
	return btn.get_meta(&"lit", false) or btn.get_meta(&"held", false)


static func _let_go(btn: Button) -> void:
	if not btn.is_visible_in_tree():
		press(btn, false)


static func _repaint(btn: Button) -> void:
	if btn.get_meta(&"kind", "") == "switch":
		btn.self_modulate = Color(0.78, 0.76, 0.72) if btn.get_meta(&"held", false) else Color.WHITE
		return
	var dark: bool = is_dark(btn)
	var kind: String = btn.get_meta(&"kind", "bar")
	for state: StringName in STATES:
		btn.add_theme_stylebox_override(state, _fit(btn, kind, dark, state))
	btn.add_theme_stylebox_override(&"focus", _fit(btn, kind, dark, &"focus"))
	for state: StringName in FONT_STATES:
		btn.add_theme_color_override(state, PINE if dark else INK)
	btn.add_theme_color_override(&"icon_disabled_color", FAINT)
	if btn.has_meta(&"glyph"):
		btn.icon = glyph(btn.get_meta(&"glyph"), dark)


static func _resized(btn: Button) -> void:
	var kind: String = btn.get_meta(&"kind", "")
	if SHAPES.has(kind) or kind in ["bare", "bare_side", "wash_dot"]:
		_repaint(btn)


static func _fit(btn: Button, kind: String, dark: bool, state: StringName) -> PaintedBox:
	if kind in ["index", "footer", "ribbon"]:
		var entry := PaintedBox.new()
		entry.content_margin_left = 12.0
		entry.content_margin_right = 12.0
		entry.content_margin_top = 0.0
		entry.content_margin_bottom = 0.0
		if state != &"focus":
			entry.rule_color = GOLD if dark else Color(INK, 0.24 if kind == "index" else 0.0)
			entry.back = Color(SAGE, 0.54 if dark else (0.15 if state == &"hover" else 0.0))
			if kind == "ribbon" and not dark:
				entry.back = Color(GOLD, 0.38 if state == &"hover" else 0.23)
			if dark:
				entry.accent = GOLD
		return entry
	if PLATES.has(kind):
		return _box(kind, dark, state)
	var flipped: bool = btn.get_meta(&"flipped", false)
	var bare := kind in ["bare", "bare_side"]
	var dot := kind == "wash_dot"
	var base := "orb" if bare or dot else kind
	var box: PaintedBox = _tint(shape(base, dark and not bare and not dot, flipped), state)
	if bare:
		if dark and state != &"focus":
			box.side_mark = kind == "bare_side"
			box.accent = CLAY if box.side_mark else Color("bd8738")
			box.tone = Color(SAGE, 0.69)
		elif btn.get_meta(&"system", false) and state != &"focus":
			box.tone = Color(PAPER, 0.76)
		elif state == &"hover":
			box.tone = Color(SAND, 0.27)
		else:
			box.texture = null
	elif dot:
		box.tone *= btn.get_meta(&"paper_tint") as Color
		if state != &"focus":
			box.back = Color(INK, 0.21)
		if dark and state != &"focus":
			box.tone *= Color("e2d8c2")
			box.accent = GOLD
	elif not dark and btn.has_meta(&"paper_tint"):
		box.tone *= btn.get_meta(&"paper_tint") as Color
	if not bare and not dot:
		box.tone.a *= 0.88 if dark else 0.8
		if dark and state != &"focus" and kind == "orb":
			box.tone = Color(SAGE, 0.72)
			box.accent = GOLD
	var size: Vector2 = btn.size.max(btn.custom_minimum_size)
	var area: Rect2 = box.fitted(Rect2(Vector2.ZERO, size))
	var drop: float = sink(SHAPE_DEPTH[base]) / SHAPES[base].y if dark else 0.0
	var spot: Rect2 = ICON_SPOT[base]
	var symbol_name: String = btn.get_meta(&"glyph", "")
	if symbol_name in ["prev", "next", "close"] and bare:
		spot = Rect2(0.31, 0.31, 0.38, 0.38)
	elif btn.get_meta(&"system", false):
		spot = Rect2(0.23, 0.23, 0.54, 0.54)
	elif symbol_name == "note_blossom":
		spot = Rect2(0.18, 0.21, 0.58, 0.58)
	var left: float = 1.0 - spot.end.x if flipped else spot.position.x
	box.content_margin_left = area.position.x + left * area.size.x
	box.content_margin_right = size.x - box.content_margin_left - spot.size.x * area.size.x
	box.content_margin_top = area.position.y + (spot.position.y + drop) * area.size.y
	box.content_margin_bottom = size.y - box.content_margin_top - spot.size.y * area.size.y
	return box


static func _box(kind: String, dark: bool, state: StringName) -> PaintedBox:
	var key: String = "%s %s %s" % [kind, dark, state]
	if not _boxes.has(key):
		_boxes[key] = _tint(plate(kind, dark), state)
	return _boxes[key]


static func _tint(box: PaintedBox, state: StringName) -> PaintedBox:
	match state:
		&"hover":
			box.tone = HOVER
		&"disabled":
			box.tone = FAINT
		&"focus":
			box.texture = null
			box.back = Color.TRANSPARENT
			box.rule_color = Color.TRANSPARENT
			box.accent = Color.TRANSPARENT
	return box
