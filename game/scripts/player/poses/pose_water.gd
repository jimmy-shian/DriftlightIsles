class_name PoseWater
extends RefCounted


static func swim(rig: TravelerRig, speed: float, delta: float) -> void:
	var moving: float = smoothstep(0.5, 2.5, speed)
	var floating: float = 1.0 - moving
	rig._stride += delta * lerpf(2.1, 4.4, moving)
	var phase: float = rig._stride
	var stroke: float = sin(phase)
	var reach: float = cos(phase)
	var tide: float = rig._clock * 1.75
	var bob: float = 0.045 * sin(tide) * floating + 0.026 * reach * moving
	var lean: float = lerpf(-0.10 + 0.03 * cos(tide), 0.94 + 0.055 * reach, moving)
	var roll: float = 0.11 * stroke * moving
	rig._lean(lean, 0.91)
	rig._move("root", 0.0, bob, 0.0)
	rig._turn("chest", 0.0, 0.095 * stroke * moving, roll)
	rig._turn("head", -lean * 0.72 - 0.03, -0.07 * stroke * moving, -roll * 0.85)
	var after_bob: float = 0.045 * sin(tide - 0.65) * floating + 0.026 * cos(phase - 0.75) * moving
	rig._move("halo", 0.0, after_bob - bob, -0.02 * moving)

	var sway: float = -0.18 * stroke * moving - 0.22 * rig._side
	rig._cape(lerpf(0.24 + 0.035 * sin(tide), 0.36, moving), 0.04 * moving, 0.09, 0.045 * moving)
	rig._turn("cape_l", 0.0, 0.16 * reach * moving, sway)
	rig._turn("cape_r", 0.0, -0.16 * reach * moving, -sway)
	var rim: float = tide - 0.85
	var lift: float = 0.028 * floating + 0.022 * moving
	var ripple: float = 0.015 * floating
	rig._hem(0.06 * moving, lerpf(0.14 + 0.025 * sin(rim), 0.10, moving), 0.03 * moving)
	rig._move("hem_f", 0.0, lift + ripple * sin(rim), 0.015 * floating)
	rig._move("hem_b", 0.0, lift - ripple * sin(rim), -0.015 * floating)
	rig._move("hem_l", -0.012 * floating, lift + ripple * cos(rim), -0.035 * stroke * moving)
	rig._move("hem_r", 0.012 * floating, lift - ripple * cos(rim), 0.035 * stroke * moving)

	var kick: float = lerpf(0.05 * stroke, 0.18 * sin(phase * 2.0), moving)
	var toe: float = lerpf(0.14 * reach, 0.42 * sin(phase * 2.0 - 0.65), moving)
	var trail: float = lerpf(0.05, 0.10, moving)
	rig._move("foot_l", -0.02, -0.16 * moving + 0.025 * reach, trail + kick)
	rig._move("foot_r", 0.02, -0.16 * moving - 0.025 * reach, trail - kick)
	rig._turn("foot_l", -toe)
	rig._turn("foot_r", toe)


static func dive(rig: TravelerRig, delta: float) -> void:
	rig._stride += delta * 4.6
	var phase: float = rig._stride
	var moving: float = smoothstep(0.0, maxf(rig.player.dive_speed, 0.1), rig.player.velocity.length())
	var angle: float = atan2(-rig.player.velocity.y, maxf(rig.player.horizontal_speed(), 0.001))
	var descent: float = clampf(angle * (2.0 / PI), -0.5, 0.55) * moving
	var pitch: float = clampf(1.06 + 0.52 * descent, 0.72, 1.38)
	var amplitude: float = lerpf(0.1, 1.0, moving)
	var wave: float = sin(phase) * amplitude
	var follow: float = sin(phase - 0.85) * amplitude
	var kick: float = sin(phase - 1.65) * amplitude
	rig._lean(pitch + 0.075 * wave, 0.78)
	rig._turn("chest", 0.085 * wave)
	rig._turn("hips", -0.11 * follow)
	rig._turn("head", -lerpf(0.52, 0.40, moving) - 0.22 * descent - 0.09 * wave + 0.08 * follow)
	rig._move("halo", 0.0, 0.032 + 0.015 * follow, -0.035 + 0.025 * (kick - follow))
	rig._turn("halo", 0.06 * (kick - follow))
	rig._cape(0.30 + 0.12 * follow, 0.14 * cos(phase - 0.85) * amplitude, 0.14 + 0.08 * follow, 0.045)
	rig._turn("cape_l", 0.0, 0.0, -0.18 * rig._side)
	rig._turn("cape_r", 0.0, 0.0, -0.18 * rig._side)
	rig._turn("cape_tail", 0.12 * kick)
	rig._hem(0.10 * kick, 0.13 + 0.08 * kick, 0.035)
	var extension: float = -0.145 + 0.020 * cos(phase - 1.65) * amplitude
	var toe: float = -0.36 * sin(phase - 2.1) * amplitude
	rig._move("foot_l", 0.035, extension, 0.16 * kick)
	rig._move("foot_r", -0.035, extension, 0.16 * kick)
	rig._turn("foot_l", toe)
	rig._turn("foot_r", toe)


static func leap(rig: TravelerRig) -> void:
	var progress: float = clampf(1.0 - rig._leap / 0.8, 0.0, 1.0)
	var tuck: float = 1.0 - smoothstep(0.08, 0.47, progress)
	var open: float = smoothstep(0.45, 0.87, progress)
	var settle: float = smoothstep(0.64, 1.0, progress)
	var arc: float = sin(PI * progress) * (1.0 - settle)
	var drift: float = clampf(rig.player.horizontal_speed() / 5.0, 0.0, 1.0)
	var phase: float = rig._clock * 2.6
	var bob: float = sin(phase)
	var trail: float = sin(phase - 0.85)
	rig._lean(-0.31 * tuck + 0.55 * arc + 0.16 * drift * settle, lerpf(0.68, 0.6, settle))
	rig._move("root", 0.0, 0.024 * bob * settle, 0.0)
	rig._move("chest", 0.0, 0.05 * arc * (1.0 - tuck), 0.0)
	rig._turn("chest", 0.19 * tuck + 0.12 * arc + 0.018 * bob * settle)
	rig._turn("head", lerpf(lerpf(-0.32, 0.04, open), -0.11 * drift - 0.012 * bob, settle))
	rig._move("halo", 0.0, -0.03 * tuck + 0.035 * arc, -0.055 * arc)
	var spread: float = lerpf(0.24 + 0.68 * open, 0.34 + 0.05 * bob + 0.04 * drift, settle)
	rig._cape(spread, 0.31 * tuck, 0.19 * arc + (0.06 + 0.1 * drift) * settle, 0.025 * settle)
	rig._turn("cape_l", 0.0, 0.0, -0.25 * rig._side)
	rig._turn("cape_r", 0.0, 0.0, -0.25 * rig._side)
	var flare: float = lerpf(0.24 * open, 0.065 + 0.02 * trail, settle)
	rig._hem(0.14 * arc + (0.14 * drift + 0.035 * trail) * settle, flare, 0.022 * settle)
	var inward: float = 0.045 * tuck + 0.008 * settle
	var extension: float = lerpf(-0.16 + 0.08 * tuck, 0.045, settle)
	var reach: float = 0.12 * tuck - 0.04 * arc - 0.025 * settle
	rig._move("foot_l", inward, extension + 0.014 * trail * settle, reach)
	rig._move("foot_r", -inward, extension - 0.014 * trail * settle, reach)
	rig._turn("foot_l", 0.38 * tuck - 0.2 * arc)
	rig._turn("foot_r", 0.38 * tuck - 0.2 * arc)
