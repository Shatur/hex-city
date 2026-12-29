@tool
class_name WheelPart
extends VehiclePart
## A wheel mesh mounted under a [VehicleWheel3D].


func _init() -> void:
	deformation_weight = 0.0


func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "deformation_weight":
		property.usage |= PROPERTY_USAGE_READ_ONLY
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _get_configuration_warnings() -> PackedStringArray:
	if get_parent() is not VehicleWheel3D:
		return ["The wheel must be a direct child of a VehicleWheel3D to work as a wheel."]

	return []


func _ready() -> void:
	super()

	# Godot uses the wheel's initial position as the suspension attachment point
	# and rotates the entire node during simulation. Center the mesh to prevent
	# wobbling, keeping its original offset only for model previews.
	if not Engine.is_editor_hint():
		position = Vector3.ZERO
