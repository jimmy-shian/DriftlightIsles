class_name StoryPanel
extends MenuPanel

const PAGE_BODY: Vector2 = Vector2(1080.0, 452.0)
const PICTURE_SIZE: Vector2 = Vector2(560.0, 315.0)
const TEXT_SIZE: Vector2 = Vector2(492.0, 364.0)
const TEXT_FONT: int = 27
const LINE_GAP: int = 10
const TITLE_FONT: int = 34
const NOTE_FONT: int = 22
const TURN: Vector2 = Vector2(96.0, 96.0)
const ENTRY: Vector2 = Vector2(524.0, 96.0)
const TAB: Vector2 = Vector2(126.0, 96.0)
const CHANGE_ICON: int = 56
const SUMMARY_TAB: String = "summary"
const STOPS: String = "。！？」\n"

var current: String = ""
var island: String = "home"
var page: int = 0
var pages: Array[String] = []
var title: Label
var reader: HBoxContainer
var picture: TextureRect
var caption: Label
var body: Label
var counter: Label
var back_button: Button
var next_button: Button
var show_button: Button
var overview_button: Button
var overview: VBoxContainer
var tabs: Dictionary = {}
var entries: Array[Button] = []

var _places: Label
var _summary_scroll: ScrollContainer
var _summary: Label
var _changes: VBoxContainer
var _entry_scroll: ScrollContainer
var _grid: GridContainer
var _listed: Array[String] = []


func _build() -> void:
	title = _label(header, TITLE_FONT)
	SoftTheme.heading(title, TITLE_FONT)
	title.custom_minimum_size = Vector2(700.0, 76.0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.clip_text = true
	overview_button = button(header, "總覽", TURN)
	SoftTheme.symbol(overview_button, "overview")
	overview_button.pressed.connect(open_overview)
	_build_reader()
	_build_overview()
	game.stories.show_ended.connect(_on_show_ended.unbind(1))


func _on_show_ended() -> void:
	if visible and current != "":
		show_button.visible = game.stories.can_show(current)


func _build_reader() -> void:
	reader = HBoxContainer.new()
	reader.custom_minimum_size = PAGE_BODY
	reader.add_theme_constant_override("separation", 28)
	column.add_child(reader)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	reader.add_child(left)
	reader.draw.connect(func() -> void: SoftTheme.spine(reader, left.get_rect().end.x + 14.0))
	picture = illustration(null, PICTURE_SIZE)
	left.add_child(picture)
	caption = _label(left, NOTE_FONT)
	caption.add_theme_color_override("font_color", SoftTheme.PINE)
	caption.custom_minimum_size = Vector2(PICTURE_SIZE.x, 118.0)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	reader.add_child(right)
	body = _label(right, TEXT_FONT)
	body.custom_minimum_size = TEXT_SIZE
	body.add_theme_constant_override("line_spacing", LINE_GAP)
	body.language = "zh_TW"
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	right.add_child(row)
	back_button = button(row, "上一頁", TURN)
	SoftTheme.symbol(back_button, "prev")
	back_button.pressed.connect(turn.bind(-1))
	counter = _label(row, NOTE_FONT)
	counter.add_theme_color_override("font_color", SoftTheme.PINE)
	counter.custom_minimum_size = Vector2(94.0, TURN.y)
	counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next_button = button(row, "下一頁", TURN)
	SoftTheme.symbol(next_button, "next")
	next_button.pressed.connect(turn.bind(1))
	show_button = button(row, "看當時", TURN)
	SoftTheme.symbol(show_button, "play_story")
	show_button.draw.connect(func() -> void: SoftTheme.divider(show_button, -6.0))
	show_button.pressed.connect(_play)


func _build_overview() -> void:
	overview = VBoxContainer.new()
	overview.custom_minimum_size = PAGE_BODY
	overview.add_theme_constant_override("separation", 12)
	column.add_child(overview)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	overview.add_child(row)
	for id: String in StorySystem.ISLANDS:
		_tab(row, id, StorySystem.ISLANDS[id])
	_tab(row, SUMMARY_TAB, "群島的日子")
	_places = _label(overview, NOTE_FONT)
	_places.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_places.add_theme_color_override("font_color", SoftTheme.PINE)
	_entry_scroll = ScrollContainer.new()
	_entry_scroll.custom_minimum_size = Vector2(PAGE_BODY.x, 292.0)
	_entry_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overview.add_child(_entry_scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 10)
	_entry_scroll.add_child(_grid)
	var most: int = 0
	for id: String in StorySystem.ISLANDS:
		most = maxi(most, game.stories.of_island(id).size())
	for i: int in most:
		var entry: Button = button(_grid, "", ENTRY)
		entry.clip_text = true
		entry.draw.connect(_draw_lock_lines.bind(entry))
		entry.pressed.connect(_pick.bind(i))
		entries.append(entry)
	_summary_scroll = ScrollContainer.new()
	_summary_scroll.custom_minimum_size = Vector2(PAGE_BODY.x, 292.0)
	_summary_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	overview.add_child(_summary_scroll)
	var sheet := VBoxContainer.new()
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_theme_constant_override("separation", 26)
	_summary_scroll.add_child(sheet)
	_summary = _label(sheet, TEXT_FONT)
	_changes = VBoxContainer.new()
	_changes.add_theme_constant_override("separation", 10)
	sheet.add_child(_changes)
	_summary.add_theme_constant_override("line_spacing", LINE_GAP)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary.language = "zh_TW"
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _tab(row: HBoxContainer, id: String, text: String) -> void:
	var tab: Button = button(row, text, TAB)
	SoftTheme.symbol(tab, "archive" if id == SUMMARY_TAB else id)
	tab.pressed.connect(show_island.bind(id))
	tabs[id] = tab


func _label(parent: Node, size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label


func refresh() -> void:
	if current == "":
		show_island(island)


func open_story(id: String) -> bool:
	if not game.stories.stories.has(id):
		return false
	game.stories.mark_heard(id)
	current = id
	var row: Dictionary = game.stories.story(id)
	island = row["island"]
	title.text = row["title"]
	picture.texture = game.stories.picture(id)
	caption.text = _caption_of(row)
	pages = paginate(row["text"])
	page = 0
	_show_page()
	overview.hide()
	reader.show()
	overview_button.show()
	show()
	return true


func open_overview() -> void:
	current = ""
	picture.texture = null
	reader.hide()
	overview.show()
	overview_button.hide()
	show_island(island)
	show()


func open() -> void:
	open_overview()


func turn(step: int) -> void:
	page = clampi(page + step, 0, pages.size() - 1)
	_show_page()


func show_island(id: String) -> void:
	for key: String in tabs:
		SoftTheme.mark(tabs[key], key == id)
	_summary_scroll.visible = id == SUMMARY_TAB
	_entry_scroll.visible = id != SUMMARY_TAB
	if id == SUMMARY_TAB:
		title.text = game.stories.summary.get("title", "群島的日子")
		_places.text = game.stories.summary.get("theme", "目前無法讀取故事摘要，已聽過的紀錄會保留。")
		var parts: PackedStringArray = []
		for part: Dictionary in game.stories.summary_parts():
			parts.append(str(part["title"]) + "\n" + str(part["text"]))
		_summary.text = "\n\n".join(parts)
		_list_changes()
		return
	island = id
	title.text = "故事石　%d／%d" % [game.stories.heard_count(), game.stories.order.size()]
	var known: Array[String] = game.stories.landmarks(id)
	_listed = game.stories.of_island(id)
	_places.text = "%s　%d／%d　　地標：%s" % [StorySystem.ISLANDS[id], game.stories.heard_count(id), _listed.size(), "、".join(PackedStringArray(known))]
	for i: int in entries.size():
		entries[i].visible = i < _listed.size()
		if i < _listed.size():
			var heard: bool = game.stories.heard(_listed[i])
			entries[i].text = str(game.stories.story(_listed[i])["title"]) if heard else ""
			if heard:
				SoftTheme.captioned(entries[i], "story", 48)
				SoftTheme.describe(entries[i], entries[i].text)
			else:
				SoftTheme.symbol(entries[i], "lock_story", StorySystem.UNKNOWN)
				SoftTheme.dress(entries[i], "bare")
				entries[i].add_theme_color_override(&"icon_disabled_color", Color("e9e1d5"))
			entries[i].disabled = not heard
	_entry_scroll.scroll_vertical = 0


func _draw_lock_lines(entry: Button) -> void:
	if not entry.disabled:
		return
	var center := entry.size * 0.5
	var span := center.x - 108.0
	for x: float in [54.0, center.x + 54.0]:
		for i: int in maxi(0, floori(span / 13.0)):
			var dot := Vector2(x + 6.5 + i * 13.0, center.y + sin(i * 1.6) * 0.65)
			entry.draw_circle(dot, 1.45 + 0.22 * cos(i), Color(SoftTheme.INK, 0.37), true, -1.0, true)


func _list_changes() -> void:
	for child: Node in _changes.get_children():
		_changes.remove_child(child)
		child.queue_free()
	for region: String in StorySystem.ISLANDS:
		var notes: Array[String] = game.stories.events.region_notes(region)
		var clues: Array[String] = game.stories.events.known_clues(region)
		if notes.is_empty() and clues.is_empty():
			continue
		var region_name := _label(_changes, TEXT_FONT)
		region_name.text = StorySystem.ISLANDS[region] + "的現在"
		SoftTheme.table_heading(region_name)
		for line: String in notes:
			_change("story_event", line)
		for line: String in clues:
			_change("story_clue", line)


func _change(icon_name: String, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_changes.add_child(row)
	row.add_child(SoftTheme.stamp(icon_name, CHANGE_ICON))
	var words: Label = _label(row, TEXT_FONT)
	words.text = line
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


static func paginate(text: String) -> Array[String]:
	var made: Array[String] = []
	var held: String = ""
	for piece: String in _pieces(text):
		if held != "" and _tall(held + piece) > TEXT_SIZE.y:
			made.append(held)
			held = ""
		held += piece
	if held != "":
		made.append(held)
	return made


static func _pieces(text: String) -> Array[String]:
	var made: Array[String] = []
	var start: int = 0
	for i: int in text.length():
		var last: bool = i == text.length() - 1
		if last or (text[i] in STOPS and not text[i + 1] in STOPS):
			made.append(text.substr(start, i + 1 - start))
			start = i + 1
	return made


static func _tall(text: String) -> float:
	var shaped := TextParagraph.new()
	shaped.width = TEXT_SIZE.x
	shaped.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	shaped.add_string(text.strip_edges(false, true), SoftTheme.FONT, TEXT_FONT, "zh_TW")
	return shaped.get_size().y + LINE_GAP * maxi(shaped.get_line_count() - 1, 0)


func _show_page() -> void:
	if pages.is_empty():
		body.text = ""
		counter.text = "0／0"
		back_button.visible = false
		next_button.visible = false
		show_button.visible = false
		return
	body.text = pages[page].strip_edges(false, true)
	counter.text = "%d／%d" % [page + 1, pages.size()]
	var several: bool = pages.size() > 1
	back_button.visible = several
	next_button.visible = several
	back_button.disabled = page == 0
	next_button.disabled = page == pages.size() - 1
	show_button.visible = game.stories.can_show(current)


func _caption_of(row: Dictionary) -> String:
	var lines: PackedStringArray = []
	var where: PackedStringArray = [StorySystem.ISLANDS[row["island"]]]
	for key: String in ["landmark", "culture", "kind"]:
		if row[key] != "" and not row[key] in where:
			where.append(row[key])
	lines.append("・".join(where))
	if row["quote"] != "":
		lines.append("%s：「%s」" % [row["character"], row["quote"]])
	lines.append(row["note"])
	return "\n".join(lines)


func _pick(index: int) -> void:
	if index < _listed.size() and game.stories.heard(_listed[index]):
		open_story(_listed[index])


func _play() -> void:
	var id: String = current
	close()
	game.stories.play_show(id)
