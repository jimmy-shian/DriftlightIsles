extends SceneTree

const INDEX := SoftTheme.INDEX
const SHEET := Vector2i(1296, 1248)
const IMAGE_DIR := "res://assets/ui/sandstone/journal/"

var _failed: int = 0
var _images := {}
var _used := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var actions := {}
	for group: Array in INDEX.SECTIONS.values():
		for key: String in group:
			_check(not actions.has(key) and INDEX.REGIONS.has(key), key + " 須有獨立的圖集位置")
			actions[key] = true
	_check(INDEX.SECTIONS.size() == 5 and actions.size() == 111, "五組圖示數量異常")
	var sample := SoftTheme.button("")
	for key: String in actions:
		SoftTheme.symbol(sample, key, key)
		_check(sample.icon == SoftTheme.glyph(key), key + " 一般圖示不符")
		SoftTheme.press(sample, true)
		_check(sample.icon == SoftTheme.glyph(key, true), key + " 按下時圖示不符")
		SoftTheme.press(sample, false)
		_check(sample.icon == SoftTheme.glyph(key), key + " 放開後未還原")
	sample.free()
	for key: String in INDEX.REGIONS:
		var atlas := "actions" if actions.has(key) else "icons"
		_inspect(key, atlas, false)
		_inspect(key, atlas + "_on", true)
	_check(INDEX.REGIONS.size() - actions.size() == 101, "原圖集數量異常")
	if _failed == 0 and not OS.get_cmdline_user_args().is_empty():
		await _gallery(OS.get_cmdline_user_args()[0])
	_images.clear()
	await process_frame
	print("TEST_JOURNAL_ART ", "PASSED" if _failed == 0 else "FAILED", " glyphs=", INDEX.REGIONS.size(), " new=", actions.size(), " variants=", INDEX.REGIONS.size() * 2)
	quit(0 if _failed == 0 else 1)


func _inspect(key: String, atlas: String, dark: bool) -> void:
	var icon := SoftTheme.glyph(key, dark) as AtlasTexture
	var path := IMAGE_DIR + atlas + ".png"
	if icon == null or icon.atlas == null or icon.atlas.resource_path != path:
		_check(false, key + " 圖集讀取錯誤 " + path)
		return
	if not _images.has(path):
		# 無視窗模式不讀 GPU，直接檢查同一張來源圖的透明度。
		var source := Image.new()
		_check(source.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, path)
		_images[path] = source
		_used[path] = []
	var image: Image = _images[path]
	var area := Rect2i(icon.region)
	_check(Rect2i(Vector2i.ZERO, image.get_size()).encloses(area), key + " 超出圖集")
	for other: Rect2i in _used[path]:
		if other.intersects(area):
			_check(false, key + " 與其他圖示重疊")
	_used[path].append(area)
	_check(image.get_region(area).get_used_rect().has_area(), key + " 是空圖")


func _check(ok: bool, reason: String) -> void:
	if not ok:
		_failed += 1
		push_error(reason)


# GL 模式指定輸出路徑時，用實際按鈕產生接手用圖錄，不加入遊戲選單。
func _gallery(path: String) -> void:
	var view := SubViewport.new()
	view.size = SHEET
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var paper := Panel.new()
	paper.theme = SoftTheme.theme()
	paper.add_theme_stylebox_override("panel", SoftTheme.panel(true))
	paper.size = SHEET
	view.add_child(paper)
	_label(paper, "浮光群島　手帳圖示", Vector2(48, 27), 34)
	_label(paper, "墨綠底為選取狀態", Vector2(1056, 40), 21)
	var y := 104
	for group: String in INDEX.SECTIONS:
		var origin := y
		var keys: Array = INDEX.SECTIONS[group]
		var rows := ceili(keys.size() / 12.0)
		var cols := ceili(keys.size() / float(rows))
		var line := Control.new()
		line.position = Vector2(38, origin - 12)
		line.size = Vector2(SHEET.x - 76, 1)
		line.draw.connect(func() -> void: SoftTheme.rule(line, 0.0))
		paper.add_child(line)
		_label(paper, group, Vector2(45, y + rows * 46 - 36), 25)
		_label(paper, "%d 枚" % keys.size(), Vector2(45, y + rows * 46 + 4), 20)
		for i: int in keys.size():
			var row := floori(i / float(cols))
			var across := mini(cols, keys.size() - row * cols)
			var button := SoftTheme.button(keys[i], Vector2(82, 82))
			SoftTheme.symbol(button, keys[i])
			SoftTheme.mark(button, i % cols == 0)
			button.position = Vector2(207 + (i % cols) * (1040.0 - 82) / maxi(across - 1, 1), y + row * 92)
			paper.add_child(button)
		y += rows * 92 + 24
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	_check(view.get_texture().get_image().save_png(path) == OK, "圖錄輸出失敗")
	view.queue_free()
	await process_frame


func _label(parent: Control, text: String, at: Vector2, span: int) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	SoftTheme.heading(label, span)
	parent.add_child(label)
