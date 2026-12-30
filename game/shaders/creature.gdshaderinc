uniform vec3 pivots[16];
uniform float swing = 0.4;
uniform float graze = 1.0;
uniform float flap = 0.0;
uniform float waddle = 0.0;
uniform float tail_wag = 0.25;
uniform float drop = 0.0;
uniform float doze = 0.0;
uniform float stretch = 0.0;
uniform float dip = 0.0;
uniform float perch_leg = 0.0;
uniform float six = 0.0;
uniform float curl = 0.0;
uniform float hop = 0.0;

mat3 turn_x(float a) {
	float s = sin(a);
	float c = cos(a);
	return mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, s), vec3(0.0, -s, c));
}

mat3 turn_y(float a) {
	float s = sin(a);
	float c = cos(a);
	return mat3(vec3(c, 0.0, -s), vec3(0.0, 1.0, 0.0), vec3(s, 0.0, c));
}

mat3 turn_z(float a) {
	float s = sin(a);
	float c = cos(a);
	return mat3(vec3(c, s, 0.0), vec3(-s, c, 0.0), vec3(0.0, 0.0, 1.0));
}

float gait(float p) {
	float base = -cos(p * TAU);
	return mix(base, sin((p - 0.25) * TAU), 0.12);
}

float blink(float time, float seed) {
	float t = fract(time * 0.21 + seed * 0.37);
	return smoothstep(0.0, 0.014, t) * (1.0 - smoothstep(0.02, 0.036, t));
}

void pose(inout vec3 at, inout vec3 normal, vec2 rig, vec4 motion, float time, float seed) {
	int part = int(rig.x + 0.5);
	float weight = rig.y;
	float beat = motion.x;
	float walk = motion.y;
	float nod = max(motion.z, 0.0);
	float rest = clamp(-motion.z, 0.0, 1.0);
	float sleep = clamp(-motion.z - 1.0, 0.0, 1.0);
	bool leg = (part >= 2 && part <= 5) || part == 13 || part == 14;
	float hip = max(pivots[2].y, 0.1);
	float sag = sin(dip * nod) * (pivots[4].z - pivots[2].z);
	if (leg && hop > 0.0) {
		bool hind = part == 4 || part == 5;
		float jump = clamp(motion.y, 0.0, 1.0);
		float angle = hind ? -0.34 * jump : 0.22 * jump;
		vec3 rel = at - pivots[part];
		if (hind) {
			rel.x *= mix(1.0, 0.94, jump);
		}
		mat3 turn = turn_x(angle);
		at = pivots[part] + turn * rel;
		if (hind) {
			at.z += 0.055 * jump * weight;
		}
		at.y = max(at.y, 0.004);
		normal = turn * normal;
	} else if (leg && flap > 0.0) {
		float landing = smoothstep(0.68, 1.0, nod);
		float tuck = mix(-0.08 * nod, 1.35, landing) + sin(time * 1.4 + seed) * 0.03;
		mat3 turn = turn_x(tuck);
		at = pivots[part] + turn * (at - pivots[part]);
		normal = turn * normal;
	} else if (leg) {
		bool lead = six > 0.0 ? (part == 2 || part == 4 || part == 14) : (part == 2 || part == 5);
		float p = fract(beat / TAU + (lead ? 0.25 : 0.75));
		float angle = gait(p) * swing * walk;
		float high = pivots[part].y;
		vec3 rel = at - pivots[part];
		float shift = drop * rest;
		float turned = angle * weight;
		if (six > 0.0) {
			rel.y *= (high - shift * 0.65) / high;
			shift *= 0.65;
		} else if (drop > 0.0) {
			bool hind = part == 4 || part == 5;
			float leg_ratio = drop / high;
			float capped = min(drop, high * 0.72);
			shift = capped * rest;
			float tuck_h = clamp(0.58 - 0.28 * leg_ratio, 0.32, 0.54);
			float long_leg = (!hind && high > 0.65) ? smoothstep(0.65, 0.82, high) : 0.0;
			if (long_leg > 0.0) {
				float leg_u = clamp(-rel.y / high, 0.0, 1.0);
				float knee_y = -0.48 * high;
				float shin_blend = smoothstep(0.38, 0.56, leg_u) * rest * weight;
				vec3 below = rel - vec3(0.0, knee_y, 0.0);
				vec3 folded = vec3(rel.x, knee_y, 0.0) + turn_x(-2.42 * shin_blend) * below;
				rel = mix(rel, folded, long_leg * rest);
				rel.y *= mix(1.0, 0.72, long_leg * rest);
				turned += mix(0.96, 0.74, long_leg) * rest * weight;
				rel.z += mix(-0.065, 0.04, long_leg) * rest * leg_ratio * weight;
			} else {
				rel.y *= mix(1.0, hind ? tuck_h * 0.92 : tuck_h * 0.88, rest);
				rel.z -= (hind ? 0.02 : 0.065) * rest * leg_ratio * weight;
				turned += (hind ? 0.82 : 0.96) * rest * weight;
			}
		} else if (perch_leg > 0.0 && part == 3) {
			rel.y *= mix(1.0, 0.62, rest);
			turned -= 0.45 * rest * weight;
		}
		if (part == 2 || part == 3) {
			rel.y *= (high - sag) / high;
			shift += sag;
		}
		float sole = six > 0.0 || waddle > 0.0 ? 0.0 : (1.0 - smoothstep(0.12, 0.26, at.y / high)) * mix(0.6, 0.88, rest) * (1.0 - step(0.65, high) * float(part == 2 || part == 3) * rest);
		vec3 ankle = vec3(rel.x, (at.y > 0.14 * high ? rel.y : rel.y * 0.86 / max(1.0 - at.y / high, 0.01)), 0.0);
		mat3 turn = turn_x(turned * (1.0 - sole));
		at = pivots[part] + turn_x(turned) * ankle + turn * (rel - ankle);
		float lift_wave = p < 0.5 ? pow(sin(p * TAU), 0.85) * 0.18 * walk * high : 0.0;
		at.y += lift_wave * weight - (1.0 - cos(angle)) * high * weight * 0.75 - shift;
		at.y = max(at.y, 0.004);
		normal = turn * normal;
	} else if (part == 7 || part == 8) {
		float side = part == 8 ? 1.0 : -1.0;
		float wave = sin(beat - weight * 0.52) + 0.10 * sin(beat * 2.0 - weight * 0.90);
		float angle = side * (wave * flap * walk + waddle * 1.2 * walk + 0.05 * flap) * mix(0.55, 1.0, weight);
		vec3 rel = at - pivots[part];
		if (flap > 0.0) {
			rel.x *= mix(1.0, 0.44, nod);
			rel.z += abs(rel.x) * nod * 0.65;
		}
		float twist = flap > 0.0 ? -cos(beat - weight * 0.52) * 0.08 * flap * walk * weight : 0.0;
		mat3 turn = turn_z(angle) * turn_x(twist);
		at = pivots[part] + turn * rel;
		normal = turn * normal;
	} else if (part == 6) {
		float air_bal = flap > 0.0 ? sin(beat - 1.25) * 0.10 * walk * weight : 0.0;
		mat3 turn = turn_y(sin(time * 2.1 + seed) * tail_wag * weight * (1.0 - 0.85 * sleep) + curl * (0.62 * rest * (1.0 - sleep) + 0.55 * sleep) * weight) * turn_z(-1.38 * curl * sleep * weight) * turn_x(air_bal + curl * 0.44 * rest * (1.0 - sleep) * weight);
		at = pivots[6] + turn * (at - pivots[6]);
		if (curl > 0.0) {
			at.y = max(at.y, drop * rest + 0.04);
		}
		normal = turn * normal;
	}
	if (part == 9) {
		float twitch = pow(max(sin(time * 0.9 + seed), 0.0), 24.0) * sin(time * 22.0) * 0.3;
		mat3 turn = turn_x(twitch);
		at = pivots[9] + turn * (at - pivots[9]);
	} else if (part == 10) {
		float shut = max(blink(time, seed), sleep);
		at.y = pivots[10].y + (at.y - pivots[10].y) * mix(1.0, 0.16, shut);
	}
	if (part == 1 || (part >= 9 && part <= 11)) {
		float follow = part == 1 ? weight : 1.0;
		float gear = flap > 0.0 ? 0.0 : nod;
		float long_neck = smoothstep(0.12, 0.21, stretch);
		float bend = gear * (1.0 - 0.085 * long_neck * smoothstep(0.45, 1.0, gear));
		float down = -bend * graze + sin(beat * 2.0) * 0.05 * walk + gear * sin(time * 3.2 + seed) * 0.05 - sleep * doze;
		float side = motion.w + sleep * (fract(seed * 0.5) > 0.5 ? 0.45 : -0.45) * step(0.1, drop);
		mat3 turn = turn_y(side * follow) * turn_x(down * follow);
		at = pivots[1] + turn * (at - pivots[1]) + turn * normalize(pivots[10] - pivots[1]) * stretch * gear * follow;
		normal = turn * normal;
	}
	if (flap > 0.0) {
		at.y -= sin(beat - 0.3) * flap * walk * 0.05;
		return;
	}
	if (!leg) {
		if (sag > 0.0) {
			mat3 turn = turn_x(-dip * nod);
			at = pivots[4] + turn * (at - pivots[4]);
			normal = turn * normal;
		}
		at.y -= drop * rest;
	}
	float loose = leg ? 1.0 - weight : 1.0;
	if (waddle > 0.0) {
		mat3 turn = turn_z(sin(beat) * waddle * walk);
		at = turn * at;
		normal = turn * normal;
	} else {
		at.y += abs(sin(beat)) * 0.05 * hip * walk * loose;
	}
	if (part == 0 || part == 15) {
		float pulse = sin(time * mix(1.7, 1.1, sleep) + seed);
		float amp = part == 15 ? 0.008 : (hop > 0.0 ? 0.065 : 0.012);
		at += normal * hip * amp * (1.0 + 1.1 * rest) * pulse;
		if (part == 15) {
			at += normal * 0.004;
		}
	}
}
