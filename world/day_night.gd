@tool
extends AnimationPlayer


func _set_time(hour: float) -> void:
	# The editor skips autoplay, so seek() may target the wrong animation.
	# Select the autoplay animation to preview the time change.
	if Engine.is_editor_hint() and assigned_animation != autoplay:
		assigned_animation = autoplay

	seek(hour, true)
