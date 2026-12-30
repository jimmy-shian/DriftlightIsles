class_name PoseAir
extends RefCounted


static func air(rig: TravelerRig, rise: float) -> void:
	var speed: float = clampf(rise, -1.0, 1.0) if is_finite(rise) else 0.0
	var up: float = smoothstep(0.25, 0.90, speed)
	var down: float = smoothstep(0.25, 0.90, -speed)
	var hang: float = 1.0 - up - down
	var push: float = smoothstep(0.55, 1.0, rig._stretch) if is_finite(rig._stretch) else 0.0
	var sway: float = sin(rig._clock * 4.8)
	var swing: float = 2.0 * down * hang * sway

	rig._lean(0.10 * hang + 0.035 * down, 0.78)
	rig._move("hips", 0.0, (0.04 - 0.09 * push * push) * up, 0.0)
	rig._move("chest", 0.0, 0.022 * up + 0.016 * hang, 0.0)
	rig._move("head", 0.0, 0.012 * up + 0.004 * hang + 0.006 * down, 0.0)
	rig._turn("head", -0.05 * up + 0.045 * hang + 0.08 * down)
	rig._move("halo", 0.0, 0.018 * up + 0.024 * hang + 0.085 * down + 0.008 * sway * hang, 0.0)
	rig._turn("halo", 0.03 * up - 0.06 * hang - 0.08 * down)

	rig._cape(-0.10 * up + 0.34 * hang + 0.78 * down, 0.0, 0.08 * hang + 0.24 * down, 0.05 * down)
	rig._hem(0.0, -0.09 * up + 0.12 * hang + 0.30 * down, 0.02 * hang + 0.04 * down)
	var lift_l: float = lerpf(0.055, -0.03, push) * up + 0.06 * hang + 0.012 * swing
	var lift_r: float = lerpf(0.025, -0.065, push) * up + 0.03 * hang - 0.012 * swing
	rig._move("foot_l", 0.015 * up, lift_l, 0.10 * up + 0.04 * hang + 0.032 * swing)
	rig._move("foot_r", -0.015 * up, lift_r, 0.03 * up - 0.075 * hang - 0.032 * swing)
	rig._turn("foot_l", 0.28 * up + 0.14 * hang - 0.035 * down + 0.055 * swing)
	rig._turn("foot_r", 0.18 * up - 0.10 * hang - 0.035 * down - 0.055 * swing)


static func landing_overlay(rig: TravelerRig) -> void:
	var squash: float = clampf(rig._squash, -1.0, 1.0)
	if squash == 0.0 or not is_finite(squash):
		return
	if rig.player != null and rig.player.state == Player.State.JUMP:
		return
	if squash > 0.0:
		squash *= 0.6 + 0.4 * squash
	var plant: float = maxf(squash, 0.0)
	var lag: float = clampf(squash - 0.035 * rig._squash_rate, -1.0, 1.0)
	rig._move("hips", 0.0, -0.105 * squash, 0.0)
	rig._move("chest", 0.0, -0.012 * squash, 0.0)
	rig._move("foot_l", -0.046 * plant, 0.0, 0.0)
	rig._move("foot_r", 0.046 * plant, 0.0, 0.0)
	rig._cape(0.32 * lag, 0.0, 0.10 * lag)
	rig._hem(0.0, 0.22 * lag)
	rig._move("head", 0.0, 0.008 * plant, 0.0)
	rig._turn("head", 0.08 * squash)
	rig._turn("halo", -0.08 * squash)
	rig._move("halo", 0.0, -0.010 * lag, 0.0)


static func takeoff_overlay(rig: TravelerRig) -> void:
	var stretch: float = clampf(rig._stretch, 0.0, 1.0)
	if stretch > 0.0 and rig.player != null and rig.player.is_flying():
		var lift: float = stretch * stretch
		rig._move("chest", 0.0, 0.063 * lift, 0.0)
		rig._move("halo", 0.0, 0.018 * lift, 0.0)
		rig._hem(0.0, -0.065 * lift)
	var burst: float = clampf(rig._burst, 0.0, 1.0)
	if burst > 0.0:
		var pulse: float = burst * cos(TAU * (1.0 - burst))
		rig._cape(0.38 * pulse, 0.0, 0.10 * pulse)
		rig._hem(0.0, 0.12 * pulse)
		rig._move("chest", 0.0, 0.028 * pulse, 0.0)
