extends SceneTree

const DAY: float = 86400.0

var _failures: int = 0
var _heard: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	_test_rows()
	_test_take_give()
	_test_water()
	_test_named_parents()
	_test_capacity()
	_test_steps()
	_test_year()
	_test_food()
	_test_links()
	_test_import()
	_test_round_trip()
	_test_edges()
	_test_time()
	print("TEST_LIFE_ECOLOGY ", "PASSED" if _failures == 0 else "FAILED %d" % _failures)
	quit(mini(_failures, 1))


func _test_rows() -> void:
	var life := Ecology.new()
	var good: bool = life.rows().size() == Wildlife.HERDS.size()
	for i: int in Wildlife.HERDS.size():
		var row: Dictionary = life.rows()[i]
		var herd: Dictionary = Wildlife.HERDS[i]
		var book: Dictionary = SpeciesBook.row(herd["kind"])
		good = good and life.id_of_herd(i) == row["id"] and life.herd_of(row["id"]) == i
		good = good and life.count_of(row["id"]) == int(herd["count"])
		good = good and is_equal_approx(row["capacity"], float(herd["count"]) * float(book["room"]))
		good = good and (book["habitats"] as Array).has(row["habitat"])
		for link: String in row["links"]:
			good = good and (link.get_slice(":", 0) == str(row["id"]).get_slice(":", 0) or row["species"] == "crane")
	_check("rows follow herds", good)
	_check("ids", life.id_of_herd(1) == "home:sheep:1" and life.id_of_herd(-1) == "" and life.id_of_herd(99) == "" and life.herd_of("none") == -1)
	_check("crane crosses isles", life.rows()[life.herd_of("home:crane:0")]["links"] == ["wetland:crane:0"])
	life.free()


func _test_take_give() -> void:
	var life := Ecology.new()
	life.changed.connect(_hear)
	var id: String = "home:sheep:0"
	var start: float = _amount(life, id)
	_check("take", life.take(id) and life.count_of(id) == 4 and is_equal_approx(_amount(life, id), start - 1.0))
	_check("give", life.give(id) and life.count_of(id) == 5 and is_equal_approx(_amount(life, id), start))
	_check("changed twice", _heard == [[id, 4], [id, 5]], _heard)
	life.set_amount(id, 5.0)
	_check("no change no signal", _heard.size() == 2)
	var taken: int = 0
	while life.take(id):
		taken += 1
	_check("take all", taken == 5 and life.count_of(id) == 0 and not life.take("none"), taken)
	life.set_amount(id, 0.9)
	_check("less than one", not life.take(id) and is_equal_approx(_amount(life, id), 0.9))
	life.free()


func _test_water() -> void:
	var life := Ecology.new()
	life.add_water("pool:empty", "fish_0", 0.0, 10.0)
	life.add_water("pool:single", "fish_0", 1.0, 10.0)
	life.add_water("pool:keeper", "fish_1", 3.0, 8.0, [], true)
	life.add_water("pool:full", "fish_1", 12.0, 8.0, [], true)
	life.add_water("pool:river", "fish_2", 10.0, 12.0, ["pool:side"])
	life.add_water("pool:side", "fish_2", 0.0, 12.0)
	var steady: bool = true
	var last: float = 3.0
	for i: int in 365:
		life.advance(DAY)
		var now: float = _amount(life, "pool:keeper")
		steady = steady and now >= last - 0.000001 and now <= 8.000001
		last = now
	_check("empty stays empty", _amount(life, "pool:empty") == 0.0)
	_check("single never breeds", _amount(life, "pool:single") < 1.0, _amount(life, "pool:single"))
	_check("keeper only grows", steady and life.count_of("pool:keeper") == 8, last)
	_check("keeper above room stays", is_equal_approx(_amount(life, "pool:full"), 12.0))
	_check("linked water fills", life.count_of("pool:side") >= 2, _amount(life, "pool:side"))
	_check("bad water refused", not life.add_water("pool:x", "dragon", 2.0, 4.0) and not life.add_water("", "fish_0", 2.0, 4.0))
	life.free()


func _test_capacity() -> void:
	var ends: Array[float] = []
	for start: float in [2.0, 8.0, 30.0]:
		var life := Ecology.new()
		life.add_water("pool:a", "fish_0", start, 10.0)
		for i: int in 24:
			life.advance(30.0 * DAY)
		ends.append(_amount(life, "pool:a"))
		life.free()
	_check("converges under capacity", absf(ends[0] - ends[1]) < 0.1 and absf(ends[2] - ends[1]) < 0.1 and ends[1] > 6.0 and ends[1] <= 10.0, ends)


func _test_named_parents() -> void:
	var life := Ecology.new()
	var home: Dictionary = {"isle": "forest", "x": 30.0, "z": 4.0}
	var patch: String = life.home_patch("sheep", home)
	_check("依家園的島嶼和區域找適合物種的族群", patch == "home_isle:sheep:0" and life.home_patch("bear", home) == "")
	life.set_amount(patch, 0.0)
	life.advance(DAY * 30.0, {patch: 1})
	_check("孤單命名個體不憑空繁殖", life.count_of(patch) == 0)
	life.advance(DAY * 30.0, {patch: 2})
	var young: int = life.count_of(patch)
	_check("同地的命名親代可留下普通子代", young > 0 and young + 2 <= ceili(float(life.rows()[life.herd_of(patch)]["capacity"])), young)
	life.add_water("pool:full", "fish_1", 0.0, 2.0, [], true)
	life.advance(DAY * 30.0, {"pool:full": 2})
	_check("承載量需算入命名親代，額滿不繁殖", life.count_of("pool:full") == 0)
	life.free()


func _test_steps() -> void:
	for plan: Array in [[30, DAY, 0.001], [120, DAY / 4.0, 0.03], [720, DAY / 24.0, 0.05]]:
		var once := Ecology.new()
		var many := Ecology.new()
		for life: Ecology in [once, many]:
			life.set_amount("home:sheep:0", 2.0)
			life.set_amount("coldland:penguin:0", 14.0)
		once.advance(30.0 * DAY)
		for i: int in int(plan[0]):
			many.advance(float(plan[1]))
		var worst: float = 0.0
		for i: int in Wildlife.HERDS.size():
			var id: String = once.id_of_herd(i)
			worst = maxf(worst, absf(_amount(once, id) - _amount(many, id)) / maxf(_amount(once, id), 1.0))
		_check("30 days in %d parts" % plan[0], worst <= float(plan[2]), worst)
		once.free()
		many.free()


func _test_year() -> void:
	var life := Ecology.new()
	var twin := Ecology.new()
	var good: bool = true
	var turns: int = 0
	life.changed.connect(_hear)
	_heard.clear()
	for i: int in 365:
		life.advance(DAY)
		twin.advance(DAY)
		for row: Dictionary in life.rows():
			var now: float = PopulationModel.total(row)
			good = good and is_finite(now) and now >= 1.9 and now <= float(row["capacity"]) * 1.05
	turns = _heard.size()
	_check("year stays healthy", good, life.counts())
	_check("numbers do not flicker", turns <= Wildlife.HERDS.size() * 4, turns)
	_check("same input same output", life.export_state() == twin.export_state())
	life.free()
	twin.free()


func _test_food() -> void:
	var fine := Ecology.new()
	var bare := Ecology.new()
	bare.set_amount("coldland:penguin:0", 0.0)
	for i: int in 3:
		fine.advance(30.0 * DAY)
		bare.advance(30.0 * DAY)
	for id: String in ["coldland:bear:0", "coldland:fox:0"]:
		_check("hunters follow prey " + id, _amount(bare, id) < _amount(fine, id) * 0.3 and _amount(fine, id) >= 2.0, [_amount(bare, id), _amount(fine, id)])
	_check("lost prey stays lost", bare.count_of("coldland:penguin:0") == 0)
	var calm := Ecology.new()
	calm.set_amount("coldland:bear:0", 0.0)
	calm.set_amount("coldland:fox:0", 0.0)
	for i: int in 3:
		calm.advance(30.0 * DAY)
	var eased: float = _amount(calm, "coldland:penguin:0")
	var pressed: float = _amount(fine, "coldland:penguin:0")
	_check("prey feels light pressure", pressed < eased and pressed > eased * 0.7, [pressed, eased])
	fine.free()
	bare.free()
	calm.free()


func _test_links() -> void:
	var life := Ecology.new()
	life.set_amount("home:crane:0", 0.0)
	life.set_amount("home:sheep:1", 0.0)
	life.set_amount("windland:sheep:0", 0.0)
	var before: Dictionary = life.counts()
	for i: int in 6:
		life.advance(30.0 * DAY)
	_check("cranes return", life.count_of("home:crane:0") >= 2, _amount(life, "home:crane:0"))
	_check("sheep spread at home", life.count_of("home:sheep:1") >= 2, _amount(life, "home:sheep:1"))
	_check("sheep do not cross sky", _amount(life, "windland:sheep:0") == 0.0)
	var lines: Array[String] = life.summary(before)
	_check("summary", not lines.is_empty() and lines.size() <= 4 and life.summary(life.counts()).is_empty(), lines)
	life.free()


func _test_import() -> void:
	var life := Ecology.new()
	for bad: Variant in [null, 3, "x", [], {}, {"rows": 5}, {"rows": [null, 7, [], {}, {"id": 4}]}]:
		life.import_state(bad)
	life.import_state({"rows": [
		{"id": "home:sheep:0", "species": "sheep", "young": NAN, "adult": -4.0, "old": "many", "seen": INF},
		{"id": "home:deer:0", "adult": 1.0e300, "young": INF},
		{"id": "home:deer:1", "species": 9, "adult": 3.0},
	]})
	_check("bad values use start", life.count_of("home:sheep:0") == 5 and life.count_of("home:deer:1") == 2)
	life.advance(30.0 * DAY)
	var good: bool = true
	for row: Dictionary in life.rows():
		good = good and is_finite(PopulationModel.total(row)) and PopulationModel.total(row) >= 0.0
	_check("bad values stay finite", good)
	life.free()


func _test_round_trip() -> void:
	var life := Ecology.new()
	life.add_water("pool:a", "fish_0", 4.0, 9.0)
	life.take("home:sheep:0")
	life.advance(11.0 * DAY)
	var state: Dictionary = life.export_state()
	state["later"] = {"a": [1.0, "b"]}
	state["rows"][0]["mark"] = "keep"
	var strange: Dictionary = {"id": "moon:hare:0", "species": "hare", "adult": 3.0, "note": [2.0]}
	state["rows"].append(strange)
	state["rows"].remove_at(2)
	var other := Ecology.new()
	other.import_state(JSON.parse_string(JSON.stringify(state, "", true, true)))
	_check("missing row starts fresh", other.count_of("home:deer:0") == 3 and is_equal_approx(_amount(other, "home:deer:0"), 3.0))
	var early: Dictionary = other.export_state()
	_check("unknown kept", early["later"] == state["later"] and early["rows"][0]["mark"] == "keep" and early["rows"].has(strange))
	other.add_water("pool:a", "fish_0", 1.0, 9.0)
	var same: bool = true
	for row: Dictionary in life.rows():
		if row["id"] != "home:deer:0":
			same = same and absf(PopulationModel.total(row) - _amount(other, row["id"])) < 0.000001 and life.count_of(row["id"]) == other.count_of(row["id"])
	_check("amounts survive json and late water", same)
	var again: Array = other.export_state()["rows"]
	_check("no doubled rows", again.size() == Wildlife.HERDS.size() + 2, again.size())
	life.free()
	other.free()


func _test_edges() -> void:
	var life := Ecology.new()
	var before: Dictionary = life.export_state()
	for seconds: float in [0.0, -5.0, NAN, INF, -INF]:
		life.advance(seconds)
	_check("bad time ignored", life.export_state() == before)
	var far := Ecology.new()
	life.advance(30.0 * DAY)
	far.advance(4000.0 * DAY)
	_check("time capped", life.export_state() == far.export_state())
	var id: String = "home:sheep:0"
	var row: Dictionary = PopulationModel.make_row(id, "sheep", "grass", 4.0, 8.0)
	var turns: int = 0
	for i: int in 40:
		row["adult"] = float(row["adult"]) + 4.5 + (0.05 if i % 2 == 0 else -0.05) - PopulationModel.total(row)
		if PopulationModel.settle(row):
			turns += 1
	_check("half edge holds", turns <= 1, turns)
	life.free()
	far.free()


func _test_time() -> void:
	var life := Ecology.new()
	for i: int in 8:
		life.add_water("pool:%d" % i, "fish_%d" % (i % 4), 5.0, 10.0)
	var start: int = Time.get_ticks_usec()
	life.advance(30.0 * DAY)
	var spent: float = float(Time.get_ticks_usec() - start) / 1000.0
	_check("30 days cost ms", spent < 250.0, spent)
	life.free()


func _amount(life: Ecology, id: String) -> float:
	for row: Dictionary in life.rows():
		if row["id"] == id:
			return PopulationModel.total(row)
	return -1.0


func _hear(id: String, count: int) -> void:
	_heard.append([id, count])


func _check(label: String, passed: bool, detail: Variant = "") -> void:
	print("ok   " if passed else "FAIL ", label, " ", detail)
	if not passed:
		_failures += 1
