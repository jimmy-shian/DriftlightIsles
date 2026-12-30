class_name PoseLocomotion
extends RefCounted

const HEM_RADIUS: float = 0.619
const ANKLE_HEIGHT: float = 0.24
const SOLE_HALF_LENGTH: float = 0.025
const HEM_EDGES: Dictionary[String, Vector3] = {
	"hem_f": Vector3.FORWARD,
	"hem_b": Vector3.BACK,
	"hem_l": Vector3.LEFT,
	"hem_r": Vector3.RIGHT,
}


static func idle(rig: TravelerRig, carrying: bool) -> void:
	_breathe(rig, 1.0)
	rig._cape((0.15 if carrying else 0.055) + 0.018 * sin(rig._clock * 1.72), 0.45 if carrying else 0.0)


static func _breathe(rig: TravelerRig, weight: float) -> void:
	var time: float = rig._clock
	var breath: float = sin(time * 1.72)
	var drift: float = sin(time * 0.43) * cos(time * 0.19)
	rig._move("chest", 0.0, 0.009 * breath * weight, 0.0)
	rig._turn("head", 0.026 * sin(time * 0.73) * weight, 0.15 * drift * weight, 0.035 * sin(time * 0.57) * weight)
	rig._move("halo", 0.0, 0.012 * sin(time * 1.72 - 0.85) * weight, 0.0)
	rig._hem(0.0, (0.035 + 0.012 * sin(time * 1.72 - 0.45)) * weight)
	rig._move("hem_f", 0.0, (0.012 + 0.004 * breath) * weight, 0.0)


static func walk_run(rig: TravelerRig, run: float) -> void:
	var pace: float = clampf(run, 0.0, 1.0)
	var motion: float = smoothstep(0.2, maxf(0.21, rig.player.walk_speed * 0.5), rig.player.horizontal_speed())
	var phase: float = rig._stride
	var swing: float = sin(phase) * motion
	var support: float = cos(phase) * motion
	var rhythm: float = 2.0 * phase
	var pulse: float = cos(rhythm)
	var beat: float = lerpf(pulse, -pulse, pace) * motion
	var follow: float = cos(rhythm - 0.85) * lerpf(1.0, -1.0, pace) * motion
	var bounce: float = lerpf(0.019 * (1.0 + pulse), 0.058 * (1.0 - pulse), pace) * motion
	var lean: float = lerpf(0.065, 0.39, pace) * motion
	var roll: float = support * lerpf(0.055, 0.085, pace)
	var twist: float = swing * lerpf(0.105, 0.19, pace)
	_boot(rig, "foot_l", swing, support, pace)
	_boot(rig, "foot_r", -swing, -support, pace)
	rig._move("hips", support * lerpf(0.038, 0.022, pace), bounce, 0.045 * pace)
	rig._turn("hips", 0.0, twist, roll)
	rig._turn("chest", lean + 0.024 * pace * follow, -1.4 * twist, -1.25 * roll)
	rig._turn("head", -0.82 * lean - 0.015 * beat, 0.36 * twist, 0.2 * roll)
	rig._move("head", 0.0, -0.38 * bounce, 0.0)
	rig._move("halo", 0.0, maxf((follow - beat) * lerpf(0.009, 0.026, pace), -0.006), -0.022 * pace)
	rig._turn("halo", -0.04 * lean, 0.0, 0.02 * sin(phase - 0.6) * motion)
	var spread: float = lerpf(0.105, 0.38, pace) * motion + follow * lerpf(0.025, 0.075, pace)
	var trail: float = lerpf(0.11, 0.47, pace) * motion + follow * lerpf(0.045, 0.14, pace)
	var cape_turn: float = -sin(phase - 0.425) * lerpf(0.105, 0.19, pace) * motion
	if motion < 1.0:
		var carrying: bool = rig._game != null and rig._game.instruments.is_shown()
		_breathe(rig, 1.0 - motion)
		spread += ((0.15 if carrying else 0.055) + 0.018 * sin(rig._clock * 1.72)) * (1.0 - motion)
		if carrying:
			cape_turn += 0.45 * (1.0 - motion)
	rig._cape(spread, cape_turn, trail, 0.035 * pace)
	rig._hem(0.035 * motion + 0.12 * pace, 0.075 * motion + 0.14 * pace + 0.032 * follow)
	rig._move("hem_f", 0.0, 0.032 * motion + 0.045 * pace, 0.0)
	rig._move("hem_b", 0.0, 0.022 * pace, -0.032 * pace)
	var ripple: float = sin(phase - 0.55) * lerpf(0.015, 0.038, pace) * motion
	rig._move("hem_l", 0.0, 0.022 * motion + 0.025 * pace + ripple, 0.0)
	rig._move("hem_r", 0.0, 0.022 * motion + 0.025 * pace - ripple, 0.0)


static func _boot(rig: TravelerRig, bone: String, swing: float, forward: float, pace: float) -> void:
	var recovery: float = maxf(forward, 0.0) * smoothstep(0.0, 0.25, forward)
	var tuck: float = recovery * (1.0 - 0.6 * swing)
	var flight: float = 1.0 - smoothstep(0.0, 1.0 / 3.0, absf(forward))
	var lift: float = lerpf(0.095 * recovery, 0.18 * tuck + 0.045 * flight, pace)
	var reach: float = swing * lerpf(0.18, 0.33, pace) - 0.075 * pace * tuck
	var pitch: float = -swing * lerpf(0.12, 0.23, pace) * smoothstep(-1.0 / 3.0, 0.0, forward)
	pitch += 0.48 * pace * tuck
	var clearance: float = SOLE_HALF_LENGTH * absf(sin(pitch)) - ANKLE_HEIGHT * (1.0 - cos(pitch))
	rig._turn(bone, pitch)
	rig._move(bone, 0.0, lift + maxf(0.0, clearance), reach)


static func slope_clearance(rig: TravelerRig, slope: Vector3) -> void:
	if not slope.is_finite() or slope.y <= 0.0:
		return
	var uphill: Vector3 = Vector3(-slope.x, 0.0, -slope.z)
	var horizontal: float = uphill.length()
	if horizontal < 0.0001:
		return
	uphill /= horizontal
	var grade: float = minf(horizontal / slope.y, 1.5)
	var hover: float = clampf(0.38 * (1.0 / slope.y - 1.0), 0.0, 0.02)
	for bone: String in ["foot_l", "foot_r"]:
		var across: float = (rig._rest[bone] as Vector3).x
		rig._move(bone, 0.0, clampf(uphill.x * across * grade, -0.05, 0.24) - hover, 0.0)
	for bone: String in HEM_EDGES:
		var alignment: float = uphill.dot(HEM_EDGES[bone])
		var exposure: float = clampf(0.5 + alignment * 0.707107, 0.0, 1.0)
		var clearance: float = maxf(0.0, HEM_RADIUS * grade * exposure - 0.105)
		var inset: float = minf(0.32, maxf(0.0, clearance - 0.24) / grade)
		var shift: Vector3 = -uphill * inset
		rig._move(bone, shift.x, clearance - inset * grade, shift.z)
