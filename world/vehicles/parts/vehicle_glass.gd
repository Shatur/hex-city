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


func apply_impact(vehicle: Vehicle, hit: Vector3, velocity_change: Vector3) -> void:
	var bounds := (vehicle.global_transform.affine_inverse() * global_transform) * get_aabb()
	var center := bounds.get_center()
	var side := bounds.size.x < bounds.size.z
	var axis := Vector3.AXIS_X if side else Vector3.AXIS_Z
	var shock := -velocity_change[axis] * signf(center[axis])

	# Front and rear impacts can occur farther from the glass than side impacts.
	var falloff_distance := 1.05 if side else 2.5
	var distance := Vector2(hit.x - center.x, hit.z - center.z).length()
	var shock_factor := 1.0 - smoothstep(0.45, falloff_distance, distance)
	shock *= shock_factor
	if shock >= 0.5:
		damage += shock / (4.5 if side else 6.5)
