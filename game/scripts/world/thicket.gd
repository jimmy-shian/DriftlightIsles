class_name Thicket
extends RefCounted

const PATH: String = "res://assets/models/world_m1/thicket.json"
const CELL: float = 0.25
const HALF: int = 4096
const LOW: int = 1
const HIGH: int = 2
const BOTH: int = 3

static var _starts: PackedInt32Array = PackedInt32Array()
static var _ends: PackedInt32Array = PackedInt32Array()
static var _kinds: PackedByteArray = PackedByteArray()
static var _ready: bool = false


static func code(x: float, z: float) -> int:
	return (floori(z / CELL) + HALF) * HALF * 2 + floori(x / CELL) + HALF


static func bits(at: Vector3) -> int:
	if not _ready:
		_load()
	var key: int = code(at.x, at.z)
	var i: int = _starts.bsearch(key, false) - 1
	return _kinds[i] if i >= 0 and key <= _ends[i] else 0


static func along(from: Vector2, span: Vector2, aside: Vector2, mask: int) -> int:
	if not _ready:
		_load()
	var count: int = maxi(ceili(span.length() / 0.22), 2)
	var met: int = 0
	var last: int = -1
	var held: int = 0
	for side: int in [-1, 0, 1]:
		var start: Vector2 = from + aside * side
		for i: int in count + 1:
			var spot: Vector2 = start + span * (float(i) / count)
			var key: int = (floori(spot.y / CELL) + HALF) * HALF * 2 + floori(spot.x / CELL) + HALF
			if key != last:
				last = key
				var slot: int = _starts.bsearch(key, false) - 1
				held = _kinds[slot] if slot >= 0 and key <= _ends[slot] else 0
			if held & mask != 0:
				met += 1
	return met


static func _load() -> void:
	_ready = true
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if not data is Dictionary:
		push_error("missing thicket.json")
		return
	var count: int = int(data["runs"])
	var raw: PackedByteArray = Marshalls.base64_to_raw(data["data"]).decompress(count * 9, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != count * 9:
		push_error("broken thicket.json")
		return
	_starts = raw.slice(0, count * 4).to_int32_array()
	_ends = raw.slice(count * 4, count * 8).to_int32_array()
	_kinds = raw.slice(count * 8)
