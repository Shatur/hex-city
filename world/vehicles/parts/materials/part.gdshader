shader_type spatial;
render_mode specular_disabled;

#include "res://world/materials/lighting.gdshaderinc"
#include "deformation.gdshaderinc"

// Use alpha channel as the weight for the tint instead of transparency.
instance uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	VERTEX = deform_vertex(VERTEX);
}

void fragment() {
	NORMAL = panel_normal(VERTEX, NORMAL);
	ALBEDO = COLOR.rgb * mix(vec3(1.0), tint.rgb, COLOR.a);
}
