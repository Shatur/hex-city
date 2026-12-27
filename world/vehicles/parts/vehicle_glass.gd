@tool
class_name VehicleGlass
extends VehiclePart

var _damage: float


func _get_material() -> Material:
	return preload("res://world/vehicles/parts/materials/glass.tres")


func _apply_paint(_color: Color) -> void:
	# Glass keeps its own color regardless of the vehicle's paint.
	pass


func _apply_impact(hit: Vector3, velocity_change: Vector3) -> void:
	super(hit, velocity_change)
	if not is_visible_in_tree():
		return

	var bounds := (_vehicle.global_transform.affine_inverse() * global_transform) * get_aabb()
	var center := bounds.get_center()
	var side := bounds.size.x < bounds.size.z
	var axis := Vector3.AXIS_X if side else Vector3.AXIS_Z
	var outward := Vector3.ZERO
	outward[axis] = signf(center[axis])
	var shock := -velocity_change.dot(outward)

	# Front and rear impacts can occur farther from the glass than side impacts.
	var falloff_distance := 1.05 if side else 2.5
	var distance := Vector2(hit.x - center.x, hit.z - center.z).length()
	var shock_factor := 1.0 - smoothstep(0.45, falloff_distance, distance)
	shock *= shock_factor
	if shock < 0.5:
		return

	var was_intact := _damage == 0.0
	_damage = minf(1.0, _damage + shock / (4.5 if side else 6.5))
	if _damage == 1.0:
		_shatter(_vehicle.global_basis * outward * minf(shock * 0.18, 3.0))
	elif was_intact:
		_crack()


func _crack() -> void:
	var bounds := get_aabb()
	set_instance_shader_parameter("pane_center", bounds.get_center())
	set_instance_shader_parameter("pane_size", bounds.size)
	set_instance_shader_parameter("crack_seed", randf() * TAU)


func _on_destroyed() -> void:
	if not is_visible_in_tree():
		return

	var center := _vehicle.to_global(_vehicle.damage.bounds.get_center())
	var pane_center := to_global(get_aabb().get_center())
	_shatter(center.direction_to(pane_center) * 4.5)


func _shatter(kick: Vector3) -> void:
	hide()

	const SHATTER := preload("res://world/vfx/glass_shatter.tscn")
	var shatter: GlassShatter = SHATTER.instantiate()
	shatter.setup(self, _vehicle.linear_velocity, kick)
	_vehicle.add_child(shatter)


func _repair() -> void:
	super()
	_damage = 0.0
	set_instance_shader_parameter("crack_seed", null)
	show()
