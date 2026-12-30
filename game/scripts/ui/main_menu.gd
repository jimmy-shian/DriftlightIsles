class_name MainMenu
extends MenuPanel

signal map_requested
signal bag_requested
signal codex_requested
signal story_requested
signal settings_requested
signal life_requested

const ENTRY: Vector2 = Vector2(332.0, 96.0)
const FAILED: String = "儲存失敗。請重試，或先清出儲存空間。"

var entries: Dictionary = {}
var notice: Label
var leave_button: Button
var quit_call: Callable


func _ready() -> void:
	super._ready()
	close_button.text = "返回"
	close_button.custom_minimum_size = Vector2(140, 96)
	SoftTheme.captioned(close_button, "close", 34)
	SoftTheme.dress(close_button, "footer")
	SoftTheme.describe(close_button, "返回遊戲")
	close_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	close_button.add_theme_font_size_override(&"font_size", 21)


func _build() -> void:
	var paper := SoftTheme.panel(true)
	paper.content_margin_left = 32.0
	paper.content_margin_right = 32.0
	paper.content_margin_top = 10.0
	paper.content_margin_bottom = 10.0
	add_theme_stylebox_override(&"panel", paper)
	column.add_theme_constant_override(&"separation", 0)
	# 六個入口與存檔列分開，寫入失敗時不會擠走其他功能。
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override(&"separation", 36)
	column.add_child(spread)
	var folio := VBoxContainer.new()
	folio.add_theme_constant_override(&"separation", 0)
	spread.add_child(folio)
	header.reparent(folio, false)
	spread.draw.connect(func() -> void: SoftTheme.spine(spread, folio.size.x + 18.0))
	var seal := SoftTheme.stamp("island", 54)
	header.add_child(seal)
	SoftTheme.heading(heading("浮光群島"), 34)
	var picture := illustration(preload("res://assets/stories/v02_h01.webp"), Vector2(832, 468))
	folio.add_child(picture)
	var index := VBoxContainer.new()
	index.add_theme_constant_override(&"separation", 0)
	spread.add_child(index)
	var hand := FontVariation.new()
	hand.base_font = SoftTheme.FONT
	hand.spacing_glyph = 2
	hand.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-0.045, 1.0), Vector2.ZERO)
	for entry: Array in [["map", "地圖", map_requested], ["bag", "背包", bag_requested],
			["codex", "圖鑑", codex_requested], ["story", "故事石", story_requested],
			["life", "夥伴與種植", life_requested], ["settings", "設定", settings_requested]]:
		var made: Button = button(index, entry[1], ENTRY)
		SoftTheme.captioned(made, "animal" if entry[0] == "life" else entry[0], 54)
		SoftTheme.dress(made, "footer" if entry[0] == "settings" else "index")
		made.add_theme_font_override(&"font", hand)
		made.add_theme_font_size_override(&"font_size", 26)
		made.add_theme_constant_override(&"h_separation", 22)
		made.draw.connect(func() -> void:
			if made.is_hovered() or made.has_focus() or SoftTheme.is_dark(made):
				made.draw_circle(Vector2(made.size.x - 13, made.size.y * 0.5), 4.5, SoftTheme.SAGE, true, -1, true))
		made.pressed.connect(_pick.bind(entry[2]))
		entries[entry[0]] = made
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.draw.connect(func() -> void: SoftTheme.rule(footer, 0.0))
	column.add_child(footer)
	notice = Label.new()
	notice.text = FAILED
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size.x = 404.0
	notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var inset := StyleBoxFlat.new()
	inset.draw_center = false
	inset.border_color = Color(SoftTheme.CLAY, 0.7)
	inset.border_width_left = 3
	inset.content_margin_left = 16.0
	inset.content_margin_right = 20.0
	notice.add_theme_stylebox_override(&"normal", inset)
	notice.add_theme_constant_override(&"line_spacing", 5)
	notice.add_theme_font_size_override("font_size", 22)
	notice.add_theme_color_override("font_color", Color("87412b"))
	footer.add_child(notice)
	leave_button = button(footer, "知道了，仍要離開", Vector2(250.0, 96.0))
	leave_button.pressed.connect(_quit)
	var save_button: Button = button(footer, "儲存並退出", Vector2(188, 96))
	SoftTheme.captioned(save_button, "save", 38)
	SoftTheme.dress(save_button, "ribbon")
	save_button.add_theme_font_override(&"font", SoftTheme.FONT)
	save_button.add_theme_font_size_override(&"font_size", 22)
	save_button.pressed.connect(save_and_quit)
	entries["quit"] = save_button
	var resume: Button = button(footer, "繼續", Vector2(130, 96))
	SoftTheme.captioned(resume, "resume", 36)
	SoftTheme.dress(resume, "ribbon")
	resume.add_theme_color_override(&"font_color", SoftTheme.PINE)
	resume.pressed.connect(close)
	entries["resume"] = resume


func refresh() -> void:
	notice.visible = game.save_failed
	leave_button.visible = game.save_failed


func save_and_quit() -> void:
	if game.save():
		_quit()
	else:
		refresh()


func _quit() -> void:
	if quit_call.is_valid():
		quit_call.call()
	else:
		get_tree().quit()


func _pick(request: Signal) -> void:
	close()
	request.emit()
