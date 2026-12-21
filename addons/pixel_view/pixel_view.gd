@tool
class_name PixelView
extends SubViewportContainer

## View axes in world space.
const BASIS := Basis(Vector3.UP, deg_to_rad(-45.0)) * Basis(Vector3.RIGHT, deg_to_rad(-30.0))

## Width of a 1×1 ground tile in render pixels.
const TILE_WIDTH := 24.0

# At 45 degree yaw, a unit square's diagonal becomes its width on screen.
const WORLD_UNITS_PER_PIXEL := sqrt(2.0) / TILE_WIDTH

var _center_offset: Vector2

@onready var viewport: SubViewport = $SubViewport
@onready var camera_rig: Node3D = $SubViewport/CameraRig
@onready var _camera: Camera3D = $SubViewport/CameraRig/Camera


func _ready() -> void:
	camera_rig.basis = BASIS

	if Engine.is_editor_hint():
		# Driven by the dock.
		set_process(false)
		return

	get_window().size_changed.connect(_fit_window)
	_fit_window()


func _process(_delta: float) -> void:
	# The camera_rig position is controlled externally via RemoteTransform3D.
	# Since the player moves in _physics_process() and Godot flushes these notifications
	# before _process(), we can rely on the camera position being up to date.
	snap_camera()


func snap_camera() -> void:
	var offset := _camera_snap_offset(_camera.global_position)
	_camera.h_offset = offset.x
	_camera.v_offset = offset.y

	# Since this makes camera movement less smooth, compensate by shifting the viewport
	# using the display pixels.
	var correction := Vector2(offset.x, -offset.y) / WORLD_UNITS_PER_PIXEL
	position = (_center_offset + correction * stretch_shrink).round() * scale


func _fit_window() -> void:
	var window := get_window()
	var screen_size := Vector2(window.size)
	if screen_size.y <= 0.0:
		return

	# At runtime game automatically scales the canvas to fit the window.
	# Cancel Godot's automatic canvas scaling so we can control pixel scaling ourselves.
	scale = Vector2.ONE / window.get_stretch_transform().get_scale()
	fit_view(screen_size)


func fit_view(screen_size: Vector2) -> void:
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


## Returns the offset to the nearest grid point in camera space.
static func _camera_snap_offset(world_position: Vector3) -> Vector2:
	var position := world_position * BASIS
	var xy := Vector2(position.x, position.y)
	return xy.snappedf(WORLD_UNITS_PER_PIXEL) - xy


## Returns the offset to the nearest grid point in world space.
static func world_snap_offset(world_position: Vector3) -> Vector3:
	var offset := _camera_snap_offset(world_position)
	return BASIS * Vector3(offset.x, offset.y, 0.0)
