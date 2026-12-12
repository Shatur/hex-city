@tool
class_name CharacterAnimator
extends AnimationPlayer

const IDLE: StringName = "idle/Idle"
const RUN: StringName = "run/Run"
const JUMP: StringName = "jump/Jump"


func _validate_property(property: Dictionary) -> void:
	# The model is an internal child that isn't saved with the scene.
	if property.name == "root_node":
		property.usage &= ~PROPERTY_USAGE_STORAGE
		property.usage |= PROPERTY_USAGE_READ_ONLY
