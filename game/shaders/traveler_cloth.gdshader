shader_type spatial;
render_mode unshaded, cull_back;

uniform sampler2D dawn : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 day_tint = vec3(1.0);
uniform vec3 shade_tint = vec3(0.923, 0.871, 0.850);
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);
varying vec3 local_p;

void vertex() {
	local_p = VERTEX;
}

void fragment() {
	vec3 paint = texture(dawn, UV).rgb;
	vec3 normal = normalize(NORMAL);
	float slope = dot(normal, normalize(vec3(-0.42, 0.74, 0.52)));
	float shade = 1.0 - smoothstep(-0.90, 0.64, slope);
	float rim = 1.0 - smoothstep(0.0, 0.88, dot(normal, VIEW));
	vec3 cloth_shade = mix(shade_tint, vec3(0.914, 0.884, 0.918), 0.10);
	vec3 wash = mix(vec3(1.0), cloth_shade, 0.64 * shade + 0.17 * rim);
	float night = 1.0 - smoothstep(0.55, 0.75, day_tint.g);
	vec3 light_tint = clamp(day_tint * mix(1.08, 1.04, night), vec3(0.24, 0.28, 0.43), vec3(1.02));
	vec3 weather = mix(vec3(1.0), light_tint, mix(0.86, 0.89, night));
	float sunlit = smoothstep(0.0, 0.78, dot(mat3(INV_VIEW_MATRIX) * normal, sun_direction));
	float paper_rim = 0.042 * rim * sunlit * (1.0 - night);
	vec3 tinted = wash * weather * (vec3(1.0) + vec3(1.0, 0.80, 0.50) * paper_rim);
	float under_cavity = step(0.95, UV.y) * step(0.11, UV.x) * step(UV.x, 0.22);
	float hollow = mix(1.0, mix(0.32, 0.94, smoothstep(0.06, 0.42, length(local_p.xz))), under_cavity);
	ALBEDO = paint * hollow * (OUTPUT_IS_SRGB ? tinted : pow(tinted, vec3(2.2)));
}
