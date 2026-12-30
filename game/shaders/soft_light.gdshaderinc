const vec3 INK = vec3(0.335, 0.265, 0.215);
const vec3 CREAM = vec3(1.060, 1.030, 0.965);

uniform vec3 ambient_linear = vec3(0.47, 0.5, 0.6);
uniform vec3 haze_color : source_color = vec3(0.863, 0.914, 0.925);

vec3 to_display(vec3 c) {
	return mix(1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, c * 12.92, lessThan(c, vec3(0.0031308)));
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

vec3 soft_sun(vec3 normal, vec3 light, vec3 light_color, float attenuation) {
	vec3 sun = light_color / PI * clamp(dot(normal, light), 0.0, 1.0) * attenuation;
	return to_linear(to_display(ambient_linear + sun) - to_display(ambient_linear));
}

vec3 scaled_normal(mat4 model, vec3 normal) {
	vec3 square = vec3(dot(model[0].xyz, model[0].xyz), dot(model[1].xyz, model[1].xyz), dot(model[2].xyz, model[2].xyz));
	return normalize(mat3(model) * (normal / square));
}

vec3 soft_rim(vec3 color, vec3 normal, vec3 view, float reach) {
	float edge = 1.0 - smoothstep(0.0, 0.6, abs(dot(normalize(normal), normalize(view))));
	float near = 1.0 - smoothstep(22.0, 60.0, reach);
	color *= mix(vec3(1.0), vec3(0.80, 0.70, 0.62), smoothstep(0.45, 0.95, edge) * near * 0.55);
	return mix(color, haze_color, edge * edge * 0.30 * smoothstep(30.0, 160.0, reach));
}
