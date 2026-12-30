shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, skip_vertex_transform;

uniform mat4 halo_pose = mat4(1.0);
uniform bool aura = false;
varying float ring_mask;
varying float rim;

void vertex() {
	vec3 center = (halo_pose * vec4(0.0, 1.668, -0.01, 1.0)).xyz;
	mat3 pose_rot = mat3(halo_pose);
	mat3 unpose = transpose(pose_rot);
	vec3 p = unpose * (VERTEX - center);
	vec3 n = unpose * NORMAL;
	vec3 lift = pose_rot * vec3(0.0, 0.048, 0.0);
	vec3 origin = (MODELVIEW_MATRIX * vec4(center + lift, 1.0)).xyz;
	float size = length(MODELVIEW_MATRIX[0].xyz);
	mat3 mv_rot = mat3(MODELVIEW_MATRIX) / max(size, 0.0001);
	ring_mask = 1.0 - step(0.06, abs(length(p.xz) - 0.212));
	if (ring_mask > 0.5) {
		vec2 radial = normalize(p.xz);
		vec2 cross_section = vec2((length(p.xz) - 0.212) / 0.032, p.y / 0.015);
		rim = cross_section.x;
		if (aura) {
			p.xz += radial * cross_section.x * 0.030;
			p.y += cross_section.y * 0.018;
		}
		vec3 view_p = mv_rot * (pose_rot * p);
		vec3 view_n = mv_rot * (pose_rot * n);
		vec3 view_up = normalize(mv_rot * (pose_rot * vec3(0.0, 1.0, 0.0)));
		float flat_cam = 1.0 - smoothstep(0.18, 0.48, abs(view_up.z));
		float tilt_a = 0.26 * flat_cam * step(0.55, abs(view_up.y));
		float c = sqrt(max(1.0 - tilt_a * tilt_a, 0.0));
		mat2 tilt = mat2(vec2(c, tilt_a), vec2(-tilt_a, c));
		view_p.yz = tilt * view_p.yz;
		view_n.yz = tilt * view_n.yz;
		VERTEX = origin + size * view_p;
		NORMAL = normalize(view_n);
	} else {
		vec2 anchor = vec2(0.0, 0.154);
		if (abs(p.x) > 0.19) {
			anchor = vec2(sign(p.x) * 0.31, -0.034);
		} else if (abs(p.x) > 0.06) {
			anchor = vec2(sign(p.x) * 0.08, 0.13);
		}
		rim = 1.0 - step(0.001, abs(p.z));
		if (aura) {
			p.xy = anchor + (p.xy - anchor) * 1.95;
		}
		p.xy += origin.xy * p.z / max(-origin.z, 0.001);
		VERTEX = origin + size * (mv_rot * (pose_rot * p));
		NORMAL = normalize(mv_rot * (pose_rot * n));
	}
}

void fragment() {
	float facing = clamp(abs(normalize(NORMAL).z), 0.0, 1.0);
	float profile = mix(1.0 - rim, pow(facing, 1.15), ring_mask);
	float feather = clamp(1.25 * fwidth(profile), 0.08, 0.32);
	float heart = smoothstep(0.12, 0.50, profile);
	vec3 honey = vec3(1.0, 0.855, 0.405);
	vec3 light = mix(honey, vec3(1.0, 0.995, 0.945), heart);
	ALPHA = smoothstep(0.0, feather, profile);
	if (aura) {
		light = mix(vec3(1.0, 0.93, 0.665), honey, profile);
		ALPHA = 0.62 * smoothstep(0.0, 1.0, profile);
	}
	ALBEDO = OUTPUT_IS_SRGB ? light : pow(light, vec3(2.2));
}
