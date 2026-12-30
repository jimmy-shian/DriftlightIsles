uniform sampler2D am_rockface : repeat_enable, filter_linear_mipmap;
uniform float rock_detail_scale = 1.0;
uniform float mist_floor = 0.0;
uniform vec3 sun_direction = vec3(0.472, 0.643, 0.604);

vec4 rock_print(vec3 uvw, vec3 weights, float mip) {
	vec3 x_face = textureLod(am_rockface, uvw.zy, mip).rgb - 0.5;
	vec3 y_face = textureLod(am_rockface, uvw.xz + vec2(0.26, 0.73), mip).rgb - 0.5;
	vec3 z_face = textureLod(am_rockface, uvw.xy + vec2(0.47, 0.15), mip).rgb - 0.5;
	vec3 slope = vec3(0.0, x_face.g, x_face.r) * weights.x;
	slope += vec3(y_face.r, 0.0, y_face.g) * weights.y;
	slope += vec3(z_face.r, z_face.g, 0.0) * weights.z;
	return vec4(slope * 2.0, dot(vec3(x_face.b, y_face.b, z_face.b), weights));
}

vec3 rock_weights(vec3 base_n) {
	vec3 w = base_n * base_n;
	w *= w;
	w /= dot(w, vec3(1.0));
	return w;
}

float rock_strength(float reach, float pixel) {
	return (1.0 - smoothstep(0.13, 0.40, pixel)) * (1.0 - smoothstep(98.0, 140.0, reach));
}

vec3 rock_pigment(vec3 body, float edge, float split, float paper, float strength) {
	vec3 shaded = body * vec3(0.845, 0.831, 0.991) + vec3(0.025, 0.021, 0.049);
	vec3 sunny = body * vec3(1.044, 1.021, 0.964) + vec3(0.023, 0.019, 0.014);
	body = mix(body, mix(shaded, sunny, split), strength * 0.85);
	float ridge = smoothstep(0.016, 0.29, edge);
	float fissure = smoothstep(0.038, 0.42, -edge);
	body = mix(body, INK, fissure * (0.10 + 0.13 * smoothstep(0.24, 0.75, paper)));
	body = mix(body, vec3(0.935, 0.905, 0.845), ridge * (0.034 + split * 0.048));
	return body;
}

vec3 rock_wall_facet(vec3 earth, vec3 p, vec3 n, float reach, float pixel, float paper, vec3 local_sun) {
	float strength = rock_strength(reach, pixel);
	if (strength <= 0.001) {
		return earth;
	}
	float lod = max(0.0, log2(pixel * (512.0 / 17.3)));
	vec4 stroke = rock_print(p / 17.3, rock_weights(n), lod) * strength;
	vec3 lean = stroke.xyz - n * dot(stroke.xyz, n);
	float split = smoothstep(0.18, 0.49, dot(normalize(n - lean), local_sun) + (paper - 0.5) * 0.09);
	return rock_pigment(earth, stroke.w, split, paper, strength);
}

vec3 rock_wash(vec3 rock, vec3 p, vec3 base_n, float reach, float pixel, float fine, out vec3 cut_n) {
	vec3 w = rock_weights(base_n);
	float slope = 1.0 - smoothstep(0.69, 0.97, abs(base_n.y));
	float warm = smoothstep(0.05, 0.16, rock.r - rock.b);
	float paper = land_noise(p.xz * 0.38 + p.y * vec2(0.19, 0.31));
	float value = dot(rock, vec3(0.299, 0.587, 0.114)) * 0.75 + 0.077;
	value += (paper - 0.5) * 0.054 - (1.0 - smoothstep(-0.75, 0.05, base_n.y)) * 0.13;
	vec3 body = mix(land_cool(value), land_warm(value), warm);
	body = far_rock_wash(body, p, base_n, warm, reach);
	float near_wash = cliff_detail(reach);
	if (near_wash > 0.0) {
		vec3 sheet = p * vec3(0.095, 0.105, 0.095);
		float dye_lod = max(0.0, log2(pixel * 0.10 * float(textureSize(wc_sandstone, 0).x)));
		vec3 dye = textureLod(wc_sandstone, sheet.zy, dye_lod).rgb * w.x;
		dye += textureLod(wc_sandstone, sheet.xz, dye_lod).rgb * w.y;
		dye += textureLod(wc_sandstone, sheet.xy, dye_lod).rgb * w.z;
		body = mix(body, wc_tint(body, dye, vec3(0.7842, 0.7133, 0.6334), 1.05, warm * 0.29), near_wash * 0.54);
	}
	float strength = rock_strength(reach, pixel);
	float detail = (1.0 - smoothstep(0.043, 0.15, pixel)) * (1.0 - smoothstep(65.0, 90.0, reach));
	vec4 stroke = vec4(0.0);
	if (strength > 0.001) {
		float lod = log2(pixel * (512.0 / 17.3));
		vec3 bend = vec3(paper - 0.5, fine - 0.5, paper - 0.5) * vec3(0.49, 0.34, -0.47);
		bend += vec3(p.z, p.x, p.y) * vec3(0.24, 0.16, -0.11);
		stroke = rock_print((p + bend) / 17.3, w, max(lod, 0.0));
		if (rock_detail_scale > 0.01 && detail > 0.001) {
			stroke += rock_print(p / 4.91 + vec3(0.46, 0.57, 0.21), w, max(lod + 1.82, 0.0)) * detail * 0.42 * clamp(rock_detail_scale, 0.0, 1.0);
		}
	}
	stroke *= strength;
	vec3 lean = stroke.xyz - base_n * dot(stroke.xyz, base_n);
	cut_n = normalize(base_n - lean * (0.48 + 0.78 * slope));
	float d = dot(cut_n, sun_direction);
	float split = smoothstep(0.18, 0.49, d + (fine - 0.5) * 0.10 + (paper - 0.5) * 0.09);
	body = rock_pigment(body, stroke.w, split, paper, strength);
	float green = smoothstep(0.42, 0.71, base_n.y + (paper - 0.5) * 0.42 + lean.y * 0.16);
	float pad = green * smoothstep(0.23, 0.68, paper + (fine - 0.5) * 0.46) * strength;
	body = mix(body, mix(vec3(0.47, 0.54, 0.42), vec3(0.74, 0.78, 0.53), split), pad * 0.83);
	float height = max(0.0, p.y - mist_floor);
	float bounce = exp(-height / 2.8) * (1.0 - 0.65 * split) * slope;
	body += vec3(0.088, 0.057, 0.023) * bounce;
	float veil = exp(-height / 5.7) * smoothstep(6.0, 42.0, reach);
	return mix(body, haze_color, 0.13 * veil);
}
