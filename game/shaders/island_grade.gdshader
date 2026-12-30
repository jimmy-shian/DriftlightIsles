shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, filter_linear;
uniform sampler2D wash : repeat_enable, filter_linear;
uniform int style;
uniform float gold = 0.0;
uniform float moon = 0.0;

uniform sampler2D wc_paper : repeat_enable, filter_linear_mipmap;
uniform float paper_night = 0.0;

float warm_glow(vec3 col) {
	return smoothstep(0.78, 0.90, min(col.r, col.g)) * smoothstep(0.11, 0.24, col.r - col.b);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = texture(scene, uv).rgb;
	float light = dot(c, vec3(0.299, 0.587, 0.114));
	vec2 paper = uv / SCREEN_PIXEL_SIZE / 155.0;
	float grain = texture(wash, paper).r - 0.5;
	float fiber = texture(wc_paper, FRAGCOORD.xy / 512.0).g - 0.9549;
	float pressure = mix(0.28, 1.0, smoothstep(0.14, 0.75, light)) * (1.0 - 0.67 * paper_night);
	vec3 shade = vec3(0.04, 0.074, 0.12) * (1.0 - light);
	if (style == 0) {
		c = mix(c + shade, vec3(1.0, 0.946, 0.84), 0.11) + grain * 0.052;
	} else if (style == 1) {
		vec2 px = SCREEN_PIXEL_SIZE * 1.3;
		vec3 dx = texture(scene, uv + vec2(px.x, 0.0)).rgb - texture(scene, uv - vec2(px.x, 0.0)).rgb;
		vec3 dy = texture(scene, uv + vec2(0.0, px.y)).rgb - texture(scene, uv - vec2(0.0, px.y)).rgb;
		float ink = min(1.0, length(abs(dx) + abs(dy)));
		c = c + shade + grain * 0.028 - ink * vec3(0.065, 0.087, 0.1);
	} else if (style == 3) {
		// 用相鄰像素取細線，略過紙張噪點，保留低對比的霧中遠景。
		vec2 px = SCREEN_PIXEL_SIZE * 0.91;
		vec3 cx = texture(scene, uv + vec2(px.x, 0.0)).rgb;
		vec3 cy = texture(scene, uv + vec2(0.0, px.y)).rgb;
		float edge = smoothstep(0.075, 0.36, length(abs(cx - c) + abs(cy - c)));
		edge *= 1.0 - max(warm_glow(c), max(warm_glow(cx), warm_glow(cy)));
		float mid = 4.0 * light * (1.0 - light);
		// 米色紙纖維只留在有光的地方，夜景的暗部不泛白。
		float daylight = smoothstep(0.12, 0.66, light) * (1.0 - moon * 0.72);
		c += grain * 0.009 * (0.32 + 0.68 * mid);
		c = mix(c, vec3(light) * vec3(1.046, 1.016, 0.962), 0.14 * daylight);
		c = mix(c, vec3(0.976, 0.935, 0.86), 0.068 * daylight);
		c = mix(c, c * c * (3.0 - 2.0 * c), 0.10);
		c += shade * vec3(0.55, 0.26, 0.34);
		vec3 ink = vec3(0.3843, 0.3176, 0.2667);
		c = mix(c, min(c, ink), edge * (0.28 + 0.26 * daylight));
		c += vec3(0.074, 0.033, -0.036) * light * light * gold;
		float lantern = smoothstep(0.045, 0.24, c.r - c.b) * smoothstep(0.32, 0.80, light);
		c += moon * (vec3(-0.024, -0.012, 0.014) * (1.0 - daylight) + vec3(0.16, 0.09, 0.015) * lantern);
		c *= 1.0 - 0.05 * dot(uv - 0.5, uv - 0.5);
	} else {
		c += vec3(0.095, 0.042, -0.024) * light * light + shade * 0.65;
		c *= 1.0 - 0.19 * dot(uv - 0.5, uv - 0.5);
	}
	c *= 1.0 + clamp(fiber * 1.34, -0.105, 0.055) * pressure;
	COLOR = vec4(c, 1.0);
}
