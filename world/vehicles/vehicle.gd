@tool
class_name Vehicle
extends VehicleBody3D

## Maximum forward speed.
##
## Engine force gradually decreases as this speed is approached.
@export_range(1.0, 50.0, 0.5, "suffix:m/s") var top_speed := 30.0

## Acceleration at full throttle, before engine force is reduced.
@export_range(1.0, 20.0, 0.1, "suffix:m/s²") var acceleration := 12.5

## Maximum reverse speed.
##
## Engine force gradually decreases as this speed is approached.
@export_range(1.0, 20.0, 0.5, "suffix:m/s") var reverse_speed := 10.0

## Braking deceleration while braking.
@export_range(1.0, 30.0, 0.1, "suffix:m/s²") var braking_deceleration := 30.0

## Maximum steering angle.
@export_range(0.0, 1.2, 0.01, "radians_as_degrees") var max_steer_angle := 0.5

## How quickly the steering moves toward the input target, per second.
@export_range(0.0, 20.0, 0.1) var steer_speed := 4.0

## Fraction of steering removed at top speed.
@export_range(0.0, 1.0) var high_speed_steer_cut := 0.6

## Rear wheel brake force applied while the handbrake is held.
@export_range(0.0, 500.0, 1.0) var handbrake_force := 128.0

@export var driver_seat: Node3D:
	set(value):
		driver_seat = value
		update_configuration_warnings()

@export_color_no_alpha var paint := Color.WHITE:
	set(value):
		paint = value
		if is_node_ready():
			_apply_paint()

@onready var _hull: VehicleHull = find_children("", "VehicleHull", false, false).pop_front()
@onready var _parts: Array[VehiclePart] = _find_parts()
@onready var _wheels: Array[VehicleWheel3D] = _find_wheels()

var damage := VehicleDamage.new()

var _rear_wheels: Array[VehicleWheel3D]
var _steer := 0.0


func _init() -> void:
	set_collision_layer_value(2, true) # Vehicle
	max_contacts_reported = 12


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if not driver_seat:
		warnings.append("No driver seat is assigned, so the driver won't sit inside the vehicle.")

	var count := find_children("", "VehicleHull", false, false).size()
	if count == 0:
		warnings.append("Add a VehicleHull as a direct child to enable vehicle deformation.")
	elif count > 1:
		warnings.append("Only the first VehicleHull child will be used for deformation.")

	return warnings


func _ready() -> void:
	set_physics_process(false)
	_apply_paint()
	if Engine.is_editor_hint():
		child_order_changed.connect(update_configuration_warnings)
		return

	_setup_wheels()
	_setup_damage()
	_setup_parts()


func _physics_process(delta: float) -> void:
	var throttle := Input.get_axis("move_down", "move_up")
	var turn := Input.get_axis("move_left", "move_right")
	drive(throttle, turn, delta)

	var handbrake := Input.is_action_pressed("handbrake")
	for wheel in _rear_wheels:
		wheel.brake = handbrake_force if handbrake else 0.0


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if Engine.is_editor_hint() or not state.get_contact_count():
		return

	var local := state.transform.affine_inverse()
	var impacts: Dictionary[RID, Impact]
	for i in state.get_contact_count():
		# Jolt reports world-space contacts. Ignore the ground and friction along walls.
		var normal := state.get_contact_local_normal(i)
		if absf(normal.y) > 0.65:
			continue

		var strength := state.get_contact_impulse(i).dot(normal) / mass
		if strength <= 0.0:
			continue

		# A broad hit can spread its impulse across several contact points.
		var collider := state.get_contact_collider(i)
		var impact: Impact = impacts.get_or_add(collider, Impact.new())
		impact.strength += strength
		impact.weighted_position += (local * state.get_contact_local_position(i)) * strength
		impact.velocity_change += local.basis * normal * strength

	const MIN_IMPACT := 2.5 # m/s
	for collider in impacts:
		var impact := impacts[collider]
		if impact.strength > MIN_IMPACT:
			var hit := impact.weighted_position / impact.strength
			var change := impact.velocity_change * (1.0 - MIN_IMPACT / impact.strength)
			_apply_impact(hit, change)


func _find_parts() -> Array[VehiclePart]:
	var parts: Array[VehiclePart]
	parts.assign(find_children("", "VehiclePart", true, false))
	return parts


func _find_wheels() -> Array[VehicleWheel3D]:
	var wheels: Array[VehicleWheel3D]
	wheels.assign(find_children("", "VehicleWheel3D", false, false))
	return wheels


func _apply_impact(hit: Vector3, velocity_change: Vector3) -> void:
	damage.apply_impact(hit, velocity_change)
	if _hull:
		_hull.deform(damage)

	# Iterate backwards to process children first.
	# Otherwise, a parent hidden by the impact would cause its children to skip it.
	for i in range(_parts.size() - 1, -1, -1):
		var part := _parts[i]
		if part.is_visible_in_tree():
			part.apply_impact(self, hit, velocity_change)


func _setup_wheels() -> void:
	for wheel in _wheels:
		if wheel.position.z < 0.0:
			_rear_wheels.append(wheel)

		# Godot uses the wheel's initial position as the suspension attachment point.
		# During simulation, it moves and rotates the entire node, so the mesh needs
		# to be centered at its parent's origin to avoid eccentric rotation.
		# We keep the offset in models so the wheels stay in their proper positions
		# in model previews.
		for mesh: MeshInstance3D in wheel.find_children("", "MeshInstance3D", false, false):
			mesh.position = Vector3.ZERO


func _setup_damage() -> void:
	if _hull:
		damage.bounds = _hull.get_rest_bounds()

	for wheel in _wheels:
		damage.register_wheel(wheel.position.z, wheel.wheel_radius)


func _setup_parts() -> void:
	if damage.bounds.has_volume():
		for part in _parts:
			part.setup(self)


func _apply_paint() -> void:
	for part in _parts:
		part.apply_paint(paint)


func repair() -> void:
	damage.repair()
	if _hull:
		_hull.repair()

	for part in _parts:
		part.repair()


func set_driven(enabled: bool) -> void:
	set_physics_process(enabled)
	if enabled:
		return

	engine_force = 0.0
	brake = 0.0
	steering = 0.0
	_steer = 0.0
	for wheel in _rear_wheels:
		wheel.brake = 0.0


func drive(throttle: float, turn: float, delta: float) -> void:
	var speed := linear_velocity.dot(global_basis.z)
	var abs_speed := absf(speed)
	var speed_ratio := clampf(abs_speed / top_speed, 0.0, 1.0)

	_steer = move_toward(_steer, turn, steer_speed * delta)
	steering = -_steer * max_steer_angle * (1.0 - speed_ratio * high_speed_steer_cut)

	# Brake before reversing, or passivly decelerate when there's no throttle.
	const REVERSE_THRESHOLD := 0.6
	var stopping := speed * throttle < -REVERSE_THRESHOLD
	if stopping or is_zero_approx(throttle):
		const PASSIVE_DECELERATION := 3.2
		var deceleration := braking_deceleration if stopping else PASSIVE_DECELERATION
		engine_force = 0.0
		brake = mass * minf(abs_speed, deceleration * delta) / _wheels.size()
		return

	# Gradually reduce engine force toward the speed limit.
	const POWER_FALLOFF := 0.65
	var limit := top_speed if throttle > 0.0 else reverse_speed
	var power := 1.0 - smoothstep(POWER_FALLOFF * limit, limit, abs_speed)
	engine_force = throttle * mass * acceleration * power / _wheels.size()
	brake = 0.0


class Impact:
	var strength: float
	var weighted_position: Vector3
	var velocity_change: Vector3
