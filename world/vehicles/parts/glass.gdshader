shader_type spatial;
render_mode cull_disabled;

#include "deformation.gdshaderinc"

uniform vec4 glass_color : source_color = vec4(0.05, 0.065, 0.09, 0.61);

instance uniform float crack_damage = 0.0;
instance uniform vec2 crack_origin;
instance uniform float crack_seed;

instance uniform int pane_drop_axis;
instance uniform vec2 pane_center;
instance uniform vec2 pane_size;

varying vec2 pane_position;

vec2 project_pane(vec3 pos) {
	if (pane_drop_axis == 0)
		return pos.zy;
	if (pane_drop_axis == 1)
		return pos.xz;
	return pos.xy;
}

void vertex() {
	// Project before deformation so cracks stay attached to the pane.
	pane_position = project_pane(VERTEX) - crack_origin;
	VERTEX = deform_vertex(VERTEX);
}

vec2 zigzag(vec2 pos) {
	return abs(fract(pos + 0.25) - 0.5) - 0.25;
}

// The main fracture, plus a shorter hairline that branches off
// once the crack grows past the fork.
float crack_ray(vec2 pos, vec2 dir, float reach, float width, float variation) {
	const float TIP_FADE = 0.12;
	float along = dot(pos, dir);
	float across = dot(pos, vec2(-dir.y, dir.x));
	float fade = 1.0 - smoothstep(reach, reach + TIP_FADE, along);

	float main_crack = (1.0 - smoothstep(0.0, width, abs(across))) * fade * step(0.0, along);

	const float BRANCH_SLOPE = 0.6;
	const float HAIRLINE_WIDTH = 0.8;
	float fork = along - mix(0.1, 0.36, variation);
	float slope = variation < 0.5 ? -BRANCH_SLOPE : BRANCH_SLOPE;
	float hairline_distance = abs(across - fork * slope);
	float hairline_profile = 1.0 - smoothstep(0.0, width * HAIRLINE_WIDTH, hairline_distance);
	float hairline = hairline_profile * fade * step(0.0, fork);

	const float HAIRLINE_STRENGTH = 0.6;
	return max(main_crack, hairline * HAIRLINE_STRENGTH);
}

float fractures(vec2 pos) {
	const float WIDTH_PER_PIXEL = 0.65;
	float pixel = max(length(dFdx(pos)), length(dFdy(pos)));
	float width = max(0.009, pixel * WIDTH_PER_PIXEL);

	// Bend the rays into jagged lines at two different scales.
	pos += 0.095 * zigzag(pos.yx * 3.0);
	pos += 0.03 * zigzag(pos.yx * 9.0);

	vec2 center = pane_center - crack_origin;

	// Aim two cracks at each edge, even when the origin is in a corner.
	float strength = 0.0;
	for (int i = 0; i < 8; i++) {
		float variation = fract(sin(crack_seed + float(i)) * 4375.0);
		float edge = i % 4 < 2 ? -0.5 : 0.5;
		float offset = (i % 2 == 0 ? -1.0 : 1.0) * mix(0.08, 0.42, variation);
		vec2 target = center + pane_size * (i < 4 ? vec2(edge, offset) : vec2(offset, edge));
		float distance_to_edge = length(target);
		if (distance_to_edge < 0.001)
			continue;

		vec2 dir = target / distance_to_edge;
		float reach = distance_to_edge * crack_damage;
		strength = max(strength, crack_ray(pos, dir, reach, width, variation));
	}

	return strength * mix(0.62, 0.95, crack_damage);
}

void fragment() {
	float crack_strength = 0.0;
	if (crack_damage > 0.0)
		crack_strength = fractures(pane_position);

	NORMAL = panel_normal(VERTEX, NORMAL);
	ALBEDO = glass_color.rgb;
	ALPHA = mix(glass_color.a, 0.95, crack_strength);
	ROUGHNESS = 0.32;
	EMISSION = vec3(0.94, 0.97, 1.0) * crack_strength;
}
