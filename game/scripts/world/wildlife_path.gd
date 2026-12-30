class_name WildlifePath
extends RefCounted


static func loop_point(from: Vector3, heading: float, side: float, radius: float, height: float, t: float) -> Vector3:
	var u: float = clampf(t, 0.0, 1.0)
	if u <= 0.0 or u >= 1.0:
		return from
	var forward: Vector3 = Vector3(-sin(heading), 0.0, -cos(heading))
	var right: Vector3 = Vector3(cos(heading), 0.0, -sin(heading))
	var s: float = -1.0 if side < 0.0 else 1.0
	var angle: float = u * TAU
	var offset: Vector3 = right * (s * radius * (1.0 - cos(angle))) + forward * (radius * sin(angle))
	var rise: float = smoothstep(0.0, 0.3, u)
	var fall: float = 1.0 - smoothstep(0.7, 1.0, u)
	var altitude: float = height * rise * fall
	return Vector3(from.x + offset.x, from.y + altitude, from.z + offset.z)


static func hop_point(from: Vector3, to: Vector3, height: float, t: float) -> Vector3:
	var u: float = clampf(t, 0.0, 1.0)
	var arc: float = height * 4.0 * u * (1.0 - u)
	return from.lerp(to, u) + Vector3(0.0, arc, 0.0)


static func pace(t: float) -> float:
	var u: float = clampf(t, 0.0, 1.0)
	var rise: float = smoothstep(0.0, 0.12, u)
	var fall: float = 1.0 - smoothstep(0.88, 1.0, u)
	return lerpf(0.35, 1.0, rise * fall)
