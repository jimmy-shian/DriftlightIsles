class_name PopulationModel
extends RefCounted

const DAY: float = 86400.0
const MAX_SECONDS: float = 30.0 * DAY
const STEP_DAYS: float = 0.5
const MAX_STEPS: int = 64
const ADULT_SHARE: float = 0.6
const RENEWAL: float = 3.0
const PAIR: float = 1.999
const CROWD_RATE: float = 0.08
const CROWD_LIMIT: float = 1.5
const PREY_ENOUGH: float = 0.5
const PREY_PRESSURE: float = 0.04
const MOVE_RATE: float = 0.15
const MOVE_FROM: float = 0.6
const MOVE_LIMIT: float = 0.25
const COUNT_EDGE: float = 0.6
const MOST: float = 100000.0
const TINY: float = 0.000001
const AGES: Array[String] = ["young", "adult", "old"]


static func make_row(id: String, species: String, habitat: String, count: float, capacity: float, links: Array = [], water: bool = false, keeper: bool = false) -> Dictionary:
	var row: Dictionary = {
		"id": id, "species": species, "habitat": habitat,
		"young": 0.0, "adult": 0.0, "old": 0.0,
		"capacity": amount(capacity, 0.0), "links": links.duplicate(), "fed": 1.0,
		"water": water, "keeper": keeper, "seen": 0,
	}
	fill(row, count)
	return row


static func amount(value: Variant, fallback: float) -> float:
	if not (value is float or value is int):
		return fallback
	var number: float = float(value)
	if not is_finite(number) or number < 0.0:
		return fallback
	return minf(number, MOST)


static func total(row: Dictionary) -> float:
	return float(row["young"]) + float(row["adult"]) + float(row["old"])


static func isle_of(id: String) -> String:
	return id.get_slice(":", 0)


static func fill(row: Dictionary, count: float) -> void:
	var book: Dictionary = SpeciesBook.row(row["species"])
	var life: float = maxf(float(book.get("life_days", 30.0)), 1.0)
	var young: float = clampf(float(book.get("grow_days", 3.0)) / life, 0.0, 0.9)
	var safe: float = amount(count, 0.0)
	row["young"] = safe * young
	row["adult"] = safe * (1.0 - young) * ADULT_SHARE
	row["old"] = safe * (1.0 - young) * (1.0 - ADULT_SHARE)
	row["seen"] = roundi(safe)


static func settle(row: Dictionary) -> bool:
	var now: float = total(row)
	var seen: int = row["seen"]
	if absf(now - float(seen)) <= COUNT_EDGE:
		return false
	row["seen"] = roundi(now)
	return int(row["seen"]) != seen


static func take(row: Dictionary) -> bool:
	if total(row) < 1.0 - TINY:
		return false
	var left: float = 1.0
	for age: String in ["adult", "old", "young"]:
		var part: float = minf(float(row[age]), left)
		row[age] = float(row[age]) - part
		left -= part
	row["seen"] = maxi(int(row["seen"]) - 1, 0)
	settle(row)
	return true


static func give(row: Dictionary) -> void:
	row["adult"] = float(row["adult"]) + 1.0
	row["seen"] = int(row["seen"]) + 1
	settle(row)


static func advance(rows: Array[Dictionary], seconds: float, residents: Dictionary = {}) -> void:
	if not is_finite(seconds) or seconds <= 0.0 or rows.is_empty():
		return
	var days: float = minf(seconds, MAX_SECONDS) / DAY
	var steps: int = clampi(ceili(days / STEP_DAYS), 1, MAX_STEPS)
	var web: Array[Dictionary] = _web(rows, residents)
	for i: int in steps:
		_step(rows, web, days / float(steps))


static func _web(rows: Array[Dictionary], residents: Dictionary) -> Array[Dictionary]:
	var places: Dictionary = {}
	for i: int in rows.size():
		places[rows[i]["id"]] = i
	var web: Array[Dictionary] = []
	for i: int in rows.size():
		var row: Dictionary = rows[i]
		var book: Dictionary = SpeciesBook.row(row["species"])
		var food: Array = book.get("food", ["plant"])
		var grow: float = maxf(float(book.get("grow_days", 3.0)), 0.25)
		var span: float = maxf(float(book.get("life_days", 30.0)) - grow, 1.0)
		var grazers: Array[int] = []
		var prey: Array[int] = []
		for j: int in rows.size():
			var other: Dictionary = rows[j]
			if row["water"] or other["water"]:
				if i == j:
					grazers.append(j)
				continue
			if isle_of(row["id"]) != isle_of(other["id"]):
				continue
			if food.has(other["species"]) and i != j:
				prey.append(j)
			var other_food: Array = SpeciesBook.row(other["species"]).get("food", [])
			if row["habitat"] == other["habitat"] and other_food.has("plant"):
				grazers.append(j)
		var ways: Array[int] = []
		for link: Variant in row["links"]:
			var to: int = places.get(link, -1)
			if to >= 0 and to != i and rows[to]["species"] == row["species"] and not ways.has(to):
				ways.append(to)
		web.append({
			"residents": amount(residents.get(row["id"]), 0.0),
			"plant": food.has("plant"), "grazers": grazers, "prey": prey, "ways": ways,
			"grow": 1.0 / grow, "age": 1.0 / (span * ADULT_SHARE), "leave": 1.0 / (span * (1.0 - ADULT_SHARE)),
			"birth": maxf(float(book.get("birth", 0.0)), 0.0) + RENEWAL / (span * ADULT_SHARE),
		})
	return web


static func _step(rows: Array[Dictionary], web: Array[Dictionary], days: float) -> void:
	var size: int = rows.size()
	var totals: PackedFloat64Array = []
	var density: PackedFloat64Array = []
	var pressure: PackedFloat64Array = []
	var arrivals: PackedFloat64Array = []
	totals.resize(size)
	density.resize(size)
	pressure.resize(size)
	arrivals.resize(size * 3)
	for i: int in size:
		totals[i] = total(rows[i]) + float(web[i]["residents"])
	for i: int in size:
		var fed: float = 1.0
		if not rows[i]["keeper"]:
			var plant: bool = web[i]["plant"]
			var crowd: float = _fullness(rows, totals, web[i]["grazers"] if plant else web[i]["prey"])
			fed = clampf(1.25 - 0.25 * crowd, 0.5, 1.0) if plant else clampf(crowd / PREY_ENOUGH, 0.0, 1.0)
		rows[i]["fed"] = fed
		density[i] = 0.0 if totals[i] <= 0.0 and fed > 0.0 else totals[i] / maxf(float(rows[i]["capacity"]) * fed, TINY)
		if float(rows[i]["capacity"]) * fed <= TINY:
			density[i] = maxf(density[i], 1.0)
		for j: int in web[i]["prey"]:
			var room: float = maxf(float(rows[j]["capacity"]), 1.0)
			pressure[j] += PREY_PRESSURE * totals[i] * minf(totals[j] / room, 1.0) / room
	for i: int in size:
		if totals[i] <= 0.0:
			continue
		var row: Dictionary = rows[i]
		var rates: Dictionary = web[i]
		var young: float = row["young"]
		var adult: float = row["adult"]
		var old: float = row["old"]
		var keeper: bool = row["keeper"]
		if not keeper:
			var shares: PackedFloat64Array = []
			var leaving: float = 0.0
			for to: int in rates["ways"]:
				var share: float = maxf(density[i] - maxf(density[to], MOVE_FROM), 0.0)
				share = MOVE_RATE * minf(share, CROWD_LIMIT) * days
				shares.append(share)
				leaving += share
			var scale: float = minf(1.0, MOVE_LIMIT / leaving) if leaving > 0.0 else 0.0
			for k: int in shares.size():
				var to: int = rates["ways"][k]
				arrivals[to * 3] += young * shares[k] * scale
				arrivals[to * 3 + 1] += adult * shares[k] * scale
				arrivals[to * 3 + 2] += old * shares[k] * scale
			var stay: float = 1.0 - leaving * scale
			young *= stay
			adult *= stay
			old *= stay
		var born: float = 0.0
		if totals[i] >= PAIR:
			born = (adult + float(rates["residents"])) * float(rates["birth"]) * maxf(1.0 - density[i], 0.0) * days
			born = minf(born, maxf(float(row["capacity"]) - totals[i], 0.0))
		var grown: float = young * (1.0 - exp(-float(rates["grow"]) * days))
		young -= grown
		if keeper:
			adult += grown
		else:
			var aged: float = adult * (1.0 - exp(-float(rates["age"]) * days))
			adult += grown - aged
			old = old * exp(-float(rates["leave"]) * days) + aged
			var loss: float = CROWD_RATE * clampf(density[i] - 1.0, 0.0, CROWD_LIMIT) + pressure[i]
			var kept: float = exp(-loss * days)
			young *= kept
			adult *= kept
			old *= kept
		row["young"] = young + born
		row["adult"] = adult
		row["old"] = old
	for i: int in size:
		for k: int in 3:
			var next: float = float(rows[i][AGES[k]]) + arrivals[i * 3 + k]
			rows[i][AGES[k]] = next if next > 0.000000001 else 0.0


static func _fullness(rows: Array[Dictionary], totals: PackedFloat64Array, group: Array[int]) -> float:
	var held: float = 0.0
	var room: float = 0.0
	for j: int in group:
		held += totals[j]
		room += float(rows[j]["capacity"])
	return held / room if room > TINY else 0.0
