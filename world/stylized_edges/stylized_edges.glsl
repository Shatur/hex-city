#[compute]
#version 450
#extension GL_EXT_samplerless_texture_functions : require

// Compares depth and surface normals across neighboring
// pixels to darken silhouettes and brighten edges.

layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0, rgba16f) uniform image2D scene_color;
layout(set = 0, binding = 1) uniform texture2D scene_depth;
layout(set = 0, binding = 2) uniform texture2D scene_normals;

layout(push_constant, std430) uniform Parameters {
	mat4 inverse_projection;
	vec4 outline;
	vec4 highlight;
	float depth_threshold;
	float normal_threshold;
	vec2 padding;
} params;

vec3 view_position(ivec2 pixel) {
	vec2 uv = (vec2(pixel) + 0.5) / vec2(imageSize(scene_color));
	float depth = texelFetch(scene_depth, pixel, 0).r;
	vec4 position = params.inverse_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	return position.xyz / position.w;
}

vec3 view_normal(ivec2 pixel) {
	return normalize(texelFetch(scene_normals, pixel, 0).xyz * 2.0 - 1.0);
}

void main() {
	ivec2 pixel = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = imageSize(scene_color);
	if (any(greaterThanEqual(pixel, size)) || texelFetch(scene_depth, pixel, 0).r == 0.0) {
		return;
	}

	const ivec2 offsets[] = ivec2[](ivec2(-1, 0), ivec2(1, 0), ivec2(0, -1), ivec2(0, 1));
	vec3 position = view_position(pixel);
	vec3 normal = view_normal(pixel);
	bvec4 silhouette = bvec4(false);
	bool highlight = false;
	for (int i = 0; i < 4; i++) {
		ivec2 neighbor = clamp(pixel + offsets[i], ivec2(0), size - 1);
		vec3 delta = view_position(neighbor) - position;
		vec3 other = view_normal(neighbor);

		// Measure separation along the surface normals to avoid false edges on slopes.
		float gap = max(abs(dot(normal, delta)), abs(dot(other, delta)));
		if (gap > params.depth_threshold) {
			silhouette[i] = delta.z < 0.0;
			continue;
		}

		// Highlight only one side of each edge, favoring upward-facing surfaces.
		float turn = 1.0 - dot(normal, other);
		if (turn > params.normal_threshold && dot(normal - other, vec3(0.4, 1.0, 0.0)) > 0.0) {
			highlight = true;
		}

		// Detect small steps between parallel surfaces that normal-based edge detection misses.
		if (turn < 0.01 && dot(normal, delta) < -0.25 * params.depth_threshold) {
			highlight = true;
		}
	}

	if (!any(silhouette) && !highlight) {
		return;
	}

	vec4 edge = any(silhouette) ? params.outline : params.highlight;
	if (all(silhouette.xy) || all(silhouette.zw)) {
		// Soften outlines on one-pixel-wide features to preserve their color.
		edge.a *= 0.65;
	}

	vec4 color = imageLoad(scene_color, pixel);
	if (!any(silhouette)) {
		// Limit highlights relative to the surface color so dark details don't turn white.
		edge.rgb = min(edge.rgb, color.rgb * 2.0);
	}

	color.rgb = mix(color.rgb, edge.rgb, edge.a);
	imageStore(scene_color, pixel, color);
}
