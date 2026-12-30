shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, skip_vertex_transform;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

uniform sampler2D am_leaves : repeat_disable, filter_linear_mipmap;
uniform vec4 spray_origins[6];
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);
uniform vec3 day_tint = vec3(1.0);

varying vec4 volume;
varying flat vec3 detail;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 n = normalize(INSTANCE_CUSTOM.rgb * 2.0 - 1.0);
	float openness = INSTANCE_CUSTOM.a;
	float height = COLOR.g;
	float seed = COLOR.b;
	float cell = min(floor(COLOR.r * 4.0), 3.0);
	UV = (vec2(mod(cell, 2.0), floor(cell * 0.5)) + mix(vec2(0.008), vec2(0.992), UV)) * 0.5;
	vec2 spin = normalize(vec2(MODEL_MATRIX[0].x, -MODEL_MATRIX[0].z));
	vec2 scale = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	mat2 rotation = mat2(spin, vec2(-spin.y, spin.x));
	vec2 offset = rotation * (VERTEX.xy * scale);
	center += wind_sway(center, 0.18 + 0.24 * height);
	offset.x += offset.y * wind_power * 0.046 * sin(seed * 41.0 + TIME * 1.53 + center.z);
	vec3 to_eye = CAMERA_POSITION_WORLD - center;
	float reach = length(to_eye);
	vec3 look = to_eye / max(reach, 0.001);
	vec3 bulge = mat3(INV_VIEW_MATRIX) * vec3(rotation * VERTEX.xy, 0.0);
	vec3 facing = normalize(n + bulge * 0.34);
	float direct = smoothstep(-0.37, 0.89, dot(facing, sun_direction));
	float edge = 1.0 - abs(dot(n, look));
	float back = smoothstep(-0.20, 0.88, dot(-look, sun_direction));
	float sunlight = direct * (0.33 + 0.67 * openness);
	volume = vec4(sunlight, height, edge * edge * back * (0.42 + 0.58 * openness), smoothstep(12.0, 46.0, reach));
	detail = vec3(seed - 0.5, openness, COLOR.a);
	VERTEX = (VIEW_MATRIX * vec4(center, 1.0)).xyz + vec3(offset, 0.0);
}

void fragment() {
	vec4 spray = texture(am_leaves, UV);
	ALPHA = spray.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.365, 0.255, volume.w);
	float tone = (spray.r - 0.56) * (0.46 + volume.x * 0.43);
	float leaf = (tone + 0.128 * (spray.g - 0.5)) * (1.0 - volume.w * 0.57);
	float lit = volume.x * 0.54 + volume.y * 0.18 + detail.y * 0.14 + detail.x * 0.22 + leaf;
	lit += 0.055 * smoothstep(0.48, 0.79, spray.b) - 0.018;
	vec3 shade = vec3(0.285, 0.352, 0.348);
	vec3 middle = vec3(0.435, 0.540, 0.395);
	vec3 light_leaf = vec3(0.695, 0.728, 0.490);
	if (detail.z > 0.82) {
		shade = vec3(0.20, 0.31, 0.31);
		middle = vec3(0.32, 0.45, 0.37);
		light_leaf = vec3(0.57, 0.65, 0.49);
		if (detail.z < 0.96) {
			shade = vec3(0.46, 0.55, 0.60);
			middle = vec3(0.71, 0.78, 0.79);
			light_leaf = vec3(0.94, 0.95, 0.91);
		}
	} else if (detail.z > 0.52) {
		shade = vec3(0.463, 0.354, 0.302);
		middle = vec3(0.775, 0.570, 0.291);
		light_leaf = vec3(0.945, 0.806, 0.480);
	} else if (detail.z > 0.17) {
		shade = vec3(0.526, 0.382, 0.451);
		middle = vec3(0.835, 0.589, 0.644);
		light_leaf = vec3(0.976, 0.806, 0.839);
	}
	vec3 pigment = mix(shade, middle, smoothstep(0.0, 0.53, lit));
	pigment = mix(pigment, light_leaf, smoothstep(0.40, 0.97, lit));
	float border = smoothstep(0.40, 0.98, spray.b);
	float cream = smoothstep(0.87, 1.08, lit) * 0.12 + volume.z * (0.05 + border * 0.18);
	pigment = mix(pigment, vec3(0.953, 0.925, 0.862), cream);
	float twig = (1.0 - smoothstep(0.26, 0.318, spray.r)) * (detail.z > 0.82 && detail.z < 0.96 ? 0.08 : 1.0);
	pigment = mix(pigment, mix(INK, vec3(0.70, 0.629, 0.456), volume.x), twig * 0.69);
	pigment *= day_tint * (vec3(1.0) + (ambient_linear - vec3(0.45, 0.45, 0.565)) * 0.15);
	ALBEDO = mix(pigment, haze_color, 0.10 * volume.w);
}
