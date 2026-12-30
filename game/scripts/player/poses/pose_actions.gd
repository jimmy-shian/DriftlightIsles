class_name PoseActions
extends RefCounted


static func flutter(rig: TravelerRig, delta: float) -> void:
	var heading: float = rig.player.visual.global_rotation.y
	var turning: float = clampf(wrapf(heading - rig._heading, -PI, PI) / maxf(delta, 0.001), -6.0, 6.0)
	rig._heading = heading
	var wind: float = clampf(rig.player.velocity.length() / 10.0, 0.0, 1.0) - clampf(rig.player.velocity.y / 12.0, -0.5, 0.5)
	var remaining: float = clampf(delta, 0.0, 0.1)
	while remaining > 0.0:
		var step: float = minf(remaining, 1.0 / 30.0)
		rig._lift_rate += ((wind - rig._lift) * 55.0 - rig._lift_rate * 7.0) * step
		rig._lift += rig._lift_rate * step
		rig._side_rate += ((turning * 0.09 - rig._side) * 40.0 - rig._side_rate * 6.0) * step
		rig._side += rig._side_rate * step
		remaining -= step
	var gust: float = sin(rig._clock * 2.3) * 0.5 + sin(rig._clock * 3.7) * 0.5
	var lift: float = clampf(rig._lift, -0.3, 1.2)
	if rig.action in ["glide", "thrust"]:
		lift *= 0.38
	rig._turn("cape_b", lift * 0.5 + gust * (0.02 + lift * 0.06), 0.0, rig._side * 0.8)
	rig._turn("cape_tail", lift * 0.45 + sin(rig._clock * 11.0) * lift * 0.14, 0.0, rig._side)
	var spread: float = absf(lift) * 0.18 + gust * 0.03
	var drift: float = rig._side * 0.5
	for bone: String in ["cape_l", "cape_r"]:
		var direction: float = -1.0 if bone == "cape_l" else 1.0
		var offset: float = spread + direction * drift
		if rig.action == "open_hover" and rig._pose.has(bone):
			var rotation: Vector3 = rig._pose[bone][0]
			offset = maxf(offset, 1.04 - direction * rotation.z)
		rig._turn(bone, 0.0, 0.0, direction * offset)
	rig._turn("hem_b", lift * 0.12, 0.0, rig._side * 0.4)


static func work(rig: TravelerRig, t: float) -> void:
	var strike: float = DigSystem.stroke(t)
	var lift: float = sin(PI * clampf(t / 0.48, 0.0, 1.0))
	var stance: float = 1.0 - smoothstep(0.67, 1.0, t)
	var support: float = 1.0 - smoothstep(0.80, 1.0, t)
	var lean: float = strike * (0.26 if rig.action == "mine" else 0.4)
	var sweep: float = (-1.0 if rig.action == "fill" else 1.0) * (0.24 * lift - 0.2 * strike)
	rig._lean(lean - 0.08 * lift, 0.28)
	rig._move("hips", -0.035 * strike, -0.065 * strike, 0.0)
	rig._turn("chest", 0.05 * strike, sweep, 0.09 * lift)
	rig._turn("head", 0.26 * stance - lean * 0.3, -sweep * 0.75)
	rig._move("foot_l", -0.04 * support, 0.0, 0.055 * support)
	rig._move("foot_r", 0.04 * stance, 0.0, -0.055 * stance)
	rig._cape(0.22 * stance + 0.23 * lift, 0.34 * stance + 0.42 * strike, lean * 0.45)
	rig._hem(0.1 * strike, 0.11 * strike)
	rig._move("halo", 0.0, 0.022 * lift - 0.022 * strike, 0.0)


static func ride(rig: TravelerRig, travel: float) -> void:
	var lean: float = 0.14 + travel * 0.29
	var breath: float = sin(rig._clock * 2.6)
	rig._move("hips", 0.0, -0.13, -0.04)
	rig._turn("chest", lean + 0.02 * breath)
	rig._turn("head", -lean * 0.86, 0.04 * sin(rig._clock * 0.75))
	rig._move("foot_l", -0.17, -0.11, 0.385)
	rig._move("foot_r", 0.17, -0.11, 0.385)
	rig._turn("foot_l", -0.22, -0.17, -0.1)
	rig._turn("foot_r", -0.22, 0.17, 0.1)
	rig._cape(0.26 + travel * 0.18, 0.69, 0.12, 0.04)
	rig._hem(0.02, 0.28, 0.015)
	rig._move("hem_l", 0.0, 0.09, 0.0)
	rig._move("hem_r", 0.0, 0.09, 0.0)


static func climb(rig: TravelerRig, over: float) -> void:
	var reach: float = 1.0 - over
	var offset: Vector3 = rig._ledge - rig.player.global_position
	var remaining: float = Vector2(offset.x, offset.z).length()
	var brace: float = smoothstep(0.0, 0.6, remaining)
	var lead: float = smoothstep(0.17, 0.6, remaining)
	rig._move("hips", 0.0, -0.12 * over * brace, -0.06 * brace)
	rig._turn("chest", (0.18 + 0.46 * over) * brace, -0.09 * reach)
	rig._turn("head", (-0.48 + 0.16 * over) * brace)
	rig._cape(lerpf(0.06, 0.54 + reach * 0.82, brace), 1.12 * brace, 0.14 * brace)
	rig._move("cape_l", 0.0, 0.14 * reach, 0.06 * brace)
	rig._move("cape_r", 0.0, 0.1 * reach, 0.06 * brace)
	rig._move("foot_l", -0.045 * lead, (0.09 + reach * 0.24) * lead, minf(0.1, remaining))
	rig._move("foot_r", 0.035 * brace, 0.06 * brace, -0.16 * over * brace)
	rig._turn("foot_r", 0.38 * over * brace)
	rig._hem((0.06 + over * 0.15) * brace, lerpf(0.04, 0.18, brace))


static func play(rig: TravelerRig, kind: String) -> void:
	var sway: float = sin(rig._clock * 1.6) * (1.0 - rig._groove * 0.6)
	match kind:
		"stone_chime":
			_play_chime(rig, sway)
		"wind_flute":
			_play_flute(rig, sway)
		_:
			_play_lyre(rig, sway)


static func _tap_foot(rig: TravelerRig, amount: float) -> void:
	rig._move("foot_r", 0.0, amount * 0.045, amount * 0.02)


static func _play_lyre(rig: TravelerRig, sway: float) -> void:
	var sweep: float = sin(rig._pluck * PI)
	rig._move("hips", rig._rock * 0.030, -0.045 - rig._pluck * 0.012, 0.0)
	rig._turn("hips", 0.0, -0.16, sway * 0.02 - rig._rock * 0.075)
	rig._lean(0.07, 0.3)
	rig._turn("chest", 0.03, -0.10 + sway * 0.05, -0.04 + sway * 0.03 - rig._rock * 0.05)
	rig._turn("head", 0.12 + rig._pluck * 0.045, 0.10 + rig._rock * 0.10, -0.13 - sway * 0.05 - rig._rock * 0.10)
	rig._turn("cape_l", 0.0, 0.55, -0.30)
	rig._turn("cape_r", -0.08, -0.46 - sweep * 0.36, 0.54 + sweep * 0.24)
	rig._widen("cape_l", 0.45)
	rig._widen("cape_r", 0.46 + sweep * 0.24)
	rig._hem(0.0, 0.08 + absf(rig._rock) * 0.03)
	_tap_foot(rig, rig._pluck)


static func _play_chime(rig: TravelerRig, sway: float) -> void:
	var blow: float = rig._pluck * rig._pluck
	rig._move("hips", 0.02 + rig._rock * 0.018, -blow * 0.055, 0.0)
	rig._turn("hips", 0.0, 0.02 + blow * 0.10, -rig._rock * 0.05)
	rig._lean(0.03 + blow * 0.065, 0.3)
	rig._turn("chest", 0.0, 0.02 + blow * 0.12, sway * 0.02 - 0.03 - blow * 0.05)
	rig._turn("head", 0.06 + blow * 0.12 - rig._raise * 0.06, 0.12, sway * 0.05 - rig._rock * 0.08)
	rig._turn("cape_r", -0.14, -0.55 - blow * 0.32, 0.56 + blow * 0.26)
	rig._turn("cape_l", 0.0, 0.30 - blow * 0.25, -0.20 - blow * 0.20)
	rig._widen("cape_r", 0.65 + blow * 0.25)
	rig._widen("cape_l", 0.2)
	rig._hem(0.0, 0.05 + blow * 0.09)
	rig._move("halo", 0.0, blow * 0.02, 0.0)


static func _play_flute(rig: TravelerRig, sway: float) -> void:
	rig._move("hips", rig._rock * 0.045, rig._pluck * 0.030, 0.0)
	rig._turn("hips", 0.0, sway * 0.05, -rig._rock * 0.10 + sway * 0.03)
	rig._lean(-0.05 - rig._pluck * 0.035, 0.3)
	rig._move("chest", 0.0, rig._pluck * 0.022, 0.0)
	rig._turn("chest", -rig._raise * 0.05, sway * 0.06, sway * 0.05 - rig._rock * 0.05)
	rig._turn("head", 0.03 - rig._raise * 0.10 + rig._pluck * 0.03, 0.10, 0.07 + sway * 0.05 - rig._rock * 0.06)
	rig._turn("cape_l", 0.0, 0.82, -0.55 - rig._pluck * 0.075)
	rig._turn("cape_r", 0.0, -0.62, 0.84 + rig._pluck * 0.085)
	rig._widen("cape_l", 0.65)
	rig._widen("cape_r", 0.85)
	rig._turn("cape_b", 0.10 + rig._pluck * 0.12)
	rig._hem(0.0, 0.06 + rig._pluck * 0.05)
	rig._move("foot_l", 0.0, rig._pluck * 0.02, 0.0)
	rig._move("foot_r", 0.0, rig._pluck * 0.02, 0.0)


static func fish(rig: TravelerRig, pose: String) -> void:
	rig._hem(0.0, 0.04)
	if pose != "reel" and rig.has_meta(&"_reel_cycle"):
		rig.remove_meta(&"_reel_cycle")
	if pose != "caught" and rig.has_meta(&"_catch_start"):
		rig.remove_meta(&"_catch_start")
	match pose:
		"cast":
			rig._lean(-0.12, 0.3)
			rig._cape(0.95, 0.5)
			rig._turn("head", -0.1)
		"wait":
			rig._lean(0.04, 0.3)
			rig._move("chest", 0.0, sin(rig._clock * 1.8) * 0.008, 0.0)
			rig._cape(0.28, 0.7)
			rig._turn("head", 0.16 + sin(rig._clock * 0.6) * 0.03)
		"bite":
			rig._lean(0.18, 0.3)
			rig._cape(0.5 + sin(rig._clock * 22.0) * 0.08, 0.85)
			rig._turn("head", 0.22)
		"reel":
			var pull: float = 1.0 if rig._game.fishing.reeling else 0.0
			var elapsed: float = rig._game.fishing.phase_time()
			var cycle: Vector2 = rig.get_meta(&"_reel_cycle", Vector2.ZERO)
			var delta: float = maxf(0.0, elapsed - cycle.x)
			var phase: float = fposmod(cycle.y + delta * lerpf(3.0, 14.0, pull), TAU)
			rig.set_meta(&"_reel_cycle", Vector2(elapsed, phase))
			rig._lean(-0.14 * pull + 0.05, 0.3)
			rig._cape(0.45 + sin(phase) * 0.12, 0.8)
			rig._turn("head", 0.08)
			rig._move("foot_l", -0.04, 0.0, 0.08)
			rig._move("foot_r", 0.04, 0.0, -0.06)
		"caught":
			if not rig.has_meta(&"_catch_start"):
				rig.set_meta(&"_catch_start", rig._clock)
			var age: float = rig._clock - float(rig.get_meta(&"_catch_start"))
			var hop: float = clampf(age / 0.4, 0.0, 1.0)
			var settle: float = smoothstep(0.32, 0.65, age)
			rig._cape(lerpf(1.0, 0.24, settle))
			rig._move("root", 0.0, 0.28 * hop * (1.0 - hop), 0.0)
			rig._turn("head", lerpf(-0.18, -0.06, settle), 0.0, 0.08 * settle)


static func place_overlay(rig: TravelerRig) -> void:
	if rig.action == "ride" or rig.action == "climb":
		return
	if rig._place > 0.0:
		var reach: float = sin(PI * (1.0 - rig._place / 0.6))
		if rig._place > 0.3:
			reach = maxf(reach, rig.get_meta(&"_place_reach", 0.0))
		rig.set_meta(&"_place_reach", reach)
		rig._lean(0.28 * reach, 0.3)
		rig._cape(0.5 * reach, 0.9 * reach)
		rig._turn("head", 0.12 * reach)
	elif rig.has_meta(&"_place_reach"):
		rig.remove_meta(&"_place_reach")
	if rig.action == "hover":
		for bone: String in ["cape_l", "cape_r"]:
			var direction: float = -1.0 if bone == "cape_l" else 1.0
			var rotation: Vector3 = rig._pose[bone][0]
			var spread: float = direction * rotation.z
			rig._turn(bone, 0.0, 0.0, direction * (clampf(spread, 0.0, 0.90) - spread))
	if rig._place > 0.0 and rig.action not in ["open_hover", "glide", "thrust"]:
		rig.action = "place"
