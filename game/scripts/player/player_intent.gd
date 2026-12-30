class_name PlayerIntent
extends RefCounted

const TAKEOFF_HOLD_SEC: float = 0.55

var move := Vector2.ZERO
var climb := 0.0
var thrust := false
var look := Vector2.ZERO
var zoom := 0.0

var _jump := false
var _takeoff := false
var _toggle_wing := false
var _flap := false


func request_jump() -> void:
	_jump = true


func request_takeoff() -> void:
	_takeoff = true


func request_toggle_wing() -> void:
	_toggle_wing = true


func request_flap() -> void:
	_flap = true


func take_flap() -> bool:
	var value := _flap
	_flap = false
	return value


func take_jump() -> bool:
	var value := _jump
	_jump = false
	return value


func take_takeoff() -> bool:
	var value := _takeoff
	_takeoff = false
	return value


func take_toggle_wing() -> bool:
	var value := _toggle_wing
	_toggle_wing = false
	return value


func take_look() -> Vector2:
	var value := look
	look = Vector2.ZERO
	return value


func take_zoom() -> float:
	var value := zoom
	zoom = 0.0
	return value


func release_all() -> void:
	move = Vector2.ZERO
	climb = 0.0
	thrust = false
	look = Vector2.ZERO
	zoom = 0.0
	_jump = false
	_takeoff = false
	_toggle_wing = false
	_flap = false
