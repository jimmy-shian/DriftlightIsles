#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 foam : source_color = vec3(0.99, 0.96, 0.86);
uniform float falling = 0.0;

uniform vec3 day_tint = vec3(1.0);
uniform vec3 reflected_sky = vec3(0.83, 0.90, 0.94);

varying vec3 world_position;

#ifdef HOME_POND
uniform sampler2D pond_depth : hint_depth_texture, repeat_disable, filter_nearest;
#endif

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = to_display(COLOR.rgb);
	vec2 flat_uv = world_position.xz * 0.055;
	float ripple = texture(grain, flat_uv + vec2(TIME * 0.012, TIME * 0.02)).r;
	float cross_ripple = texture(grain, flat_uv * 1.7 - vec2(TIME * 0.016, 0.0)).r;
	vec2 drift = vec2(ripple - 0.5, cross_ripple - 0.5) * 0.11;
	vec2 sheet = mix(world_position.xz * 0.15, vec2(UV.x * 1.2, UV.y * 0.39), falling);
	vec2 current = mix(vec2(0.023, -0.014), vec2(0.007, -0.22), falling);
	vec3 strokes = wc_waves(wc_water, sheet + drift * 0.45, TIME * current);
	float wash = land_noise(world_position.xz * 0.30 + drift * 4.0 + TIME * vec2(0.03, 0.04));
	float look = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float depth_mix = 1.0 - smoothstep(0.66, 0.84, base.g);
	float shore = smoothstep(0.53, 0.82, base.r + drift.y * 1.6);
#ifdef STREAM_BANK
	shore = 0.0;
#endif
	float detail = 1.0 - smoothstep(18.0, 66.0, length(VERTEX));
	float net_a = 1.0 - smoothstep(0.008, 0.082, abs(ripple - cross_ripple));
	float net_b = 1.0 - smoothstep(0.012, 0.091, abs(ripple + cross_ripple - 0.90 - wash * 0.20));
	float calm = (net_a * 0.23 + net_b * 0.16) * detail * smoothstep(0.05, 0.32, look);
	calm += shore * (0.26 + 0.36 * wash);
	// 只在平緩水面掠視時映出天際線，瀑布保留順流向的水色。
	float mirror = (1.0 - smoothstep(0.02, 0.62, look + drift.x)) * 0.56;
	// 以水面座標拉出斷續的橫筆，掠視和遠景逐漸收淡。
	vec2 wake = world_position.xz * vec2(0.60, 3.2) + vec2(0.0, TIME * 0.24);
	float flash = land_noise(wake + drift * 6.0);
	float glint = smoothstep(0.70, 0.95, flash) * smoothstep(0.34, 0.64, cross_ripple);
	glint *= smoothstep(0.04, 0.26, look) * detail;
#ifdef HOME_POND
	// 光線穿過的水層越深，越接近原來的池水色。魚背會比池底清楚。
	float depth = texture(pond_depth, SCREEN_UV).x;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		depth = depth * 2.0 - 1.0;
	#endif
	vec4 bottom = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float path = max(0.0, VERTEX.z - bottom.z / max(bottom.w, 0.00001));
	depth_mix = mix(depth_mix, smoothstep(0.18, 1.85, path * look), 0.72);
	float veil = smoothstep(1.02, 3.25, path);
	float far = smoothstep(12.0, 33.0, length(VERTEX));
	float sheen = max(1.0 - smoothstep(0.06, 0.32, look), min(1.0, calm * 0.74 + glint * 0.65));
	ALPHA = mix(0.16, 0.89, max(max(veil, sheen), far));
#endif
#ifdef STREAM_BANK
	depth_mix = smoothstep(0.15, 1.35, UV.x);
#endif
	vec3 lake = mix(vec3(0.60, 0.80, 0.78), vec3(0.29, 0.56, 0.62), depth_mix);
	vec3 still_water = mix(base, lake, 0.87) * (0.91 + 0.18 * wash) * day_tint;
	still_water = mix(still_water, reflected_sky, mirror) * strokes;
	still_water = mix(still_water, vec3(1.0, 0.96, 0.80) * day_tint, glint * 0.84);
	ALBEDO = mix(still_water, foam * day_tint, min(0.88, calm));
#ifdef STREAM_BANK
	float sunk = UV.x;
	float bank = smoothstep(0.03, 0.42, sunk + (wash - 0.5) * 0.24 * smoothstep(0.0, 0.2, sunk) + drift.x);
	float curl = land_noise(world_position.xz * vec2(2.6, 2.6) + drift * 5.0 + TIME * vec2(0.05, -0.22));
	float fringe = (1.0 - smoothstep(0.24, 0.62, sunk)) * bank * smoothstep(0.50, 0.70, curl) * detail;
	ALBEDO = mix(mix(still_water, foam * day_tint, min(0.60, (net_a * 0.23 + net_b * 0.16) * detail)), foam * day_tint, fringe * 0.55);
	ALPHA = bank * clamp(mix(0.86, mix(0.42, 0.74, smoothstep(0.2, 1.5, sunk)), smoothstep(0.10, 0.62, look)) + fringe * 0.35 + glint * 0.25, 0.0, 0.92);
	ALPHA = mix(ALPHA, bank * 0.90, smoothstep(24.0, 60.0, length(VERTEX)));
#endif
#ifdef LAKE_MOUTH
	float torn = wash - 0.5;
	float side = min(UV.x, 1.0 - UV.x);
	vec2 run = vec2(dot(world_position.xz, vec2(0.821, 0.571)), dot(world_position.xz, vec2(-0.571, 0.821)));
	float curd = land_noise(vec2(run.x * 2.0 - TIME * 0.36, run.y * 5.5) + drift * 3.0);
	float turn = smoothstep(0.12, 0.42, UV.y) * (1.0 - smoothstep(0.80, 1.0, UV.y));
	float fleck = smoothstep(0.50, 0.66, curd) * (1.0 - smoothstep(0.12, 0.38, side)) * (0.29 + 0.41 * turn) * detail;
	ALBEDO = mix(ALBEDO, foam * day_tint, fleck);
	ALPHA = smoothstep(0.18, 0.95, UV.y + torn * 0.35) * smoothstep(0.06, 0.22, side + torn * 0.12) * mix(0.70, 0.95, min(UV.y, 1.0));
	ALPHA *= 1.0 - smoothstep(1.05, 1.85, UV.y + torn * 0.5);
#endif
	if (falling > 0.0) {
		vec2 flow = vec2(UV.x * 3.57 + drift.x, UV.y * 0.44 - TIME * 0.176);
		float stream = texture(grain, flow).r;
		float rush = land_noise(vec2(UV.x * 5.0 + drift.x, UV.y * 0.30 - TIME * 0.5));
		vec3 cascade = mix(vec3(0.35, 0.62, 0.68), vec3(0.71, 0.86, 0.83), smoothstep(0.29, 0.72, stream));
		cascade *= strokes;
		float streak = smoothstep(0.48, 0.74, stream * 0.68 + rush * 0.32) * 0.60;
		float pour = smoothstep(0.07, 0.21, UV.y + (rush - 0.5) * 0.06);
		ALBEDO = mix(ALBEDO, mix(cascade, foam, streak) * day_tint, falling * pour);
	}
}
