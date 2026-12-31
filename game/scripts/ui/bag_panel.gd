class_name BagPanel
extends MenuPanel

const HOMES_PER_LINE: int = 3
const TABS: Array[String] = ["plant", "stone", "wood", "mineral", "soil", "fish", "instrument"]

var current: String = "plant"
var tabs: Dictionary = {}
var body: Label
var hold_buttons: Dictionary = {}
var stock_buttons: Dictionary = {}
var convert_buttons: Dictionary = {}

var _instruments: HBoxContainer
var _stock: GridContainer
var _piles: GridContainer
var _convert: GridContainer
var _fish_table: GridContainer
var _counts: Array[Label] = []
var _empty: TextureRect


func _build() -> void:
	heading("背包")
	for category: String in TABS:
		var tab: Button = button(header, ItemCatalog.category_label(category), Vector2(96.0, 96.0))
		SoftTheme.symbol(tab, "fish_species" if category == "fish" else category)
		tab.pressed.connect(show_category.bind(category))
		tabs[category] = tab
	var scroll: ScrollContainer = scroll_area()
	var stack := VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override("separation", 12)
	scroll.add_child(stack)
	_empty = illustration(preload("res://assets/stories/d017_mu_ling_leaves.webp"), Vector2(576, 324))
	stack.add_child(_empty)
	_build_fish_table(stack)
	body = Label.new()
	body.add_theme_font_size_override("font_size", 26)
	body.add_theme_constant_override("line_spacing", 14)
	stack.add_child(body)
	_piles = GridContainer.new()
	_piles.columns = 2
	_piles.add_theme_constant_override("h_separation", 18)
	_piles.add_theme_constant_override("v_separation", 4)
	_piles.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stack.add_child(_piles)
	SoftTheme.divide_columns(_piles, 0.12)
	_instruments = HBoxContainer.new()
	_instruments.alignment = BoxContainer.ALIGNMENT_CENTER
	_instruments.add_theme_constant_override("separation", 28)
	stack.add_child(_instruments)
	SoftTheme.divide_columns(_instruments, 0.12)
	for kind: String in ItemCatalog.INSTRUMENTS:
		var made: Button = button(_instruments, ItemCatalog.label(kind), Vector2(252.0, 216.0))
		SoftTheme.symbol(made, ItemCatalog.ITEMS[kind]["icon"])
		made.add_theme_constant_override(&"icon_max_width", 114)
		var name_tag := Label.new()
		name_tag.text = ItemCatalog.label(kind)
		name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		made.add_child(name_tag)
		name_tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		name_tag.offset_top = -51
		name_tag.offset_bottom = -12
		name_tag.add_theme_font_size_override(&"font_size", 22)
		made.pressed.connect(toggle_hold.bind(kind))
		hold_buttons[kind] = made
	_stock = GridContainer.new()
	_stock.columns = 2
	_stock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_stock.add_theme_constant_override("h_separation", 14)
	_stock.add_theme_constant_override("v_separation", 12)
	stack.add_child(_stock)
	for entry: Dictionary in FishingSystem.SPECIES:
		var put: Button = button(_stock, "送回家園　" + str(entry["name"]), Vector2(408.0, 104.0))
		SoftTheme.symbol(put, "send_" + str(entry["id"]).trim_prefix("fish_"))
		put.pressed.connect(_put_in_pond.bind(entry["id"]))
		stock_buttons[entry["id"]] = put
	_stock.hide()
	_convert = GridContainer.new()
	_convert.columns = 2
	_convert.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_convert.add_theme_constant_override("h_separation", 18)
	_convert.add_theme_constant_override("v_separation", 8)
	stack.add_child(_convert)
	for source: String in ItemCatalog.CONVERT:
		var recipe: Array = ItemCatalog.CONVERT[source]
		var text := "%s ×1  →  %s ×%d" % [ItemCatalog.label(source), ItemCatalog.label(recipe[0]), recipe[1]]
		var turn: Button = button(_convert, text, Vector2(448.0, 96.0))
		SoftTheme.captioned(turn, ItemCatalog.icon_key(source), 64)
		turn.add_theme_constant_override("h_separation", 18)
		SoftTheme.dress(turn, "ribbon")
		SoftTheme.describe(turn, "轉換　" + turn.text)
		turn.pressed.connect(_turn_into.bind(source))
		convert_buttons[source] = turn
	_convert.hide()
	game.inventory.changed.connect(_on_changed)
	game.inventory.held_changed.connect(_on_held)


# 每疊保留來源與數量。兩欄對齊下方配方，換分頁及轉換後重用同一批列。
func _show_pile(index: int, kind: String, description: String) -> void:
	if index == _piles.get_child_count():
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = 448
		row.add_theme_constant_override("separation", 12)
		_piles.add_child(row)
		var icon := SoftTheme.stamp("bag", 36)
		row.draw.connect(func() -> void:
			SoftTheme.knob(row.get_canvas_item(), icon.get_rect().get_center(), 68.0, Color(SoftTheme.GOLD, 0.26)))
		row.sort_children.connect(row.queue_redraw)
		row.add_child(icon)
		var text := Label.new()
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_font_size_override("font_size", 23)
		text.add_theme_font_override("font", SoftTheme.bold())
		row.add_child(text)
	var pile := _piles.get_child(index) as HBoxContainer
	(pile.get_child(0) as TextureRect).texture = ItemCatalog.icon(kind)
	(pile.get_child(1) as Label).text = description
	pile.show()


# 一個魚種只佔一列，四種都放養時也留得下兩排按鈕。
func _build_fish_table(stack: VBoxContainer) -> void:
	_fish_table = GridContainer.new()
	_fish_table.columns = 3
	_fish_table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_fish_table.add_theme_constant_override(&"h_separation", 0)
	_fish_table.add_theme_constant_override(&"v_separation", 6)
	stack.add_child(_fish_table)
	for title: String in ["魚種", "水族袋", "家園池塘"]:
		var heading := Label.new()
		heading.text = title
		heading.custom_minimum_size.x = 276.0
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		SoftTheme.table_heading(heading)
		_fish_table.add_child(heading)
	for i: int in _fish_table.columns:
		var values := Label.new()
		values.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		values.add_theme_constant_override(&"line_spacing", 2)
		_fish_table.add_child(values)
		_counts.append(values)
	_fish_table.hide()


func refresh() -> void:
	show_category(current)


func show_category(category: String) -> void:
	current = category
	for id: String in tabs:
		SoftTheme.mark(tabs[id], id == category)
	_empty.hide()
	_piles.hide()
	_fish_table.hide()
	_stock.hide()
	_convert.hide()
	_instruments.visible = category == "instrument"
	body.visible = category != "instrument"
	if category == "instrument":
		var held: String = str(game.inventory.held().get("id", ""))
		for kind: String in hold_buttons:
			SoftTheme.mark(hold_buttons[kind], held == kind)
			SoftTheme.describe(hold_buttons[kind], ("收回" if held == kind else "拿出") + ItemCatalog.label(kind))
		return
	var used := 0
	if category == "fish":
		var names: PackedStringArray = []
		var bag: PackedStringArray = []
		var pond: PackedStringArray = []
		var carried := false
		for entry: Dictionary in FishingSystem.SPECIES:
			var amount: int = int(game.fishing.bag.get(entry["id"], 0))
			var settled: int = game.fishing.home_count(entry["id"])
			(stock_buttons[entry["id"]] as Button).visible = amount > 0
			carried = carried or amount > 0
			if amount > 0 or settled > 0:
				names.append(entry["name"])
				bag.append(str(amount) if amount > 0 else "—")
				pond.append(str(settled) if settled > 0 else "—")
		if not names.is_empty():
			_counts[0].text = "\n".join(names)
			_counts[1].text = "\n".join(bag)
			_counts[2].text = "\n".join(pond)
			_fish_table.show()
			_stock.visible = carried
			body.visible = false
			return
	else:
		for pile: Dictionary in game.inventory.stacks(category):
			var line: String = "%s　×%d" % [ItemCatalog.label(pile["kind"]), (pile["ids"] as Array).size()]
			var homes: PackedStringArray = []
			for origin: String in pile["origins"]:
				homes.append("%s%d" % [game.travel_points.title_of(origin), pile["origins"][origin]])
			if not homes.is_empty():
				line += "\n" if homes.size() > HOMES_PER_LINE else "　·　"
				for i: int in homes.size():
					line += homes[i] + ("" if i == homes.size() - 1 else ("、\n" if i % HOMES_PER_LINE == HOMES_PER_LINE - 1 else "、"))
			_show_pile(used, pile["kind"], line)
			used += 1
		for i: int in range(used, _piles.get_child_count()):
			(_piles.get_child(i) as Control).hide()
		_piles.visible = used > 0
		for source: String in convert_buttons:
			var ready: bool = ItemCatalog.category(source) == category and game.inventory.supply(source) > 0
			(convert_buttons[source] as Button).visible = ready
			_convert.visible = _convert.visible or ready
	_empty.visible = used == 0
	body.visible = used == 0
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = "袋子裡還沒有這一類東西"


func toggle_hold(kind: String) -> void:
	game.inventory.hold("" if str(game.inventory.held().get("id", "")) == kind else kind)


func _turn_into(source: String) -> void:
	if not game.inventory.convert(source).is_empty():
		game.sfx.play("place")
		game.request_save()


func _put_in_pond(id: String) -> void:
	if not game.stock_home(id) and int(game.fishing.bag.get(id, 0)) > 0:
		game.hud.toast("家園池塘找不到合適的水深，先留在水族袋吧")
	refresh()


func _on_held(_id: String) -> void:
	if visible:
		refresh()


func _on_changed() -> void:
	if visible:
		refresh()
