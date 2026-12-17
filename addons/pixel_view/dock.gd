@tool
class_name PixelViewDock
extends EditorDock
## A preview for the editor to show the 3D world will look in the game.

@export var focus_group: ButtonGroup

## Camera of the viewport the user last interacted with.
var editor_camera: Camera3D

@onready var _follow_editor: Button = %FollowEditor
@onready var _follow_selection: Button = %FollowSelection
@onready var _fixed: Button = %Fixed

@onready var _frame: Control = %Frame
@onready var _view: PixelView = %PixelView


func _ready() -> void:
	if is_part_of_edited_scene():
		set_process(false)
		return

	_view.viewport.world_3d = EditorInterface.get_editor_viewport_3d().find_world_3d()
	_frame.custom_minimum_size *= EditorInterface.get_editor_scale()

	_update_icons()
	_fit_preview()


func _update_icons() -> void:
	# Theme changes are also emitted when entering the tree, before @onready.
	if not is_node_ready() or is_part_of_edited_scene():
		return

	_follow_editor.icon = get_theme_icon("CenterView", "EditorIcons")
	_follow_selection.icon = get_theme_icon("ToolSelect", "EditorIcons")
	_fixed.icon = get_theme_icon("LockViewport", "EditorIcons")


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return

	var target := _view.camera_rig.position
	match focus_group.get_pressed_button():
		_follow_editor:
			if not editor_camera:
				# Use the first viewport if the user didn't interact with any viewport yet.
				editor_camera = EditorInterface.get_editor_viewport_3d().get_camera_3d()

			var camera_transform := editor_camera.get_camera_transform()
			var ground: Variant = Plane.PLANE_XZ.intersects_ray(
				camera_transform.origin,
				-camera_transform.basis.z,
			)
			if ground != null:
				target = ground
		_follow_selection:
			var center: Vector3
			var count: int
			for selected in EditorInterface.get_selection().get_top_selected_nodes():
				var node := selected as Node3D
				if node and node.is_inside_tree():
					center += node.global_position
					count += 1

			if count:
				target = center / count

	if target != _view.camera_rig.position:
		_view.camera_rig.position = target
		_view.snap_camera()


func _fit_preview() -> void:
	# Frame can resize to its minimum size before @onready.
	if not is_node_ready() or is_part_of_edited_scene():
		return

	_view.fit_view(_frame.size)
	_view.snap_camera()


func _pan_preview(event: InputEvent) -> void:
	if is_part_of_edited_scene():
		return

	var mouse_event := event as InputEventMouseMotion
	if not mouse_event:
		return

	if mouse_event.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE):
		_fixed.button_pressed = true
		var basis := _view.camera_rig.basis
		var offset := basis * Vector3(-mouse_event.relative.x, mouse_event.relative.y, 0.0)
		# Stay at the same height so long pans don't move the ground past the far plane.
		offset -= basis.z * (offset.y / basis.z.y)
		_view.camera_rig.position += offset * PixelView.WORLD_UNITS_PER_PIXEL / _view.stretch_shrink
		_view.snap_camera()
