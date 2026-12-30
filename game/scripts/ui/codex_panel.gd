class_name CodexPanel
extends MenuPanel

var current: String = DiscoveryLog.CATEGORIES[0]
var tabs: Dictionary = {}
var body: Label
var _art: TextureRect
var _scroll: ScrollContainer
var _review: GridContainer
var _columns: Array[Label] = []

const REVIEW: String = "回顧"
const EARLIER: String = "較早以前"
const UNPLACED: String = "未記錄"
const EMPTY: String = "還沒有紀錄，四處走走看看"
const ICONS := {"島嶼": "island", "水域": "water", "洞穴": "cave", "動物": "animal", "魚": "fish_species", "古蹟": "ruin", REVIEW: "codex_recent"}
const CLOUDS := preload("res://assets/stories/d017_lan_xu_clouds.webp")
const STREAM := preload("res://assets/stories/d017_chen_shu_channel.webp")
const SHORE := preload("res://assets/stories/d017_chen_shu_shore_echo.webp")


func _build() -> void:
	heading("圖鑑")
	for category: String in DiscoveryLog.CATEGORIES + [REVIEW]:
		var tab: Button = button(header, category, Vector2(96.0, 96.0))
		SoftTheme.symbol(tab, ICONS[category])
		tab.pressed.connect(show_category.bind(category))
		tabs[category] = tab
	_scroll = scroll_area()
	var page := HBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 40)
	_scroll.add_child(page)
	_art = illustration(CLOUDS, Vector2(544, 306))
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	page.add_child(_art)
	page.draw.connect(func() -> void:
		if _art.visible:
			SoftTheme.spine(page, _art.get_rect().end.x + 20.0))
	page.sort_children.connect(page.queue_redraw)
	body = Label.new()
	SoftTheme.heading(body, 27)
	body.add_theme_constant_override("line_spacing", 14)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	_build_review(page)
	game.discovery.discovered.connect(_on_found.unbind(2))


func _on_found() -> void:
	if not visible:
		return
	var kept: int = _scroll.scroll_vertical
	refresh()
	_scroll.scroll_vertical = kept


func _build_review(page: HBoxContainer) -> void:
	_review = GridContainer.new()
	_review.columns = 3
	_review.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_review.add_theme_constant_override("h_separation", 20)
	_review.add_theme_constant_override("v_separation", 10)
	page.add_child(_review)
	for title: String in ["發現", "所在島", "首次發現"]:
		var heading: Label = _cell(title)
		SoftTheme.table_heading(heading)
	for i: int in _review.columns:
		var values: Label = _cell("")
		values.add_theme_constant_override("line_spacing", 10)
		_columns.append(values)
	_review.hide()


func _cell(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_review.add_child(label)
	return label


func _show_review() -> void:
	var names: PackedStringArray = []
	var isles: PackedStringArray = []
	var times: PackedStringArray = []
	for id: String in game.discovery.recent():
		var isle: String = game.discovery.isle_title(id)
		names.append(str(game.discovery.entries[id]["title"]))
		isles.append(isle if isle != "" else UNPLACED)
		times.append(when(game.discovery.time_of(id)))
	_columns[0].text = "\n".join(names)
	_columns[1].text = "\n".join(isles)
	_columns[2].text = "\n".join(times)
	_review.visible = not names.is_empty()
	body.visible = names.is_empty()
	body.text = EMPTY


static func when(stamp: float) -> String:
	if stamp <= 0.0:
		return EARLIER
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(int(stamp) + int(Time.get_time_zone_from_system()["bias"]) * 60)
	return "%d/%02d/%02d %02d:%02d" % [date["year"], date["month"], date["day"], date["hour"], date["minute"]]


func refresh() -> void:
	show_category(current)


func show_category(category: String) -> void:
	current = category
	_scroll.scroll_vertical = 0
	match category:
		"水域", "魚":
			_art.texture = SHORE
		"洞穴", "古蹟":
			_art.texture = STREAM
		_:
			_art.texture = CLOUDS
	for id: String in tabs:
		SoftTheme.mark(tabs[id], id == category)
	_art.visible = category != REVIEW
	_review.hide()
	body.show()
	if category == REVIEW:
		_show_review()
		return
	var titles: Array[String] = game.discovery.of_category(category)
	body.text = "\n\n".join(PackedStringArray(titles)) if not titles.is_empty() else EMPTY
