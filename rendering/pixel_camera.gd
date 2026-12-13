class_name PixelCamera
extends Camera3D


## Snap to whole render pixels and return the viewport correction in render pixels.
func snap_to_pixels(world_units_per_pixel: float) -> Vector2:
	var camera_position := global_position * global_basis.orthonormalized()
	h_offset = snappedf(camera_position.x, world_units_per_pixel) - camera_position.x
	v_offset = snappedf(camera_position.y, world_units_per_pixel) - camera_position.y
	return Vector2(h_offset, -v_offset) / world_units_per_pixel
