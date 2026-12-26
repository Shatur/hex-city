instance uniform vec3 rest_origin;
instance uniform vec3 hull_center;
instance uniform vec3 hull_size;
instance uniform vec2 front_arch; // Wheel center Z and tire radius, in meters.
instance uniform vec2 rear_arch;

// Vehicle-local XZ offsets, scaled by the part's deformation weight.
instance uniform vec2 front_left_dent;
instance uniform vec2 front_dent;
instance uniform vec2 front_right_dent;
instance uniform vec2 right_dent;
instance uniform vec2 rear_right_dent;
instance uniform vec2 rear_dent;
instance uniform vec2 rear_left_dent;
instance uniform vec2 left_dent;

// Returns how strongly the wheel arch suppresses deformation at this Z position.
float arch_mask(float point_z, vec2 arch) {
	if (arch.y == 0.0)
		return 0.0;

	const float TIRE_MARGIN = 0.04;
	const float ARCH_REACH = 0.4;
	float tire_distance = abs(point_z - arch.x) - arch.y;
	return 1.0 - smoothstep(TIRE_MARGIN, ARCH_REACH, tire_distance);
}

// Interpolate each quadrant between its end, corner, side and fixed center.
vec2 panel_shift(vec2 uv) {
	bool front = uv.y > 0.0;
	bool right = uv.x > 0.0;
	vec2 left_corner = front ? front_left_dent : rear_left_dent;
	vec2 right_corner = front ? front_right_dent : rear_right_dent;
	vec2 corner = right ? right_corner : left_corner;
	vec2 end = front ? front_dent : rear_dent;
	vec2 side = right ? right_dent : left_dent;

	const float SIDE_REACH = 0.65;
	float abs_x = abs(uv.x);
	float abs_y = abs(uv.y);
	float side_weight = abs_x * (1.0 - smoothstep(0.0, SIDE_REACH, abs_y));
	vec2 end_shift = mix(end, corner, abs_x);
	return mix(side * side_weight, end_shift, abs_y * abs_y);
}

// Should be in sync with VehicleDamage.deform_point().
vec3 deform_vertex(vec3 vertex) {
	// Rigid parts and editor previews skip setup, leaving hull_size zero.
	if (hull_size.x == 0.0)
		return vertex;

	vec3 point = vertex + rest_origin;
	vec3 relative = (point - hull_center) / hull_size;
	float height = relative.y + 0.5;

	vec2 uv = relative.xz * 2.0;
	uv = clamp(uv, -1.0, 1.0);
	vec2 xz_shift = panel_shift(uv);

	// Reduce deformation toward the roof and around the tires.
	const float ROOF_STIFFNESS = 0.7;
	xz_shift *= 1.0 - ROOF_STIFFNESS * smoothstep(0.52, 0.97, height);
	float arch = max(arch_mask(point.z, front_arch), arch_mask(point.z, rear_arch));
	xz_shift *= 1.0 - smoothstep(0.33, 0.8, abs(uv.x)) * arch;

	// Inward compression buckles the upper panels behind the impact, leaving the floor flat.
	const float FOLD_POSITION = 0.75;
	const float FOLD_WIDTH = 0.16;
	const float FOLD_STRENGTH = 0.72;
	vec2 compression = max(-xz_shift * uv, vec2(0.0));
	float fold = 1.0 - smoothstep(0.0, FOLD_WIDTH, abs(abs(uv.y) - FOLD_POSITION));
	float lift = dot(compression, vec2(0.12, 0.06 + FOLD_STRENGTH * fold));
	lift *= smoothstep(0.09, 0.53, height);
	return vertex + vec3(xz_shift.x, lift, xz_shift.y);
}

// Reconstruct flat normals in view space, preserving the original facing.
vec3 panel_normal(vec3 position, vec3 original) {
	vec3 n = normalize(cross(dFdx(position), dFdy(position)));
	return dot(n, original) < 0.0 ? -n : n;
}
