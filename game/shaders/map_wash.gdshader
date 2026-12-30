shader_type canvas_item;
render_mode unshaded;

uniform sampler2D wash : repeat_enable, filter_linear_mipmap;
uniform vec2 sheet_size = vec2(668.0, 446.0);
varying vec2 sheet;

void vertex() {
	sheet = VERTEX;
}

void fragment() {
	// 底色與浮島共用一張紙。深墨字和指向標保留對比。
	vec2 at = sheet / max(sheet_size, vec2(1.0));
	vec3 grain = texture(wash, at * vec2(0.91, 0.68)).rgb;
	vec2 drift = vec2(at.x + at.y * 0.43, at.y - at.x * 0.43);
	float veil = texture(wash, drift * 1.37 + 0.21).g;
	float pool = smoothstep(0.27, 0.73, grain.r * 0.56 + veil * 0.44);
	float sky = smoothstep(0.025, 0.06, COLOR.b - COLOR.r);
	vec3 mist = mix(vec3(0.84, 0.85, 0.86), vec3(0.96, 0.93, 0.89), pool);
	COLOR.rgb = mix(COLOR.rgb, mist, sky * (0.28 + at.y * 0.19));
	COLOR.rgb *= 1.0 + (grain.b - 0.5) * 0.024 * smoothstep(0.42, 0.76, COLOR.g);
	vec2 margin = min(sheet, sheet_size - sheet);
	float fade = smoothstep(0.0, 28.0 + 36.0 * pool, min(margin.x, margin.y));
	COLOR.a *= mix(1.0, fade, sky);
}
