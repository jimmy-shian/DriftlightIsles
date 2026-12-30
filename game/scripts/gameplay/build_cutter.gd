class_name BuildCutter
extends Node3D

signal changed

const TILTS: Array[float] = [0.0, 45.0, 90.0]

var build: BuildSystem
var entry: Dictionary = {}
var yaw: int = 0
var tilt: int = 0
var amount: int = 4

var _view := MeshInstance3D.new()
var _planned: Array = []


func _ready() -> void:
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_view)
	hide()


func active() -> bool:
	return not entry.is_empty()


func start(target: Dictionary) -> bool:
	if target.is_empty() or limit(target) < 1:
		return false
	entry = target
	yaw = 0
	tilt = 0
	amount = clampi(limit(target) / 2, 1, limit(target))
	_refresh()
	return true


func stop() -> void:
	if entry.is_empty():
		return
	entry = {}
	_planned = []
	hide()
	changed.emit()


func turn() -> void:
	yaw = (yaw + 1) % 8
	_refresh()


func lean() -> void:
	tilt = (tilt + 1) % TILTS.size()
	_refresh()


func step(way: int) -> void:
	if active():
		amount = wrapi(amount + way, 1, limit(entry) + 1)
		_refresh()


func plan() -> Array:
	return _planned.duplicate(true)


static func limit(target: Dictionary) -> int:
	var cuts: Variant = (target["extra"] as Dictionary).get("cut", [])
	if not cuts is Array or cuts.size() >= BuildCut.LIMIT:
		return 0
	return BuildCut.shares(target["id"], cuts) - 1


func normal() -> Vector3:
	var rise: float = deg_to_rad(TILTS[tilt])
	return (Vector3.RIGHT.rotated(Vector3.UP, yaw * PI * 0.25) * cos(rise) + Vector3.UP * sin(rise)).normalized()


func _refresh() -> void:
	if not active():
		return
	var cuts: Array = (entry["extra"] as Dictionary).get("cut", [])
	_planned = BuildCut.solve(entry["id"], cuts, normal(), amount)
	visible = not _planned.is_empty()
	if visible:
		var list: Array[Plane] = BuildCut.planes(cuts)
		list.append(-BuildCut.planes(_planned)[-1])
		_view.mesh = BuildCut.carve(BuildRaw.mesh(BuildCatalog.PIECES[entry["id"]]["raw"]), list)
		_view.material_override = build.cut_material()
		var pose: Transform3D = (entry["node"] as Node3D).transform
		transform = pose.translated_local(Vector3.UP * 0.01)
	changed.emit()
