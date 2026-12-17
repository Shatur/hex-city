@tool
extends EditorPlugin

var _dock: PixelViewDock


func _enter_tree() -> void:
	_dock = preload("res://addons/pixel_view/dock.tscn").instantiate()
	add_dock(_dock)
	set_input_event_forwarding_always_enabled()


func _exit_tree() -> void:
	remove_dock(_dock)
	_dock.queue_free()


func _forward_3d_gui_input(camera: Camera3D, _event: InputEvent) -> int:
	_dock.editor_camera = camera
	return AFTER_GUI_INPUT_PASS
