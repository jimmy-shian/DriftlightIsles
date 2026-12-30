shader_type spatial;
render_mode specular_disabled;

#include "res://shaders/soft_light.gdshaderinc"
#include "res://shaders/paint.gdshaderinc"
#include "res://shaders/paint_land.gdshaderinc"
#include "res://shaders/rock_facet.gdshaderinc"

varying vec3 island_position;
varying vec3 island_normal;

void vertex() {
	float underside = 1.0 - smoothstep(-0.86, -0.32, NORMAL.y);
	float split = 1.0 - smoothstep(0.03, 0.52, abs(NORMAL.y));
	float shelf = land_noise(VERTEX.xz * 0.48 + VERTEX.y * vec2(0.23, 0.16));
	float chip = land_noise(VERTEX.zx * 1.17 - VERTEX.y * vec2(0.38, 0.69));
	VERTEX.y -= underside * (0.12 * shelf + 0.06 * chip);
	VERTEX.xz += vec2(0.075, -0.065) * split * (shelf + chip - 1.0);
	island_position = VERTEX;
	island_normal = NORMAL;
}

void fragment() {
	vec3 p = island_position;
	vec3 n = normalize(island_normal);
	float reach = length(VERTEX);
	vec3 wash = wash_at(p * 1.75, n);
	float grain = dot(wash, vec3(0.50, 0.34, 0.16)) - 0.5;
	float slope = smoothstep(0.14, 0.91, n.y + grain * 0.36);
	float grass = smoothstep(0.02, 0.74, COLOR.a + grain * 0.35) * slope;
	float shelf = land_noise(p.xz * 0.11 + 6.2);
	float bed = land_noise(vec2(dot(p.xz, vec2(0.13, 0.21)), p.y * 0.52 + shelf));
	float tone = 0.45 + 0.15 * (bed - 0.5) + 0.17 * grain + n.y * 0.066;
	vec3 earth = mix(land_warm(tone), land_cool(tone - 0.026), smoothstep(0.04, 0.98, COLOR.b));
	earth = mix(earth, land_sand(0.63 + grain * 0.32), COLOR.g);
	vec3 hillside = p + vec3(0.31, 0.0, -0.26) * p.y;
	vec3 meadow = land_ground(vec3(0.46, 0.59, 0.39) + grain * 0.14, hillside, n);
	float wall = 1.0 - smoothstep(0.26, 0.82, abs(n.y));
	float strata = land_noise(vec2(dot(p.xz, vec2(0.37, -0.29)), p.y * 1.05 + shelf * 2.8 + grain * 0.6));
	float ledge = mix(0.5, smoothstep(0.39, 0.67, strata + grain * 0.24), 0.65 * cliff_detail(reach));
	earth = mix(earth, land_warm(0.51 + 0.19 * ledge), (0.24 + wall * 0.22) * (1.0 - grass));
	earth *= 0.93 + 0.14 * ledge;
	float moss = wall * smoothstep(0.18, 0.76, COLOR.a + grain * 0.58) * smoothstep(0.31, 0.73, bed + grain);
	earth = mix(earth, vec3(0.55, 0.61, 0.43), moss * 0.68);
	earth = wc_cliff(earth, p, n, 1.0 - smoothstep(0.04, 0.98, COLOR.b), reach);
	vec3 footprint = fwidth(p);
	float pixel = max(0.0001, max(footprint.x, max(footprint.y, footprint.z)));
	if (wall > 0.05 && grass < 0.9) {
		vec3 local_sun = normalize(transpose(mat3(MODEL_MATRIX)) * sun_direction);
		vec3 facet = rock_wall_facet(earth, p, n, reach, pixel, bed, local_sun);
		float rock_mask = smoothstep(0.05, 1.0, wall) * (1.0 - COLOR.g) * (1.0 - moss);
		earth = mix(earth, facet, rock_mask * (1.0 - smoothstep(0.6, 0.9, grass)));
	}
	vec3 body = mix(earth, meadow, grass);
	body *= (1.0 + grain * 0.23) * land_under(p.y * 1.65 + (shelf - 0.5) * 4.0);
	float rim = (1.0 - grass) * (1.0 - smoothstep(0.45, 0.85, abs(n.y)));
	ALBEDO = land_rim(body, NORMAL, VIEW, reach, rim * 0.10);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	DIFFUSE_LIGHT += soft_sun(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION);
}
