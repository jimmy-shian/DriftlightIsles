extends Control

signal pressed(action: String)

const SIZE: float = 64.0
const GAP: int = 8
const COLUMNS: int = 11
const ROWS: Array[Array] = [
	["cut", "lab_cut", "挖掘"], ["fill", "fill", "填回"], ["separate", "lab_separate", "切成兩島"], ["fuse", "lab_fuse", "融合"],
	["water", "lab_water", "加水"], ["spill", "lab_spill", "排水"], ["link", "lab_link", "連接目的島"], ["bridge", "lab_bridge", "架橋"],
	["rope", "lab_rope", "繫繩"], ["untie", "lab_untie", "解除連接"], ["core", "lab_core", "回到核心"],
	["helm", "lab_helm", "駕駛"], ["sail", "lab_sail", "出航"], ["anchor", "lab_anchor", "停駐"], ["drift", "lab_drift", "漂移"],
	["snapshot", "lab_snapshot", "快照"], ["preview", "lab_preview", "預覽還原"], ["restore", "lab_restore", "確認還原"],
	["undo", "undo", "復原"], ["hour", "lab_night", "入夜"], ["orbit", "lab_orbit", "面向天體"], ["land", "lab_land", "登陸天體"],
]

var buttons: Dictionary[String, Button] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var board := get_node_or_null("../Label") as Label
	if board != null:
		var paper := SoftTheme.note()
		paper.tone.a = 0.97
		paper.content_margin_left = 12.0
		paper.content_margin_right = 12.0
		paper.content_margin_top = 6.0
		paper.content_margin_bottom = 6.0
		board.add_theme_stylebox_override(&"normal", paper)
		board.add_theme_color_override(&"font_color", SoftTheme.NIGHT)
		board.add_theme_font_override(&"font", SoftTheme.FONT)
		board.position -= Vector2(paper.content_margin_left, paper.content_margin_top)
		board.reset_size()
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = COLUMNS
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	grid.draw.connect(_draw_paper.bind(grid))
	SoftTheme.divide_columns(grid, 0.25)
	add_child(grid)
	for row: Array in ROWS:
		var button: Button = SoftTheme.button("", Vector2.ONE * SIZE)
		SoftTheme.symbol(button, row[1], row[2])
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: pressed.emit(row[0]))
		grid.add_child(button)
		buttons[row[0]] = button
	grid.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 14)
	grid.grow_horizontal = Control.GROW_DIRECTION_BOTH
	grid.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _draw_paper(grid: GridContainer) -> void:
	var paper := SoftTheme.panel()
	paper.tone.a = 0.91
	grid.draw_style_box(paper, Rect2(Vector2.ZERO, grid.size).grow_individual(12, 5, 12, 5))
	SoftTheme.rule(grid, grid.size.y * 0.5, 0.23)
	for id: String in ["water", "link", "core", "snapshot", "hour"]:
		var cell := buttons[id].get_rect()
		PaintedBox.pencil(grid.get_canvas_item(), cell.position + Vector2(-GAP * 0.5, 9), cell.size.y - 18, Color(SoftTheme.CLAY, 0.48), true)


func mark(action: String, on: bool) -> void:
	SoftTheme.mark(buttons[action], on)


func set_night(night: bool) -> void:
	var button: Button = buttons["hour"]
	SoftTheme.wear(button, "lab_day" if night else "lab_night")
	SoftTheme.describe(button, "天亮" if night else "入夜")
