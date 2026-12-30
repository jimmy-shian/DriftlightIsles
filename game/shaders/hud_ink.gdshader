shader_type canvas_item;
render_mode unshaded;

// 保留無框圖示的剪影。透明邊緣加一層淡墨，讓淺色動作鈕在淺色地面仍可辨識。
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	vec2 step_uv = TEXTURE_PIXEL_SIZE * 2.0;
	float rim = texture(TEXTURE, UV - step_uv).a;
	rim += texture(TEXTURE, UV + vec2(step_uv.x, -step_uv.y)).a;
	rim += texture(TEXTURE, UV + vec2(0.0, step_uv.y)).a;
	float ink = (1.0 - art.a) * rim * 0.19;
	float opacity = art.a + ink;
	vec3 pigment = mix(art.rgb, vec3(dot(art.rgb, vec3(0.299, 0.587, 0.114))), 0.08);
	vec3 color = (pigment * art.a + vec3(0.335, 0.265, 0.215) * ink) / max(opacity, 0.001);
	COLOR = vec4(color, opacity) * tint;
}
