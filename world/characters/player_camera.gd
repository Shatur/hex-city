@tool
extends Camera3D


func _validate_property(property: Dictionary) -> void:
	# Controlled by the pixel view.
	if property.name in ["size", "h_offset", "v_offset"]:
		property.usage &= ~PROPERTY_USAGE_STORAGE
		property.usage |= PROPERTY_USAGE_READ_ONLY
