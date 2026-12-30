uniform float wind_power = 0.8;

vec3 wind_sway(vec3 at, float loose) {
	float gust = 0.6 + 0.4 * sin(TIME * 0.42 + at.x * 0.035 - at.z * 0.025);
	float lean = 0.3 + 0.55 * sin(TIME * 1.15 + at.x * 0.13 + at.z * 0.1) + 0.15 * sin(TIME * 2.3 + at.z * 0.21);
	float flutter = sin(TIME * 3.4 + at.x * 1.3 + at.y * 1.1) * sin(TIME * 2.6 + at.z * 1.5);
	vec3 push = vec3(0.86, 0.0, 0.5) * lean * gust * 0.34;
	push += vec3(0.5, 0.35, -0.6) * flutter * gust * 0.055;
	return push * loose * wind_power;
}
