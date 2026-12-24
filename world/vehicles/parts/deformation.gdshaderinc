instance uniform vec4 rest_origin_weight = vec4(0.0);
instance uniform vec3 hull_center;
instance uniform vec3 hull_size;
instance uniform vec2 front_arch; // Wheel center Z and tire radius, in meters.
instance uniform vec2 rear_arch;

// Vehicle-local XZ offsets, paired left to right or front to rear.
instance uniform vec4 front_corners;
instance uniform vec4 rear_corners;
instance uniform vec4 end_dents;
instance uniform vec4 side_dents;

float arch_mask(float z, vec2 arch) {
	if (arch.y == 0.0)
		return 0.0;

	const float TIRE_MARGIN = 0.04;
	const float ARCH_REACH = 0.4;
	float clearance = abs(z - arch.x) - arch.y;
	return 1.0 - smoothstep(TIRE_MARGIN, ARCH_REACH, clearance);
}

// Interpolate each quadrant between its end, corner, side and fixed center.
vec2 panel_shift(vec2 uv) {
	bool front = uv.y > 0.0;
	bool right = uv.x > 0.0;
	vec4 corners = front ? front_corners : rear_corners;
	vec2 corner = right ? corners.zw : corners.xy;
	vec2 end = front ? end_dents.xy : end_dents.zw;
	vec2 side = right ? side_dents.zw : side_dents.xy;

	float abs_x = abs(uv.x);
	float abs_y = abs(uv.y);
	const float SIDE_REACH = 0.65;
	float side_weight = abs_x * (1.0 - smoothstep(0.0, SIDE_REACH, abs_y));
	return mix(side * side_weight, mix(end, corner, abs_x), abs_y * abs_y);
}

vec3 deform_vertex(vec3 vertex) {
	// Rigid parts and editor previews skip setup, so the weight is zero.
	if (rest_origin_weight.w == 0.0)
		return vertex;

	vec3 p = vertex + rest_origin_weight.xyz;
	vec3 relative = (p - hull_center) / hull_size;
	vec2 uv = clamp(2.0 * relative.xz, -1.0, 1.0);
	float height = relative.y + 0.5;
	vec2 xz_shift = panel_shift(uv) * rest_origin_weight.w;

	// Stiffen the cabin and keep the arch lips clear of the tires.
	const float ROOF_STIFFNESS = 0.7;
	xz_shift *= 1.0 - ROOF_STIFFNESS * smoothstep(0.52, 0.97, height);
	float arch = max(arch_mask(p.z, front_arch), arch_mask(p.z, rear_arch));
	xz_shift *= 1.0 - smoothstep(0.33, 0.8, abs(uv.x)) * arch;

	// Inward compression buckles the upper panels behind the impact, leaving the floor flat.
	const float FOLD_POSITION = 0.75;
	const float FOLD_WIDTH = 0.16;
	const float FOLD_STRENGTH = 0.72;
	vec2 compression = max(vec2(0.0), -xz_shift * uv);
	float fold = 1.0 - smoothstep(0.0, FOLD_WIDTH, abs(abs(uv.y) - FOLD_POSITION));
	float lift = dot(compression, vec2(0.12, 0.06 + FOLD_STRENGTH * fold));
	return vertex + vec3(xz_shift.x, lift * smoothstep(0.09, 0.53, height), xz_shift.y);
}

// Reconstruct flat normals in view space, preserving the original facing.
vec3 panel_normal(vec3 position, vec3 original) {
	vec3 n = normalize(cross(dFdx(position), dFdy(position)));
	return dot(n, original) < 0.0 ? -n : n;
}
