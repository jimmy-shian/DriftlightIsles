shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;

uniform vec3 traveler = vec3(0.0, -1000.0, 0.0);
uniform float wind_power = 0.75;
uniform vec3 day_tint = vec3(1.0);
uniform vec3 haze_color : source_color = vec3(0.863, 0.914, 0.925);

varying vec3 pigment;

vec3 meadow(float h) {
	vec3 low = mix(vec3(0.24, 0.37, 0.29), vec3(0.45, 0.56, 0.38), smoothstep(0.0, 0.56, h));
	return mix(low, vec3(0.84, 0.87, 0.58), smoothstep(0.56, 1.0, h));
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float h = UV.y;
	float seed = INSTANCE_CUSTOM.r + UV.x;
	float reach = distance(root, CAMERA_POSITION_WORLD);
	float roll = sin(dot(root.xz, vec2(0.77, 0.32)) - TIME * 1.57);
	roll += sin(dot(root.xz, vec2(-0.24, 0.57)) - TIME * 0.89) * 0.52;
	float gust = smoothstep(-0.24, 1.24, roll);
	vec2 sway = vec2(0.86, 0.50) * (0.072 + 0.50 * gust);
	sway += vec2(0.081, -0.064) * sin(TIME * 2.6 + seed * 6.28 + root.x);
	vec2 delta = root.xz - traveler.xz;
	float gap = length(delta);
	float brush = (1.0 - smoothstep(0.1, 1.1, gap)) * (1.0 - smoothstep(0.4, 1.0, abs(traveler.y - root.y)));
	vec2 push = sway * wind_power + delta * (0.84 * brush / max(gap, 0.04));
	float bend = h * h * length(MODEL_MATRIX[1].xyz);
	VERTEX.xz += push * bend * 0.41;
	VERTEX.y -= dot(push, push) * bend * 0.143;
	float distant = smoothstep(14.0, 44.0, reach);
	float sink = smoothstep(25.0, 42.0 + 4.0 * INSTANCE_CUSTOM.b, reach);
	VERTEX = mix(VERTEX, root - vec3(0.0, 0.07, 0.0), sink);
	float crest = smoothstep(0.42, 0.98, gust) * min(wind_power, 1.0);
	float tone = 0.90 + 0.13 * INSTANCE_CUSTOM.g + 0.08 * fract(seed * 1.49);
	pigment = meadow(h) * tone;
	pigment = mix(pigment, vec3(0.96, 0.93, 0.72), crest * smoothstep(0.12, 0.94, h) * (0.68 - 0.22 * distant));
	pigment = mix(pigment * day_tint, haze_color, distant * 0.18);
}

void fragment() {
	ALBEDO = pigment;
}
