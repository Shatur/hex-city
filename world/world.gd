extends SubViewportContainer

## Width of a 1×1 ground tile in render pixels
const TILE_WIDTH := 24.0

# At 45 degree yaw, a unit square's diagonal becomes its width on screen.
const WORLD_UNITS_PER_PIXEL := sqrt(2.0) / TILE_WIDTH

var _center_offset: Vector2

@onready var _window := get_window()
@onready var _camera: Camera3D = $SubViewport.get_camera_3d()


func _ready() -> void:
	_window.size_changed.connect(_update_layout)
	_update_layout()


func _process(_delta: float) -> void:
	# Snap the camera to whole render pixels to prevent shimmering.
	var camera_position := _camera.global_position * _camera.global_basis.orthonormalized()
	_camera.h_offset = snappedf(camera_position.x, WORLD_UNITS_PER_PIXEL) - camera_position.x
	_camera.v_offset = snappedf(camera_position.y, WORLD_UNITS_PER_PIXEL) - camera_position.y

	# Since this makes camera movement less smooth, compensate by shifting the viewport
	# using the display pixels.
	var correction := Vector2(_camera.h_offset, -_camera.v_offset) / WORLD_UNITS_PER_PIXEL
	position = (_center_offset + correction * stretch_shrink).round() * scale


func _update_layout() -> void:
	var screen_size := Vector2(_window.size)
	if screen_size.y <= 0.0:
		return

	# Work in display pixels regardless of the root canvas stretch.
	scale = Vector2.ONE / _window.get_stretch_transform().get_scale()

	# Pick the nearest integer scale.
	const TARGET_RENDER_HEIGHT := 360.0 # 640x360 for 16:9
	stretch_shrink = maxi(1, roundi(screen_size.y / TARGET_RENDER_HEIGHT))

	# Round up to even dimensions to prevent grid edges from shimmering during movement.
	var visible_size := screen_size / stretch_shrink
	var render_size := (visible_size / 2.0).ceil() * 2.0
	# Add one extra pixel on each side to prevent gaps when the camera snaps.
	render_size += Vector2(2, 2)

	size = render_size * stretch_shrink
	_center_offset = (screen_size - size) / 2
	_camera.size = render_size.y * WORLD_UNITS_PER_PIXEL
