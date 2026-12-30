shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 haze_color : source_color = vec3(0.86, 0.91, 0.92);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = vec2(at.x + at.z * 0.34, at.y);
	float broad = texture(grain, uv * vec2(0.035, 0.085) - vec2(TIME * 0.012, 0.0)).r;
	float curl = texture(grain, uv * vec2(0.094, 0.18) + vec2(TIME * 0.008, -TIME * 0.005)).r;
	float puff = mix(broad, curl, 0.33);
	float top = clamp(0.72 + 0.95 * (puff - 0.50), 0.43, 1.0);
	float edge = smoothstep(0.0, 0.21, UV.y) * (1.0 - smoothstep(0.22, top, UV.y));
	float ends = smoothstep(0.0, 0.30, min(UV.x, 1.0 - UV.x));
	ALBEDO = mix(haze_color, vec3(0.953, 0.925, 0.863), 0.31 + 0.18 * curl);
	ALPHA = edge * ends * (0.53 + puff * 0.65) * COLOR.a * 0.65;
}
