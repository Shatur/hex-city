shader_type spatial;
render_mode cull_disabled;

#include "deformation.gdshaderinc"

uniform vec4 glass_color : source_color = vec4(0.05, 0.065, 0.09, 0.61);

instance uniform float crack_seed = -1.0; // Negative while intact.
instance uniform vec3 pane_center;
instance uniform vec3 pane_size = vec3(1.0);

varying vec2 pane_position;

// Discards the shortest axis and normalizes the other 2 to make cracks
// fill the entire pane.
vec2 project_pane(vec3 vertex) {
	vec3 offset = vertex - pane_center;
	if (pane_size.x < min(pane_size.y, pane_size.z))
		return offset.zy / pane_size.zy;
	if (pane_size.y < pane_size.z)
		return offset.xz / pane_size.xz;
	return offset.xy / pane_size.xy;
}

void vertex() {
	// Project before deformation so cracks stay attached to the pane.
	pane_position = project_pane(VERTEX);
	VERTEX = deform_vertex(VERTEX);
}

vec2 zigzag(vec2 pos) {
	return abs(fract(pos + 0.25) - 0.5) - 0.25;
}

vec4 random4(float seed) {
	return fract(sin(seed + vec4(0.0, 11.0, 22.0, 33.0)) * 4375.0);
}

const float RAYS = 10.0;
const float SECTOR_ANGLE = TAU / RAYS;

float primary_cracks(float radius, float across, float width) {
	// The nearer sector boundary is the closest ray.
	float angle = min(across, 1.0 - across) * SECTOR_ANGLE;
	float ray_distance = radius * sin(angle);
	return 1.0 - smoothstep(0.0, width, ray_distance);
}

float secondary_cracks(float radius, float across, float sector_index, float width) {
	// Vary the endpoints independently in each sector to avoid concentric rings.
	vec4 random = random4(crack_seed + sector_index);
	float inner_weight = mix(random.x, random.y, across);
	float outer_weight = mix(random.z, random.w, across);
	float inner = mix(0.12, 0.3, inner_weight);
	float outer = mix(0.32, 0.54, outer_weight);
	float web_distance = min(abs(radius - inner), abs(radius - outer));
	return 1.0 - smoothstep(0.0, width, web_distance);
}

// Draws a spiderweb using polar coordinates.
//
// The angle tells us which 2 primary cracks we're between.
// Secondary cracks connect them at varying distances from the center.
float fractures(vec2 pos) {
	// Cap the width so cracks don't merge when viewed edge-on.
	const float WIDTH_PER_PIXEL = 0.48;
	float pixel = max(length(dFdx(pos)), length(dFdy(pos)));
	float width = clamp(pixel * WIDTH_PER_PIXEL, 0.008, 0.04);

	// Move the crack origin slightly away from the pane center.
	pos -= 0.1 * vec2(cos(crack_seed), sin(crack_seed));

	// Combine large and small bends to make the cracks look irregular.
	pos += 0.12 * zigzag(pos.yx * 3.0);
	pos += 0.04 * zigzag(pos.yx * 9.0);

	float radius = length(pos);
	float sector = (atan(pos.y, pos.x) - crack_seed) / SECTOR_ANGLE;
	float sector_index = mod(floor(sector), RAYS);
	float across = fract(sector);

	float ray = primary_cracks(radius, across, width);
	float web = secondary_cracks(radius, across, sector_index, width);
	return max(ray, 0.65 * web);
}

void fragment() {
	float crack_strength = 0.0;
	if (crack_seed >= 0.0)
		crack_strength = fractures(pane_position);

	NORMAL = panel_normal(VERTEX, NORMAL);
	ALBEDO = glass_color.rgb;
	ALPHA = mix(glass_color.a, 0.95, crack_strength);
	ROUGHNESS = 0.32;
	EMISSION = vec3(0.94, 0.97, 1.0) * crack_strength;
}
