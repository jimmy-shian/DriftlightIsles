class_name LifePanel
extends MenuPanel

const WIDE: Vector2 = Vector2(300.0, 96.0)
const LONG: Vector2 = Vector2(456.0, 96.0)
const FRIENDS_ART := preload("res://assets/stories/v02_l16.webp")
const FISH_ART := preload("res://assets/stories/v02_l10.webp")
const STATES: Dictionary = {"home": "在家", "follow": "跟著你", "stay": "在原地等", "stored": "安全收納", "ride": "載著你"}

const SETTLE_SECONDS: float = 0.35

var life: LifeSystem
var target: Dictionary = {}
var page: String = "friends"
var tabs: Dictionary = {}
var actions: Dictionary = {}
var field: LineEdit
var title: Label
var note: Label

var _grid: GridContainer
var _nature: VBoxContainer
var _tag: HBoxContainer
var _empty: TextureRect
var _place: Label
var _pool: Array[Button] = []
var _used: int = 0
var _fish: Dictionary = {}
var _settling: float = 0.0


func _build() -> void:
	for entry: Array in [["friends", "夥伴", "animal"], ["fish", "替小魚取名", "fish_species"], ["garden", "種植", "life_plant"], ["nature", "島上的生態", "life_breed"]]:
		var tab: Button = button(header, entry[1], Vector2(96.0, 96.0))
		SoftTheme.symbol(tab, entry[2])
		tab.pressed.connect(show_page.bind(entry[0]))
		tabs[entry[0]] = tab
	# 名字長度不同，標題排在分頁之後，避免換夥伴時分頁跟著移動。
	title = heading("夥伴")
	_place = Label.new()
	_place.add_theme_color_override("font_color", SoftTheme.PINE)
	header.add_child(_place)
	var scroll: ScrollContainer = scroll_area()
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 14)
	scroll.add_child(stack)
	_empty = illustration(FRIENDS_ART, Vector2(576.0, 324.0))
	stack.add_child(_empty)
	note = Label.new()
	note.add_theme_color_override("font_color", SoftTheme.PINE)
	note.add_theme_font_size_override("font_size", 26)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(note)
	_tag = HBoxContainer.new()
	_tag.add_theme_constant_override("separation", 12)
	_tag.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_child(_tag)
	SoftTheme.divide_columns(_tag)
	field = LineEdit.new()
	field.max_length = CompanionRoster.NAME_LIMIT
	field.custom_minimum_size = Vector2(372.0, 96.0)
	field.placeholder_text = "名字"
	field.add_theme_font_size_override("font_size", 26)
	field.text_submitted.connect(func(_text: String) -> void: confirm_name())
	_tag.add_child(field)
	for entry: Array in [
		["type", "輸入", _focus_name, "life_write", 140.0],
		["other", "換一個", _suggest, "life_suggest", 170.0],
		["confirm", "就叫這個", confirm_name, "life_name", 206.0]
	]:
		var made: Button = button(_tag, entry[1], Vector2(entry[4], 96.0))
		SoftTheme.captioned(made, entry[3], 46)
		made.pressed.connect(entry[2])
		actions[entry[0]] = made
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	stack.add_child(_grid)
	SoftTheme.divide_columns(_grid)
	_nature = VBoxContainer.new()
	_nature.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_nature.add_theme_constant_override("separation", 14)
	stack.add_child(_nature)


func open() -> void:
	life = game.life
	target = {}
	page = "friends"
	super.open()


func open_near() -> void:
	_settling = 0.0
	life = game.life
	target = life.near.duplicate()
	page = "friends"
	life.greet()
	super.open()


func close() -> void:
	if field != null:
		field.release_focus()
	super.close()


func show_page(next: String) -> void:
	page = next
	target = {}
	_fish = {}
	refresh()


func pick(id: String) -> void:
	page = "friends"
	target = {"id": id}
	_fish = {}
	refresh()


func refresh() -> void:
	if life == null:
		life = game.life
	for id: String in tabs:
		SoftTheme.mark(tabs[id], id == page)
	_used = 0
	_grid.columns = 3
	title.add_theme_font_size_override("font_size", 30)
	_tag.hide()
	_place.hide()
	_nature.hide()
	note.text = ""
	match page:
		"friends":
			_friends()
		"fish":
			_fishes()
		"garden":
			_garden()
		"nature":
			_nature_page()
	for i: int in range(_used, _pool.size()):
		_pool[i].hide()
	_grid.visible = _used > 0
	_empty.visible = _used == 0 and not _tag.visible and not _nature.visible
	_empty.texture = FISH_ART if page == "fish" else FRIENDS_ART
	note.visible = note.text != ""


func act(caption: String, call: Callable, icon: String, size: Vector2 = WIDE) -> Button:
	var made: Button
	if _used < _pool.size():
		made = _pool[_used]
	else:
		made = button(_grid, caption, size)
		made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		made.pressed.connect(_run.bind(made))
		_pool.append(made)
	_used += 1
	made.custom_minimum_size = size
	made.text = caption
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT if size == LONG else HORIZONTAL_ALIGNMENT_CENTER
	SoftTheme.captioned(made, "life_" + icon, 68 if size == LONG else 56)
	SoftTheme.describe(made, caption.replace("\n", "，"))
	made.set_meta(&"act", call)
	made.show()
	return made


func _process(delta: float) -> void:
	_settling = maxf(_settling - delta, 0.0)


func _run(made: Button) -> void:
	if _settling > 0.0:
		return
	var was: Array[String] = _captions()
	var call: Callable = made.get_meta(&"act")
	if call.is_valid():
		call.call()
	if visible and _captions() != was:
		_settling = SETTLE_SECONDS


func _captions() -> Array[String]:
	var found: Array[String] = []
	for i: int in _used:
		found.append(_pool[i].text)
	return found


func _friends() -> void:
	if target.has("id") and life.roster.has(target["id"]):
		_friend(target["id"])
		return
	if target.has("animal"):
		var animal: Wildlife.Animal = target["animal"]
		title.text = SpeciesBook.label(animal.kind)
		note.text = "取了名字，牠就會一直都在。"
		act("摸摸", _pet.bind(false), "pet")
		act("打招呼", _pet.bind(true), "greet")
		_show_tag("")
		return
	title.text = "夥伴"
	if life.roster.size() == 0:
		note.text = "走近動物，替牠取個名字吧。"
		return
	_grid.columns = 2
	for id: String in life.roster.ids():
		var row: Dictionary = life.roster.row(id)
		var caption := "%s\n%s・%s" % [row["name"], SpeciesBook.label(row["species"]), STATES[row["place"]]]
		act(caption, pick.bind(id), row["species"], LONG)


func _friend(id: String) -> void:
	var row: Dictionary = life.roster.row(id)
	var place: String = row["place"]
	title.text = row["name"]
	title.add_theme_font_size_override("font_size", mini(30, 270 / maxi(title.text.length(), 1)))
	_place.text = STATES[place]
	_place.show()
	var here: bool = life.companions.position_of(id).distance_to(game.player.global_position) < Companions.RIDE_REACH
	if here and place != "ride":
		act("摸摸", _pet.bind(false), "pet")
		act("打招呼", _pet.bind(true), "greet")
	if place == "ride":
		act("下來", _dismount, "dismount")
	else:
		if place != "follow":
			act("叫牠過來", _order.bind("follow"), "follow")
		if place == "follow":
			act("留在這裡", _order.bind("stay"), "stay")
		if place != "home":
			act("回家", _order.bind("home"), "home")
		if place != "stored":
			act("安全收納", _order.bind("stored"), "store")
		if here and not SpeciesBook.is_fish(row["species"]):
			act("把這裡當家", _settle, "settle")
		if here and SpeciesBook.can_ride(row["species"]):
			act("騎乘", _mount, "ride")
	for form: String in SpeciesBook.forms(row["species"]):
		var about: Dictionary = SpeciesBook.FORMS[form]
		if form not in row["forms"]:
			note.text = "也許還有別的樣子。%s。" % about["hint"]
		elif row["form"] == form:
			act("回到平常", _wear.bind(""), "normal")
			act(about["act"], _power, form)
		else:
			act("換成" + about["label"], _wear.bind(form), "form")
	_show_tag(row["name"])


func _fishes() -> void:
	title.text = "替小魚取名"
	if not _fish.is_empty():
		note.text = SpeciesBook.label(_fish["species"])
		_show_tag("")
		return
	_grid.columns = 2
	for species: String in SpeciesBook.FISH:
		for pond: bool in [false, true]:
			var count: int = game.fishing.home_count(species) if pond else int(game.fishing.bag.get(species, 0))
			if count > 0:
				var caption := "%s ×%d\n%s" % [SpeciesBook.label(species), count, "家園池塘" if pond else "水族袋"]
				act(caption, _choose_fish.bind(species, pond), species, LONG)
	if _used == 0:
		note.text = "水族袋和家園池塘裡還沒有小魚。"


func _garden() -> void:
	title.text = "種植"
	note.text = "在面前種下一株，用掉一份花草。袋子裡還有 %d 份，已種 %d 株。" % [game.inventory.count("flower"), life.garden.count()]
	for kind: String in Garden.PLANTS:
		act("種" + str(Garden.PLANTS[kind]["label"]), _plant.bind(kind), kind)
	act("取回身邊的植株", _unplant, "uproot")


func _nature_page() -> void:
	title.text = "島上的生態"
	for child: Node in _nature.get_children():
		_nature.remove_child(child)
		child.queue_free()
	if not life.last_news.is_empty():
		_line("life_offline", "你不在的時候\n" + "\n".join(PackedStringArray(life.last_news)))
	var totals: Dictionary = life.ecology.species_counts()
	var parts: PackedStringArray = []
	for species: String in SpeciesBook.LAND:
		if int(totals.get(species, 0)) > 0:
			parts.append("%s 約 %d 隻" % [SpeciesBook.label(species), int(totals[species])])
	var text: String = ""
	for i: int in parts.size():
		text += parts[i] + ("\n" if i % 2 == 1 else "　　")
	_line("life_breed", "各島現在的動物\n" + text.strip_edges())
	_nature.show()


func _line(icon: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	_nature.add_child(row)
	var mark := TextureRect.new()
	mark.texture = SoftTheme.glyph(icon)
	mark.custom_minimum_size = Vector2(84.0, 84.0)
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	var words := Label.new()
	words.text = text
	words.add_theme_font_size_override("font_size", 26)
	row.add_child(words)


func _show_tag(name: String) -> void:
	_tag.show()
	field.text = name if name != "" else life.suggest()


func _focus_name() -> void:
	field.grab_focus()
	field.select_all()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show(field.text, field.get_global_rect(), DisplayServer.KEYBOARD_TYPE_DEFAULT, CompanionRoster.NAME_LIMIT)


func _suggest() -> void:
	field.text = life.suggest()


func confirm_name() -> void:
	var name: String = CompanionRoster.clean_name(field.text)
	if name.is_empty():
		game.hud.toast("先想個名字")
		return
	field.release_focus()
	var id: String = ""
	if page == "fish" and not _fish.is_empty():
		id = life.name_fish(_fish["species"], name, _fish["pond"])
	elif target.has("id"):
		life.roster.rename(target["id"], name)
		life._keep()
		id = target["id"]
	elif target.has("animal"):
		id = life.name_wild(target["animal"], name)
	if id == "":
		game.hud.toast("牠走開了，再靠近一次")
		show_page(page)
		return
	pick(id)
	game.hud.toast("%s，請多指教" % name)


func _choose_fish(species: String, pond: bool) -> void:
	_fish = {"species": species, "pond": pond}
	refresh()


func _pet(wave: bool) -> void:
	_leave(life.pet(target, wave))


func _order(place: String) -> void:
	var problem: String = life.command(target["id"], place)
	if problem != "":
		_leave(problem)
		return
	refresh()


func _settle() -> void:
	_leave("記住了，這裡就是牠的家" if life.companions.settle_here(target["id"]) else "先讓牠在地上站穩")


func _mount() -> void:
	var problem: String = life.companions.ride_reason(target["id"])
	_leave(problem)
	if problem == "":
		life.companions.mount(target["id"])


func _dismount() -> void:
	_leave("")
	life.companions.dismount()


func _wear(form: String) -> void:
	life.roster.wear(target["id"], form)
	life._keep()
	refresh()


func _power() -> void:
	_leave(life.use_power(target["id"]))


func _plant(kind: String) -> void:
	var problem: String = life.plant(kind)
	if problem != "":
		_leave(problem)
		return
	refresh()


func _unplant() -> void:
	if life.unplant():
		refresh()
	else:
		_leave("身邊沒有你種的植株")


func _leave(text: String) -> void:
	close()
	if text != "":
		game.hud.toast(text)
