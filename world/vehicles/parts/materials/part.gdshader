shader_type spatial;
render_mode specular_disabled;

#include "res://world/materials/lighting.gdshaderinc"
#include "deformation.gdshaderinc"

// Use alpha channel as the weight for the tint instead of transparency.
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform bool burnt = false;

void vertex() {
	VERTEX = deform_vertex(VERTEX);
}

void fragment() {
	NORMAL = panel_normal(VERTEX, NORMAL);
	ALBEDO = COLOR.rgb * mix(vec3(1.0), tint.rgb, COLOR.a);
	if (burnt) {
		// Weights from https://en.wikipedia.org/wiki/Relative_luminance
		const vec3 LUMINANCE_WEIGHTS = vec3(0.2126, 0.7152, 0.0722);
		const float SATURATION = 0.1;
		const float BRIGHTNESS = 0.12;
		float luminance = dot(ALBEDO, LUMINANCE_WEIGHTS);
		ALBEDO = mix(vec3(luminance), ALBEDO, SATURATION) * BRIGHTNESS;
	}
}
