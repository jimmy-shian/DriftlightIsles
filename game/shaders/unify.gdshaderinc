uniform float unify_near = 28.0;
uniform float unify_far = 44.0;

vec3 octant_normal(vec2 packed) {
	vec2 e = packed * 2.0 - 1.0;
	vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	if (n.z < 0.0) {
		n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(n);
}

float unify_amount(vec3 world, vec3 eye) {
	return smoothstep(unify_near, unify_far, distance(world, eye));
}
