@tool
class_name VehicleGlass
extends VehiclePart

## Fraction of the pane's total damage capacity.
var damage: float:
	set = _set_damage


func _ready() -> void:
	material_override = preload("res://world/vehicles/parts/glass.tres")


func _validate_property(property: Dictionary) -> void:
	if property.name == "material_override":
		property.usage |= PROPERTY_USAGE_READ_ONLY
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _set_damage(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if damage == value:
		return

	if damage == 0.0:
		# Pick the pattern once so later hits strengthen the same cracks.
		var offset := Vector2(randf(), randf()) * 32.0
		set_instance_shader_parameter("crack_offset", offset)
		set_instance_shader_parameter("pane_axis", get_aabb().get_shortest_axis_index())

	damage = value
	set_instance_shader_parameter("crack_damage", damage)


func apply_paint(_color: Color) -> void:
	# Glass keeps its own color regardless of the vehicle's paint.
	pass
