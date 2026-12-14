shader_type spatial;
render_mode world_vertex_coords, specular_disabled;

#include "lighting.gdshaderinc"

uniform float square_size : hint_range(0.1, 10.0, 0.1) = 1.0;
uniform vec3 light_color : source_color = vec3(0.600, 0.593, 0.599);
uniform vec3 dark_color : source_color = vec3(0.538, 0.536, 0.545);

varying vec2 world_xz;

void vertex() {
	world_xz = VERTEX.xz;
}

void fragment() {
	vec2 cell = floor(world_xz / square_size);
	float checker = mod(cell.x + cell.y, 2.0);
	ALBEDO = mix(light_color, dark_color, checker);
	ROUGHNESS = 1.0;
}
