shader_type spatial;
render_mode specular_disabled, skip_vertex_transform;

#include "res://world/materials/lighting.gdshaderinc"

// Colors used throughout a particle's life.
uniform sampler2D palette : source_color, filter_nearest, repeat_disable;

// Shifts the palette position.
//
// A negative offset keeps the first palette color visible for longer.
uniform float palette_offset = -0.22;

// Colors before this point are self-lit.
uniform float emission_cutoff : hint_range(0.0, 1.0) = 0.0;

varying float age;

// Points from the center of the puff toward the larger side circle as it rotates.
varying vec2 curl;

void vertex() {
	// Face the camera without losing the particle's animated scale.
	vec2 size = vec2(length(MODELVIEW_MATRIX[0].xyz), length(MODELVIEW_MATRIX[1].xyz));
	VERTEX = MODELVIEW_MATRIX[3].xyz + vec3(VERTEX.xy * size, 0.0);

	// Light the smoke from above, independently of the billboard's orientation.
	NORMAL = VIEW_MATRIX[1].xyz;

	// https://docs.godotengine.org/en/latest/tutorials/shaders/shader_reference/spatial_shader.html#vertex-built-ins
	float rotation_angle = INSTANCE_CUSTOM.x;
	float elapsed_fraction = INSTANCE_CUSTOM.y;
	float current_frame = INSTANCE_CUSTOM.z;
	float lifetime_multiplier = INSTANCE_CUSTOM.w;

	age = elapsed_fraction / lifetime_multiplier;

	// In the material anim_offset_max = 1 gives each particle a random starting frame.
	// But we use it as an RNG to vary colors (the animation speed is set to 0 anyway).
	const float MAX_AGE_OFFSET = 0.15;
	age += (current_frame * 2.0 - 1.0) * MAX_AGE_OFFSET;

	curl = vec2(cos(rotation_angle), sin(rotation_angle));
}

void fragment() {
	const float CENTER_RADIUS = 0.72;
	const float LARGE_CIRCLE_RADIUS = 0.48;
	const float SMALL_CIRCLE_RADIUS = 0.39;
	const float LARGE_CIRCLE_OFFSET = 0.5;
	const float SMALL_CIRCLE_OFFSET = 0.58;
	vec2 centered_uv = UV * 2.0 - 1.0;
	vec2 large_circle = curl * LARGE_CIRCLE_OFFSET;
	vec2 small_circle = vec2(-curl.y, curl.x) * SMALL_CIRCLE_OFFSET;
	float puff = length(centered_uv) - CENTER_RADIUS;
	puff = min(puff, length(centered_uv - large_circle) - LARGE_CIRCLE_RADIUS);
	puff = min(puff, length(centered_uv - small_circle) - SMALL_CIRCLE_RADIUS);

	// Move the center of the color gradient in a circle.
	// Shift its path downward so hotter colors tend to stay near the bottom.
	const float GRADIENT_ORBIT_RADIUS = 0.8;
	const float GRADIENT_DOWN_SHIFT = 0.32;
	vec2 gradient_center = vec2(0.0, GRADIENT_DOWN_SHIFT) - curl * GRADIENT_ORBIT_RADIUS;
	float gradient_distance = distance(centered_uv, gradient_center);

	const float ROTATION_INFLUENCE = 0.14;
	const float DISTANCE_INFLUENCE = 0.22;
	float progression = age - ROTATION_INFLUENCE * curl.y + DISTANCE_INFLUENCE * gradient_distance;
	float palette_position = clamp(progression + palette_offset, 0.0, 1.0);
	vec4 color = texture(palette, vec2(palette_position, 0.5));

	if (palette_position < emission_cutoff) {
		ALBEDO = vec3(0.0);
		EMISSION = color.rgb;
	} else {
		ALBEDO = color.rgb;
	}
	ALPHA = color.a * step(puff, 0.0);
}
