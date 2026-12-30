shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D shelter_map : filter_nearest, repeat_disable;
uniform vec2 shelter_low = vec2(100000.0);
uniform bool closed = false;

const int SPAN = 24;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 cell = floor(at.xz);
	vec2 inside = cell - shelter_low;
	if (min(inside.x, inside.y) >= 0.0 && max(inside.x, inside.y) < float(SPAN)) {
		ivec2 key = ivec2(mod(cell, float(SPAN)));
		if (at.y < texelFetch(shelter_map, key, 0).r) {
			VERTEX = vec3(0.0);
		}
	} else if (closed) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
