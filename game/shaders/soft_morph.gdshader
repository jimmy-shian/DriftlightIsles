shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/plant_wash.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"
#include "res://shaders/unify.gdshaderinc"

uniform sampler2D am_leaves : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_foliage : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_bark : repeat_enable, filter_linear_mipmap;
uniform bool plain_clutter = false;
uniform vec4 spray_origins[6];
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);
uniform vec3 day_tint = vec3(1.0);

varying vec3 paint_at;
varying vec3 paint_normal;
varying vec3 exposure;
varying flat float replaced;

void vertex() {
	replaced = 0.0;
	if (!plain_clutter && !IN_SHADOW_PASS && spray_origins[0].w > 0.5) {
		for (int i = 0; i < 6; i++) {
			if (spray_origins[i].w > 0.5 && distance(MODEL_MATRIX[3].xyz, spray_origins[i].xyz) < 0.12) {
				replaced = 1.0;
				break;
			}
		}
	}
	paint_at = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	if (!plain_clutter) {
		float whole = unify_amount((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		vec3 body = octant_normal(UV2);
		VERTEX += body * CUSTOM0.x * whole;
		NORMAL = normalize(mix(NORMAL, body, whole));
		COLOR.rgb = mix(COLOR.rgb, CUSTOM0.yzw, whole);
	}
	paint_normal = NORMAL;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = scaled_normal(MODEL_MATRIX, NORMAL);
	vec3 look = normalize(world - MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	exposure = vec3(dot(n, sun_direction), n.y, dot(look, sun_direction));
	if (COLOR.a < 0.995) {
		VERTEX += (inverse(MODEL_MATRIX) * vec4(wind_sway(world, 1.0 - COLOR.a), 0.0)).xyz;
	}
}

float leaf_clusters(vec3 p, vec3 n, float reach) {
	vec3 w = n * n;
	vec2 a = texture(am_leaves, vec2(p.z * 0.86 + p.y * 0.51, p.y * 0.86 - p.z * 0.51) * 0.31).ra;
	vec2 b = texture(am_leaves, vec2(p.x * 0.80 - p.z * 0.60, p.z * 0.80 + p.x * 0.60) * 0.27 + vec2(0.23, 0.41)).ra;
	vec2 c = texture(am_leaves, vec2(p.x * 0.94 - p.y * 0.34, p.y * 0.94 + p.x * 0.34) * 0.33 + vec2(0.61, 0.17)).ra;
	vec2 leaf = a * w.x + b * w.y + c * w.z;
	float footprint = length(fwidth(p));
	float fade = (1.0 - smoothstep(0.13, 0.52, footprint)) * (1.0 - smoothstep(75.0, 165.0, reach));
	float broken = smoothstep(0.16, 0.77, leaf.y) - 0.42;
	return fade * ((leaf.x - 0.54) * 1.36 + broken * 0.54);
}

void fragment() {
	float reach = length(VERTEX);
	float distant = smoothstep(12.0, 48.0, reach);
	vec3 raw = to_display(COLOR.rgb);
	vec3 axis = normalize(paint_normal);
	float snow = smoothstep(0.66, 0.83, min(raw.r, min(raw.g, raw.b))) * (1.0 - smoothstep(0.04, 0.13, raw.r - raw.b));
	float pink = smoothstep(0.06, 0.17, raw.r - raw.g) * smoothstep(0.005, 0.055, raw.b - raw.g) * (1.0 - snow);
	float green = smoothstep(0.012, 0.078, raw.g - max(raw.r, raw.b)) * (1.0 - snow);
	float foliage = max(green, pink);
	float clusters = leaf_clusters(paint_at, axis, reach);
	if (replaced > 0.5 && foliage > 0.5 && reach > 0.0) {
		discard;
	}
	if (reach < 1.5 && !IN_SHADOW_PASS && foliage > 0.3 && fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) > smoothstep(0.55, 1.5, reach)) {
		discard;
	}
	float bark_mask = smoothstep(0.06, 0.16, raw.r - raw.b) * (1.0 - foliage) * (1.0 - smoothstep(0.60, 0.80, raw.r));
	bark_mask *= smoothstep(0.02, 0.09, raw.r - raw.g);
	vec3 pigment = paint(plant_wash(raw, 0.91), paint_at, axis);
	if (bark_mask > 0.001) {
		vec3 wood = wc_tri(wc_bark, paint_at * vec3(0.51, 0.29, 0.51), axis);
		vec3 barked = wc_tint(raw * 1.15, wood, vec3(0.6922, 0.6051, 0.5139), 1.48, 0.44);
		pigment = mix(pigment, barked, bark_mask);
	}
	float rim = 1.0 - smoothstep(0.02, 0.47, abs(dot(normalize(NORMAL), VIEW)));
	if (green > 0.001) {
		vec3 dye = wc_tri(wc_foliage, paint_at * 0.29, axis);
		vec3 leaf = wc_leaf(pigment, dye, distant);
		float fleck = dot(dye - vec3(0.6127, 0.6370, 0.4476), vec3(0.42, 0.47, 0.11));
		float side = dot(exposure.xy, vec2(0.63, 0.37)) + fleck * 1.20 * (1.0 - distant) + clusters * 0.87;
		float shade = smoothstep(-0.50, 0.36, side);
		float sun = smoothstep(0.27, 0.93, side);
		vec3 tint = mix(vec3(0.302, 0.386, 0.401), vec3(0.492, 0.592, 0.401), shade);
		tint = mix(tint, vec3(0.828, 0.832, 0.594), sun);
		float value = dot(leaf, vec3(0.299, 0.587, 0.114));
		leaf = mix(leaf, tint * (0.57 + value * 0.69), 0.68) * (1.0 + clusters * 0.27);
		float back = smoothstep(-0.33, 0.75, exposure.z);
		leaf = mix(leaf, PAPER * day_tint, (0.04 + back * 0.13) * rim * (0.3 + 0.7 * shade) * (1.0 - distant));
		pigment = mix(pigment, leaf, green);
	}
	pigment = mix(pigment, raw * (0.97 + 0.065 * exposure.x + clusters * 0.26), pink);
	pigment = mix(pigment, raw * mix(vec3(0.86, 0.90, 0.98), vec3(1.0), smoothstep(-0.45, 0.78, exposure.x)), snow);
	float ink = rim * mix(0.17, 0.05, foliage) * (1.0 - smoothstep(6.0, 32.0, reach));
	pigment = mix(pigment, INK, ink);
	ALBEDO = mix(pigment, haze_color, 0.14 * smoothstep(30.0, 130.0, reach));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
