shader_type spatial;
render_mode specular_disabled, cull_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/plant_wash.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

uniform vec4 brush = vec4(0.0, -1000.0, 0.0, 0.0);
uniform float brush_width = 1.6;
uniform float glow = 0.0;
uniform float bob = 0.0;
uniform float thin = 0.65;
uniform float body_from = 100.0;
uniform vec3 body_color : source_color = vec3(0.55, 0.66, 0.4);

varying vec3 paint_at;
varying vec3 paint_normal;
varying float ember;
varying float fresh;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	float loose = 1.0 - COLOR.a;
	float gone = distance(root, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) / max(INSTANCE_CUSTOM.a, 0.1);
	float melt = smoothstep(0.5, 0.86, gone);
	float sink = smoothstep(0.68, 0.98, gone);
	float body = smoothstep(body_from, body_from * 1.7, distance(root, MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
	paint_at = at;
	paint_normal = NORMAL;
	ember = UV.x * (1.0 - melt);
	fresh = 1.0 - max(melt, body * 0.6);
	COLOR.rgb = mix(COLOR.rgb, body_color * body_color * (0.72 + 0.5 * COLOR.g), body * 0.6);
	COLOR.rgb = mix(COLOR.rgb, INSTANCE_CUSTOM.rgb, melt * 0.92);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), max(melt, body * 0.45)));
	vec3 move = wind_sway(at, loose);
	vec3 away = root - brush.xyz;
	float near = 1.0 - smoothstep(0.25, brush_width, length(away.xz));
	near *= 1.0 - smoothstep(1.2, 2.4, abs(away.y));
	vec3 lean = vec3(away.x, 0.0, away.z) / max(length(away.xz), 0.05);
	float rustle = sin(TIME * 11.0 + root.x * 3.0 + at.y * 4.0) * brush.w * 0.12;
	move += (lean * (0.5 + rustle) - vec3(0.0, 0.16, 0.0)) * near * loose;
	move.y += sin(TIME * 0.9 + root.x * 1.7 + root.z) * bob;
	VERTEX += (vec4(move, 0.0) * MODEL_MATRIX).xyz / (size * size);
	VERTEX *= vec3(1.0 - 0.45 * sink, 1.0 - sink, 1.0 - 0.45 * sink) * (1.0 - step(0.999, sink));
}

void fragment() {
	vec3 base = to_display(COLOR.rgb);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 plain = soft_rim(paint(base, paint_at, normalize(paint_normal)), NORMAL, VIEW, length(VERTEX));
	vec3 wash = wash_at(paint_at * 3.0, normalize(paint_normal));
	vec3 rich = mix(vec3(dot(base, vec3(0.299, 0.587, 0.114))), base, 1.12) * mix(vec3(0.80, 0.83, 0.92), vec3(1.06, 1.03, 0.96), smoothstep(0.25, 0.7, wash.r));
	rich *= 1.0 + (wash.g - 0.5) * 0.22;
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	rich *= mix(vec3(1.0), vec3(0.76, 0.68, 0.57), smoothstep(0.48, 0.98, edge) * 0.42);
	vec3 pigment = plant_wash(mix(plain, rich, fresh), fresh);
	float petal = smoothstep(0.025, 0.16, max(base.r, base.b) - base.g) * smoothstep(0.48, 0.83, max(base.r, base.b));
	float green = smoothstep(0.015, 0.10, base.g - max(base.r, base.b));
	float tip = smoothstep(0.02, 0.78, 1.0 - COLOR.a);
	vec3 tint = mix(vec3(0.268, 0.366, 0.343), vec3(0.458, 0.565, 0.388), smoothstep(0.0, 0.52, tip));
	tint = mix(tint, vec3(0.84, 0.87, 0.58), smoothstep(0.38, 1.0, tip));
	float strength = fresh * (1.0 - clamp(ember, 0.0, 1.0));
	pigment = mix(pigment, tint, green * strength * 0.43);
	pigment = mix(pigment, vec3(0.953, 0.925, 0.862), petal * strength * (0.045 + 0.13 * tip));
	ALBEDO = mix(pigment, vec3(dot(pigment, vec3(0.30, 0.59, 0.11))), 0.075 * fresh);
	EMISSION = base * ember * glow;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += max(soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION), soft_sun(-NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION) * thin);
}
