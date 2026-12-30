class_name PoseFlight
extends RefCounted


static func hover(rig: TravelerRig, travel: float) -> void:
	var drift: float = clampf(travel, 0.0, 1.0)
	var phase: float = rig._clock * 2.6
	var bob: float = sin(phase)
	var trail: float = sin(phase - 0.85)
	rig._lean(0.16 * drift)
	if rig.player.state == Player.State.CLOSED_MOVE:
		rig._move("root", 0.0, 0.024 * bob, 0.0)
	rig._turn("chest", 0.018 * bob)
	rig._turn("head", -0.11 * drift - 0.012 * bob)
	rig._cape(0.34 + 0.05 * bob + 0.04 * drift, 0.0, 0.06 + 0.1 * drift, 0.025)
	rig._turn("cape_l", 0.0, 0.0, -0.25 * rig._side)
	rig._turn("cape_r", 0.0, 0.0, -0.25 * rig._side)
	rig._hem(0.14 * drift + 0.035 * trail, 0.065 + 0.02 * trail, 0.022)
	rig._move("foot_l", 0.008, 0.045 + 0.014 * trail, -0.025)
	rig._move("foot_r", -0.008, 0.045 - 0.014 * trail, -0.025)


static func open_hover(rig: TravelerRig) -> void:
	var phase: float = rig._clock * 2.4
	var lift: float = sin(phase)
	var follow: float = sin(phase - 0.7)
	var trail: float = sin(phase - 1.25)
	rig._lean(0.06)
	rig._move("hips", 0.0, 0.028 * lift, 0.0)
	rig._turn("head", -0.075 - 0.012 * follow)
	rig._turn("halo", -0.04)
	rig._cape(0.96 + 0.03 * lift, -0.08 + 0.04 * follow, 0.16 + 0.04 * follow, 0.055)
	rig._turn("cape_l", 0.0, 0.0, -0.32 * maxf(rig._side, 0.0))
	rig._turn("cape_r", 0.0, 0.0, -0.32 * minf(rig._side, 0.0))
	rig._move("cape_l", 0.0, -0.015 + 0.012 * follow, -0.02)
	rig._move("cape_r", 0.0, -0.015 + 0.012 * follow, -0.02)
	rig._turn("cape_tail", 0.055 * trail)
	rig._hem(0.06 + 0.02 * trail, 0.13 + 0.025 * follow, 0.025)
	rig._move("hem_l", -0.025, 0.035 + 0.012 * follow, 0.0)
	rig._move("hem_r", 0.025, 0.035 - 0.012 * follow, 0.0)
	rig._move("foot_l", 0.01, 0.042 - 0.015 * follow, -0.045)
	rig._move("foot_r", -0.01, 0.042 + 0.015 * follow, -0.045)


static func glide(rig: TravelerRig, thrust: float) -> void:
	var drive: float = smoothstep(0.0, 1.0, thrust)
	var speed: float = rig.player._flight_speed
	var drift: float = rig.player.drift_speed
	var flare: float = 0.0
	if rig.player._coasting and thrust <= 0.0:
		flare = 1.0 - smoothstep(drift, drift + 0.25 * rig.player.thrust_speed, speed)
	var pitch: float = lerpf(lerpf(0.50, 0.78, drive), 0.06, flare)
	var bank: float = -clampf(rig.player.visual.global_rotation.z, -0.5, 0.5) * 0.12 * (1.0 - flare)
	rig._lean(pitch)
	rig._turn("hips", 0.0, 0.0, bank)
	rig._turn("head", -0.74 * pitch, 0.0, -0.55 * bank)
	rig._turn("halo", -0.46 * pitch)
	var airflow: float = smoothstep(drift, rig.player.thrust_speed, speed)
	var phase: float = rig._clock * 2.4
	var follow: float = sin(phase - 0.7)
	var trail: float = sin(phase - 1.25)
	var spread: float = lerpf(lerpf(0.92, 0.58, drive), 0.96 + 0.03 * sin(phase), flare)
	var forward: float = lerpf(-0.10 * drive, -0.08 + 0.04 * follow, flare)
	var back: float = lerpf(lerpf(0.22, 0.34, drive), 0.16 + 0.04 * follow, flare)
	rig._cape(spread, forward, back, lerpf(0.055, 0.085, airflow))
	rig._turn("cape_tail", 0.065 * trail * flare)
	var hem_back: float = lerpf(lerpf(0.16, 0.24, drive), 0.11 + 0.035 * trail, flare)
	var hem_flare: float = lerpf(lerpf(0.24, 0.08, drive), 0.26 + 0.045 * follow, flare)
	rig._hem(hem_back, hem_flare, lerpf(0.045, 0.065, airflow))
	rig._move("hem_b", 0.0, lerpf(0.04, 0.06, drive), lerpf(0.04, 0.11, drive))
	rig._move("hem_l", lerpf(-0.04, 0.02, drive), lerpf(0.04, -0.01, drive), 0.0)
	rig._move("hem_r", lerpf(0.04, -0.02, drive), lerpf(0.04, -0.01, drive), 0.0)
	var inward: float = lerpf(0.045, 0.018, flare)
	var tuck: float = lerpf(lerpf(0.08, -0.08, drive), 0.04, flare)
	var reach: float = lerpf(0.04, -0.02, flare)
	rig._move("foot_l", inward, tuck, reach)
	rig._move("foot_r", -inward, tuck, reach)
