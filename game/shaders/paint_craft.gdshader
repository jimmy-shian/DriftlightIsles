shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/object_wash.gdshaderinc"

#include "res://shaders/plant_wash.gdshaderinc"
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);
uniform sampler2DArray paint_tiles : repeat_enable, filter_linear_mipmap;

uniform sampler2D wash_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_wood : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_thatch : repeat_enable, filter_linear_mipmap;
uniform sampler2D wc_cobble : repeat_enable, filter_linear_mipmap;
varying vec3 craft_at;
varying vec3 craft_normal;
varying vec2 paper_uv;
varying flat float layer;

void vertex() {
	layer = floor(UV2.x);
	craft_at = VERTEX;
	craft_normal = NORMAL;
	paper_uv = brush_uv(VERTEX) * 0.59;
}

void fragment() {
	vec3 tile = texture(paint_tiles, vec3(UV, layer)).rgb;
	vec3 color = to_display(COLOR.rgb) * mix(vec3(1.0), tile * 2.0, layer == 2.0 ? 0.32 : 0.28);
	float straw = smoothstep(0.34, 0.52, color.r - color.b) * smoothstep(0.66, 0.78, color.g / max(color.r, 0.01));
	color = mix(color, dot(color, vec3(0.299, 0.587, 0.114)) * vec3(1.17, 1.0, 0.70), straw * 0.45);
	float reach = length(VERTEX);
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	float up = world_normal.y;
	float facing = abs(dot(NORMAL, VIEW));
	float sun = dot(world_normal, sun_direction);
	vec3 brush = texture(wash_map, paper_uv).rgb;
	float pool = smoothstep(0.31, 0.69, brush.r * 0.78 + tile.g * 0.22);
	float detail = (1.0 - smoothstep(16.0, 52.0, reach)) * (1.0 - smoothstep(0.045, 0.21, length(fwidth(craft_at))));
	float sunlit = smoothstep(-0.34, 0.66, sun + (pool - 0.5) * 0.24 * detail);
	float rise = smoothstep(0.0, 0.85, up);
	if (layer == 1.0) {
		vec3 cobble = wc_tri(wc_cobble, craft_at * 0.47, normalize(craft_normal));
		color = wc_stone(color, cobble);
		color = masonry_wash(color, cobble.g, pool, sun, up, facing, detail);
	} else if (layer == 2.0) {
		vec3 thatch = wc_pair(wc_thatch, UV);
		color = wc_tint(color, thatch, vec3(0.8892, 0.8210, 0.6768), 1.22 + 0.52 * detail, 0.28);
		float fringe = smoothstep(0.785, 0.852, thatch.g + (tile.g - 0.5) * 0.13);
		float overlap = (1.0 - fringe) * (1.0 - 0.42 * sunlit);
		color *= mix(vec3(1.0), vec3(0.80, 0.765, 0.84), overlap * detail);
		float tip = smoothstep(0.69, 0.83, UV.y + (brush.g - 0.5) * 0.09);
		color = mix(color, vec3(0.994, 0.872, 0.616), (0.10 + 0.28 * tip) * fringe * sunlit * detail);
	} else if (layer == 0.0) {
		vec3 wood = wc_pair(wc_wood, UV);
		color = wc_tint(color, wood, vec3(0.8787, 0.7745, 0.6385), 1.30 + 0.62 * detail, 0.24);
		float grain = smoothstep(0.708, 0.822, wood.g + (tile.r - 0.5) * 0.16);
		color = mix(color, INK, (1.0 - grain) * detail * 0.17);
		color += vec3(0.060, 0.036, 0.013) * grain * sunlit * detail;
	}
	vec3 paper = mix(vec3(0.87, 0.866, 0.91), vec3(1.09, 1.056, 1.018), pool);
	color = object_wash(color * mix(vec3(1.0), paper, detail), brush.g, NORMAL, VIEW, up, reach);
	color *= mix(vec3(1.0), object_light(sunlit), detail);
	float eave = (1.0 - rise) * (1.0 - sunlit) * (1.0 - 0.50 * smoothstep(-0.8, 0.0, up));
	color += vec3(0.085, 0.052, 0.024) * eave * detail;
	float rim = rise * (1.0 - smoothstep(0.15, 0.52, facing)) * (0.4 + 0.6 * pool);
	color = mix(color, vec3(0.953, 0.925, 0.862), 0.055 * rise + 0.27 * rim * detail);
	color -= max(color - vec3(0.91), vec3(0.0)) * 0.66;
	ALBEDO = mix(color, haze_color, smoothstep(30.0, 170.0, reach) * 0.35);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	vec3 sun = LIGHT_COLOR / PI * mix(clamp(d, 0.0, 1.0), smoothstep(-0.05, 0.5, d) * 0.8, 0.6) * ATTENUATION;
	DIFFUSE_LIGHT += to_linear(to_display(ambient_linear + sun) - to_display(ambient_linear));
}
