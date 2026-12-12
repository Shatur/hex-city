extends SubViewportContainer

const TARGET_RENDER_HEIGHT := 360.0

var _center_offset: Vector2

@onready var _window := get_window()
@onready var _viewport: SubViewport = $SubViewport
@onready var _camera := _viewport.get_camera_3d()


func _ready() -> void:
	_window.size_changed.connect(_update_layout)
	_update_layout()


func _process(_delta: float) -> void:
	var correction := _snap_camera() * stretch_shrink
	position = (_center_offset + correction).round() * scale


func _update_layout() -> void:
	var screen_size := Vector2(_window.size)
	if screen_size.y <= 0.0:
		return

	# Work in display pixels regardless of the root canvas stretch.
	scale = Vector2.ONE / _window.get_stretch_transform().get_scale()

	# Pick the nearest integer scale.
	stretch_shrink = maxi(1, roundi(screen_size.y / TARGET_RENDER_HEIGHT))

	var visible_size := screen_size / stretch_shrink
	# Render one extra pixel on each side so shifting the image doesn't expose gaps.
	size = (visible_size.ceil() + Vector2(2, 2)) * stretch_shrink
	_center_offset = (screen_size - size) / 2


func _snap_camera() -> Vector2:
	var pixel_size := _camera.size / _viewport.size.y
	var camera_position := _camera.global_basis.orthonormalized().transposed() * _camera.global_position
	_camera.h_offset = snappedf(camera_position.x, pixel_size) - camera_position.x
	_camera.v_offset = snappedf(camera_position.y, pixel_size) - camera_position.y

	# Convert the correction to render pixels, where Y points down.
	return Vector2(_camera.h_offset, -_camera.v_offset) / pixel_size
