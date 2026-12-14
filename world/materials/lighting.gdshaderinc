// Pixel art lighting.
// Uses 3 brightness levels instead of a smooth gradient.

float light_band(float facing) {
	if (facing < 0.2) {
		return 0.0;
	}
	if (facing < 0.7) {
		return 0.5;
	}
	return 1.0;
}

void light() {
	if (LIGHT_IS_AREA) {
		// Area lights have no single light direction, so use Godot's diffuse multiplier.
		DIFFUSE_LIGHT += LIGHT_AREA_DIFFUSE_MULTIPLIER * ATTENUATION * LIGHT_COLOR;
	} else {
		float facing = dot(NORMAL, LIGHT);
		float brightness = light_band(facing);

		// Keep sun and moon shadows sharp, but let local lights fade with distance.
		float visibility = LIGHT_IS_DIRECTIONAL ? step(0.5, ATTENUATION) : ATTENUATION;
		DIFFUSE_LIGHT += brightness * visibility * LIGHT_COLOR / PI;
	}
}
