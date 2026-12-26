shader_type spatial;
render_mode specular_disabled;

#include "lighting.gdshaderinc"

instance uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	// TODO: Remove tint once we get rid from the temp CSG houses.
	ALBEDO = COLOR.rgb * mix(vec3(1.0), tint.rgb, COLOR.a);
}
