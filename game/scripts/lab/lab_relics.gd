class_name LabRelics
extends RefCounted

var slots: Dictionary = {}

var _world: LabWorld


func _init(world: LabWorld) -> void:
	_world = world


func register(origin: String, land: LabIsland, record: Dictionary) -> String:
	var first: String = origin + "#s0"
	record["kind"] = "relic"
	record["restore_origin"] = origin
	slots[origin] = {"island": land.id, "record": record.duplicate(), "s0": first, "s1": "", "parts": []}
	_world.put_prop(land, first, record, false)
	return first


func _site(origin: String) -> LabIsland:
	var slot: Dictionary = slots[origin]
	var at: Vector3 = slot["record"]["at"]
	for id: String in _world.family(slot["island"]):
		var land: LabIsland = _world.island(id)
		if land != null and _world.carries(land, at):
			return land
	return null


func _at_site(prop_id: String, land: LabIsland, at: Vector3) -> bool:
	return prop_id != "" and land.props.has(prop_id) and (land.props[prop_id]["at"] as Vector3).distance_to(at) < 0.5


func preview(origin: String) -> Dictionary:
	var slot: Dictionary = slots[origin]
	var land: LabIsland = _site(origin)
	if land == null:
		return {"action": "refuse", "text": "基座不在了，先修好地面"}
	var at: Vector3 = slot["record"]["at"]
	if _at_site(slot["s0"], land, at) or _at_site(slot["s1"], land, at):
		return {"action": "none", "text": "雕像還在原位"}
	if slot["s1"] == "":
		return {"action": "create", "text": "會補出一份雕像。你收著的原件不受影響"}
	if not (slot["parts"] as Array).is_empty():
		for piece: String in slot["parts"]:
			var where: String = _world.where_is(piece)
			if where != "" and _record(piece, where).get("group", "") != "":
				return {"action": "refuse", "text": "補本的碎件已經用在你的建築上，先取下再還原"}
		return {"action": "recall", "text": "會收回補本的 %d 個碎件，合回同一份雕像" % (slot["parts"] as Array).size(), "from": "parts"}
	var place: String = _world.where_is(slot["s1"])
	return {"action": "recall", "text": "會把先前補出的雕像從%s移回原位，不會多出第三份" % ("背包" if place == "bag" else "現在的位置"), "from": place}


func restore(origin: String) -> Dictionary:
	var plan: Dictionary = preview(origin)
	if plan["action"] == "none" or plan["action"] == "refuse":
		return plan
	var slot: Dictionary = slots[origin]
	var land: LabIsland = _site(origin)
	var record: Dictionary = (slot["record"] as Dictionary).duplicate()
	if plan["action"] == "create":
		slot["s1"] = origin + "#s1"
	else:
		for piece: String in slot["parts"]:
			drop(piece)
		slot["parts"] = []
		drop(slot["s1"])
	record["restore_lease"] = slot["s1"]
	land.add_prop(slot["s1"], record)
	return plan


func break_up(prop_id: String, count: int) -> Array[String]:
	var made: Array[String] = []
	var where: String = _world.where_is(prop_id)
	for origin: String in slots:
		var slot: Dictionary = slots[origin]
		if slot["s1"] != prop_id or where == "":
			continue
		var record: Dictionary = _record(prop_id, where).duplicate()
		drop(prop_id)
		record["size"] = (record["size"] as Vector3) / pow(count, 1.0 / 3.0)
		for i: int in count:
			var piece: String = "%s~%d" % [prop_id, i + 1]
			_world.bag[piece] = record.duplicate()
			made.append(piece)
		slot["parts"] = made.duplicate()
	return made


func _record(prop_id: String, where: String) -> Dictionary:
	if where == "bag":
		return _world.bag[prop_id]
	if where == "vault":
		return _world.vault[prop_id]
	return _world.island(where).props[prop_id]


func drop(prop_id: String) -> void:
	_world.bag.erase(prop_id)
	_world.vault.erase(prop_id)
	for id: String in _world.islands:
		if _world.island(id).props.has(prop_id):
			_world.island(id).remove_prop(prop_id)


func copies(origin: String) -> int:
	var total: int = 0
	for prop_id: String in [slots[origin]["s0"], slots[origin]["s1"]]:
		if prop_id != "" and _world.where_is(prop_id) != "":
			total += 1
	return total + (1 if not (slots[origin]["parts"] as Array).is_empty() else 0)


func export_state() -> Dictionary:
	var packed: Dictionary = {}
	for origin: String in slots:
		packed[origin] = (slots[origin] as Dictionary).duplicate(true)
		packed[origin]["record"] = LabIsland.pack_prop(slots[origin]["record"])
	return packed


func import_state(state: Dictionary) -> void:
	slots.clear()
	for origin: String in state:
		slots[origin] = (state[origin] as Dictionary).duplicate(true)
		slots[origin]["record"] = LabIsland.unpack_prop(state[origin]["record"])
