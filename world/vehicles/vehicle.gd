@tool
class_name Vehicle
extends VehicleBody3D

signal paint_changed(color: Color)

const MIN_IMPACT := 2.5 # m/s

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

## Rear wheel brake force applied while the handbrake is held.
@export_range(0.0, 500.0, 1.0) var handbrake_force := 128.0

@export var driver_seat: Node3D:
	set(value):
		driver_seat = value
		update_configuration_warnings()

@export_color_no_alpha var paint := Color.WHITE:
	set(value):
		paint = value
		paint_changed.emit(paint)

var damage := VehicleDamage.new()

var _wheel_count: int
var _rear_wheels: Array[VehicleWheel3D]
var _steer := 0.0


func _init() -> void:
	set_collision_layer_value(2, true) # Vehicle
	max_contacts_reported = 12


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if not driver_seat:
		warnings.append("No driver seat is assigned, so the driver won't sit inside the vehicle.")

	if find_children("", "VehicleHull", false, false).is_empty():
		warnings.append("Add a VehicleHull as a direct child to enable vehicle deformation.")

	if not _has_engine_damage_vfx():
		warnings.append(
			"Add engine_damage_vfx.tscn as a direct child at the engine position to show damage effects."
		)

	return warnings


func _has_engine_damage_vfx() -> bool:
	for child in get_children():
		if child.scene_file_path == "res://world/vehicles/engine_damage_vfx.tscn":
			return true

	return false


func _ready() -> void:
	set_physics_process(false)
	if Engine.is_editor_hint():
		child_order_changed.connect(update_configuration_warnings)
		return

	_setup_wheels()
	damage.destroyed.connect(_explode)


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

	for collider in impacts:
		var impact := impacts[collider]
		if impact.strength > MIN_IMPACT:
			var hit := impact.weighted_position / impact.strength
			var change := impact.velocity_change * (1.0 - MIN_IMPACT / impact.strength)
			damage.apply_impact(hit, change)


func _setup_wheels() -> void:
	var wheels := find_children("", "VehicleWheel3D", false, false)
	_wheel_count = wheels.size()
	for wheel: VehicleWheel3D in wheels:
		damage.register_wheel(wheel.position.z, wheel.wheel_radius)
		if wheel.position.z < 0.0:
			_rear_wheels.append(wheel)

		# Godot uses the wheel's initial position as the suspension attachment point.
		# During simulation, it moves and rotates the entire node, so the mesh needs
		# to be centered at its parent's origin to avoid eccentric rotation.
		# We keep the offset in models so the wheels stay in their proper positions
		# in model previews.
		for mesh: MeshInstance3D in wheel.find_children("", "MeshInstance3D", false, false):
			mesh.position = Vector3.ZERO


func _explode() -> void:
	set_driven(false)

	const EXPLOSION := preload("res://world/vfx/explosion.tscn")
	var explosion: Node3D = EXPLOSION.instantiate()
	explosion.top_level = true
	explosion.position = to_global(damage.bounds.get_center())
	add_sibling(explosion)

	const UPWARD_SPEED := 3.5
	apply_central_impulse(Vector3.UP * mass * UPWARD_SPEED)
	apply_torque_impulse(global_basis * Vector3(1.2, 0.0, 1.6) * mass)


func set_driven(enabled: bool) -> void:
	if enabled and damage.is_destroyed():
		return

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
	if damage.is_destroyed():
		return

	var speed := linear_velocity.dot(global_basis.z)
	var abs_speed := absf(speed)
	var speed_ratio := clampf(abs_speed / top_speed, 0.0, 1.0)

	const STEER_SPEED := 4.0
	const HIGH_SPEED_STEER_CUT := 0.6
	_steer = move_toward(_steer, turn, STEER_SPEED * delta)
	steering = -_steer * max_steer_angle * (1.0 - speed_ratio * HIGH_SPEED_STEER_CUT)

	# Brake before reversing, or passively decelerate when there's no throttle.
	const REVERSE_THRESHOLD := 0.6
	var stopping := speed * throttle < -REVERSE_THRESHOLD
	if stopping or is_zero_approx(throttle):
		const PASSIVE_DECELERATION := 3.2
		var deceleration := braking_deceleration if stopping else PASSIVE_DECELERATION
		engine_force = 0.0
		brake = mass * minf(abs_speed, deceleration * delta) / _wheel_count
		return

	# Gradually reduce engine force toward the speed limit.
	const POWER_FALLOFF := 0.65
	var limit := top_speed if throttle > 0.0 else reverse_speed
	var power := 1.0 - smoothstep(POWER_FALLOFF * limit, limit, abs_speed)
	engine_force = throttle * mass * acceleration * power / _wheel_count
	brake = 0.0


class Impact:
	var strength: float
	var weighted_position: Vector3
	var velocity_change: Vector3
