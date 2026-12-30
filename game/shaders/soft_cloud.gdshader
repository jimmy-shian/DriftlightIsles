shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec3 lit : source_color = vec3(1.0, 0.975, 0.93);
uniform vec3 shade : source_color = vec3(0.70, 0.745, 0.865);
uniform vec3 sun_direction = vec3(0.47, 0.64, 0.6);
uniform vec3 sky_low : source_color = vec3(0.863, 0.914, 0.925);
uniform vec3 sky_high : source_color = vec3(0.553, 0.729, 0.824);

uniform vec3 cloud_top : source_color = vec3(0.980, 0.960, 0.925);
uniform vec3 cloud_belly : source_color = vec3(0.752, 0.772, 0.842);
uniform vec3 day_tint = vec3(1.0);

uniform sampler2D wc_paper : repeat_enable, filter_linear_mipmap;
varying vec3 cloud_at;
varying vec3 world_normal;

void vertex() {
	cloud_at = VERTEX;
	world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 sun = normalize(sun_direction);
	vec3 look = mat3(INV_VIEW_MATRIX) * -VIEW;
	float direct = dot(n, sun);
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float fiber = texture(wc_paper, cloud_at.xz * 0.083 + cloud_at.y * vec2(0.047, -0.065)).g - 0.9549;
	float volume = n.y * 0.72 + direct * 0.43 + clamp(fiber, -0.095, 0.045) * 0.60;
	float rise = smoothstep(-0.55, 0.72, volume);
	vec3 belly = mix(cloud_belly, shade, 0.20) * vec3(0.944, 0.921, 0.983);
	vec3 top = mix(cloud_top, lit, 0.18) * vec3(0.998, 0.988, 0.962);
	vec3 body = mix(belly, top, rise);
	float back = smoothstep(0.18, 0.96, dot(look, sun));
	float rim = (1.0 - smoothstep(0.10, 0.54, facing)) * smoothstep(-0.52, 0.44, direct);
	vec3 silver = mix(vec3(0.992, 0.969, 0.910), lit, 0.26);
	body *= 1.0 + clamp(fiber * 1.55, -0.085, 0.036) * (1.0 - 0.72 * rise);
	body = mix(body, silver, rim * (0.34 + 0.61 * back));
	vec3 sky = mix(sky_low, sky_high, smoothstep(0.0, 0.75, look.y));
	float edge = smoothstep(0.0, 0.34, facing);
	float density = mix(0.76, 0.98, smoothstep(-0.85, 0.22, n.y));
	ALBEDO = mix(sky, min(body * day_tint, vec3(0.994, 0.982, 0.961)), edge * density);
}
