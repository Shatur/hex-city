@tool
class_name VehicleGlass
extends VehiclePart

var _crack_damage: float


func _ready() -> void:
	material_override = preload("res://world/vehicles/parts/glass.tres")


func apply_paint(_color: Color) -> void:
	# Glass keeps its own color regardless of the vehicle's paint.
	pass


func apply_impact(vehicle: Vehicle, hit: Vector3, velocity_change: Vector3) -> void:
	if _crack_damage == 1.0:
		return

	super(vehicle, hit, velocity_change)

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

	var was_intact := _crack_damage == 0.0
	_crack_damage = minf(1.0, _crack_damage + shock / (4.5 if side else 6.5))
	if _crack_damage == 1.0:
		_shatter(vehicle, bounds, outward * minf(shock * 0.18, 3.0))
	elif was_intact:
		_crack()


func repair() -> void:
	super()
	_crack_damage = 0.0
	set_instance_shader_parameter("crack_seed", null)
	show()


func _crack() -> void:
	var bounds := get_aabb()
	set_instance_shader_parameter("pane_center", bounds.get_center())
	set_instance_shader_parameter("pane_size", bounds.size)
	set_instance_shader_parameter("crack_seed", randf() * TAU)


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
