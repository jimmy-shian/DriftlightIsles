shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.60, 0.80, 0.78);
uniform vec3 deep : source_color = vec3(0.29, 0.56, 0.62);
uniform vec3 foam : source_color = vec3(0.99, 0.96, 0.86);
uniform vec3 reflected_sky = vec3(0.83, 0.90, 0.94);
uniform vec3 day_tint = vec3(1.0);
uniform float shore_reach = 0.42;
uniform float frayed = 0.0;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float calm = smoothstep(0.0, 0.35, COLOR.r);
	float a = at.x * 0.55 + TIME * 1.1;
	float b = at.z * 0.8 - TIME * 0.9 + at.x * 0.25;
	VERTEX.y += (sin(a) * 0.055 + sin(b) * 0.04) * calm;
	NORMAL = normalize(vec3(-(cos(a) * 0.03 + cos(b) * 0.01) * calm, 1.0, -cos(b) * 0.032 * calm));
	world_position = at;
	world_normal = NORMAL;
}

void fragment() {
	float depth = COLOR.r;
	vec2 flat_uv = world_position.xz * 0.07;
	float ripple = texture(grain, flat_uv + vec2(TIME * 0.012, TIME * 0.02)).r;
	float cross_ripple = texture(grain, flat_uv * 1.7 - vec2(TIME * 0.016, 0.0)).r;
	float mix_ripple = ripple * 0.5 + cross_ripple * 0.5;
	vec3 base = mix(shallow, deep, smoothstep(0.1, 0.95, depth));
	base *= land_ripple(world_position.xz * 0.30 + vec2(ripple - 0.5, cross_ripple - 0.5) * 0.4 + TIME * vec2(0.03, 0.04), 0.16);
	float facing = min(abs(dot(normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz), normalize(VIEW))), 1.0);
	float reflection = pow(1.0 - facing, 3.0);
	base *= day_tint;
	if (FRONT_FACING) {
		base = mix(base, reflected_sky, reflection * (0.70 + mix_ripple * 0.24));
	}
	float shore = 1.0 - smoothstep(shore_reach * 0.19, shore_reach, depth + (mix_ripple - 0.5) * shore_reach * 0.95);
	float detail = (1.0 - smoothstep(18.0, 66.0, length(VERTEX))) * smoothstep(0.05, 0.32, facing);
	float net_a = 1.0 - smoothstep(0.008, 0.082, abs(ripple - cross_ripple));
	float net_b = 1.0 - smoothstep(0.012, 0.091, abs(ripple + cross_ripple - 1.0));
	float flash = land_noise(world_position.xz * vec2(0.60, 3.2) + vec2(ripple, TIME * 0.24 + cross_ripple));
	float glint = smoothstep(0.70, 0.95, flash) * smoothstep(0.34, 0.64, cross_ripple);
	float light = detail * (net_a * 0.23 + net_b * 0.16 + glint * 0.74);
	ALBEDO = mix(base, foam * day_tint, min(0.94, shore * 0.57 + light));
	ALPHA = FRONT_FACING ? min(0.94, mix(0.26, 0.66, depth) + shore * 0.18 + reflection * 0.25 + light * 0.26) : 0.48;
	ALPHA *= mix(1.0, smoothstep(0.0, 0.13, depth + (mix_ripple - 0.5) * 0.10), frayed);
}
