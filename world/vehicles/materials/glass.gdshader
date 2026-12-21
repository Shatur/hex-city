shader_type spatial;
render_mode cull_disabled;

uniform vec4 glass_color : source_color = vec4(0.05, 0.065, 0.09, 0.61);

void fragment() {
	ALBEDO = glass_color.rgb;
	ALPHA = glass_color.a;
	ROUGHNESS = 0.32;
}
