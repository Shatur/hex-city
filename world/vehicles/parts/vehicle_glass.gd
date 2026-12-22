@tool
class_name VehicleGlass
extends VehiclePart

var _crack_damage: float:
	set(value):
		_crack_damage = clampf(value, 0.0, 1.0)
		set_instance_shader_parameter("crack_damage", _crack_damage)


func _ready() -> void:
	material_override = preload("res://world/vehicles/parts/glass.tres")


func _validate_property(property: Dictionary) -> void:
	if property.name == "material_override":
		property.usage |= PROPERTY_USAGE_READ_ONLY
		property.usage &= ~PROPERTY_USAGE_STORAGE


func apply_paint(_color: Color) -> void:
	# Glass keeps its own color regardless of the vehicle's paint.
	pass


func apply_impact(vehicle: Vehicle, hit: Vector3, velocity_change: Vector3) -> void:
	if _crack_damage == 1.0:
		return

	var bounds := (vehicle.global_transform.affine_inverse() * global_transform) * get_aabb()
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

	if _crack_damage == 0.0:
		_start_cracks(to_local(vehicle.to_global(hit)))

	_crack_damage += shock / (4.5 if side else 6.5)
	if _crack_damage == 1.0:
		_shatter(vehicle, bounds, outward * minf(shock * 0.18, 3.0))


func repair() -> void:
	_crack_damage = 0.0
	show()


func _start_cracks(local_hit: Vector3) -> void:
	var bounds := get_aabb()
	var drop_axis := bounds.get_shortest_axis_index() as Vector3.Axis # Keep only 2 widest axes.
	var origin := local_hit.clamp(bounds.position, bounds.end)
	set_instance_shader_parameter("crack_origin", _project_pane(origin, drop_axis))
	set_instance_shader_parameter("crack_seed", randf() * TAU)

	set_instance_shader_parameter("pane_drop_axis", drop_axis)
	set_instance_shader_parameter("pane_center", _project_pane(bounds.get_center(), drop_axis))
	set_instance_shader_parameter("pane_size", _project_pane(bounds.size, drop_axis))


func _shatter(vehicle: Vehicle, bounds: AABB, velocity: Vector3) -> void:
	hide()

	const SHATTER := preload("res://world/vehicles/parts/glass_shatter.tscn")
	var shatter: GPUParticles3D = SHATTER.instantiate()
	shatter.transform = vehicle.global_transform.translated_local(bounds.get_center())

	var particles := shatter.process_material as ParticleProcessMaterial
	particles.emission_box_extents = bounds.size * 0.5
	var drift := vehicle.linear_velocity * 0.25 + Vector3.UP * 2.5
	particles.direction = (velocity + vehicle.global_basis.inverse() * drift).normalized()

	vehicle.add_child(shatter)
	shatter.finished.connect(shatter.queue_free)
	shatter.emitting = true


static func _project_pane(v: Vector3, drop_axis: Vector3.Axis) -> Vector2:
	if drop_axis == Vector3.AXIS_X:
		return Vector2(v.z, v.y)
	if drop_axis == Vector3.AXIS_Y:
		return Vector2(v.x, v.z)
	return Vector2(v.x, v.y)
