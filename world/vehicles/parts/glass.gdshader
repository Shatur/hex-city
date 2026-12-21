shader_type spatial;
render_mode cull_disabled;

uniform vec4 glass_color : source_color = vec4(0.05, 0.065, 0.09, 0.61);

instance uniform float crack_damage = 0.0;
instance uniform vec2 crack_offset;
instance uniform int pane_axis;

varying vec2 pane_position;

void vertex() {
	// Project onto the pane's two widest axes without requiring authored UVs.
	if (pane_axis == 0)
		pane_position = VERTEX.zy;
	else if (pane_axis == 1)
		pane_position = VERTEX.xz;
	else
		pane_position = VERTEX.xy;

	pane_position += crack_offset;
}

vec2 cell_point(vec2 cell) {
	vec3 h = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.xx + h.yz) * h.zy);
}

// Distance to the dividing line between the two closest Voronoi sites.
float fracture_distance(vec2 p, float scale) {
	p *= scale;

	vec2 cell = floor(p);
	vec2 local = fract(p);
	vec2 first = vec2(4.0);
	vec2 second = vec2(4.0);

	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 offset = vec2(float(x), float(y));
			vec2 v = offset + cell_point(cell + offset) - local;
			float d = dot(v, v);

			if (d < dot(first, first)) {
				second = first;
				first = v;
			} else if (d < dot(second, second)) {
				second = v;
			}
		}
	}

	vec2 midpoint = (first + second) * 0.5;
	vec2 normal = normalize(second - first);

	return dot(midpoint, normal) / scale;
}

float fractures(vec2 p) {
	// Keep thin cracks visible when zoomed out.
	float pixel = max(length(dFdx(p)), length(dFdy(p)));
	float width = max(0.015, pixel * 0.65);

	// Distort the Voronoi edges to break up straight lines.
	p += 0.024 * abs(fract(p.yx * 7.0) - 0.5);
	p += 0.068 * abs(fract(p.yx * 3.0) - 0.5);

	// Primary fractures.
	float edge = fracture_distance(p, 3.2);
	float line = 1.0 - smoothstep(width * 0.12, width, edge);
	float strength = line * mix(0.38, 0.9, crack_damage);

	if (crack_damage <= 0.35)
		return strength;

	// Secondary fractures.
	float fine = fracture_distance(p, 6.5);
	float branch = 1.0 - smoothstep(0.0, width * 0.78, fine);
	float visibility = smoothstep(0.35, 0.95, crack_damage);

	return max(strength, branch * 0.45 * visibility);
}

void fragment() {
	float glint = 0.0;
	if (crack_damage > 0.0)
		glint = fractures(pane_position);

	ALBEDO = glass_color.rgb;
	ALPHA = mix(glass_color.a, 0.95, glint);
	ROUGHNESS = 0.32;
	EMISSION = vec3(0.94, 0.97, 1.0) * glint;
}
