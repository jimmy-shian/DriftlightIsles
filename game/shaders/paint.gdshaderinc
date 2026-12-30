uniform sampler2D wash_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D meadow_map : repeat_enable, filter_linear_mipmap;

const vec3 PAPER = vec3(0.953, 0.925, 0.862);
const vec3 SAGE = vec3(0.60, 0.66, 0.52);
const vec3 STONE = vec3(0.67, 0.635, 0.62);
const float MEADOW_MEAN = 0.66;

vec3 wash_at(vec3 p, vec3 n) {
	vec3 w = n * n;
	w *= w;
	w /= max(w.x + w.y + w.z, 0.0001);
	return texture(wash_map, p.zy * 0.065).rgb * w.x + texture(wash_map, p.xz * 0.065).rgb * w.y + texture(wash_map, p.xy * 0.065).rgb * w.z;
}

vec3 paint(vec3 color, vec3 p, vec3 n) {
	vec3 wash = wash_at(p, n);
	float green = smoothstep(0.02, 0.09, color.g - max(color.r, color.b));
	float warm = smoothstep(0.08, 0.24, color.r - color.b) * (1.0 - green) * (1.0 - smoothstep(0.78, 0.92, color.r));
	float meadow = dot(texture(meadow_map, p.xz * 0.047).rgb, vec3(0.299, 0.587, 0.114)) / MEADOW_MEAN;
	color *= mix(1.0, meadow, green * smoothstep(0.55, 0.85, n.y) * 0.75);
	float value = dot(color, vec3(0.299, 0.587, 0.114));
	color = mix(color, vec3(value), -0.1);
	color = mix(color, SAGE * (value / 0.63), green * 0.25);
	color = mix(color, STONE * (value / 0.645), warm * 0.3);
	float dab = wash.g * 0.60 + wash.r * 0.40;
	float leaf = smoothstep(0.56, 0.64, dab) - (1.0 - smoothstep(0.36, 0.44, dab));
	color = mix(color, leaf > 0.0 ? vec3(0.83, 0.84, 0.62) : vec3(0.40, 0.48, 0.44), abs(leaf) * green * 0.27);
	color *= mix(vec3(1.0), vec3(0.99, 1.02, 0.9), green);
	color *= mix(vec3(0.95, 0.955, 0.975), vec3(1.035, 1.025, 1.0), smoothstep(0.2, 0.8, wash.r));
	color *= 1.0 + (wash.g - 0.5) * 0.045 + (wash.b - 0.5) * 0.04;
	float dapple = smoothstep(0.6, 0.72, texture(wash_map, p.xz * 0.028).r) * smoothstep(0.7, 0.95, n.y);
	color = mix(color, vec3(0.93, 0.90, 0.70), dapple * 0.16);
	color += (1.0 - smoothstep(0.2, 0.75, value)) * vec3(0.01, 0.006, 0.028);
	color = pow(max(color, vec3(0.0)), vec3(1.14));
	return mix(color, PAPER, 0.035 + 0.035 * smoothstep(0.62, 0.9, wash.r));
}
