class_name VehicleDamage
extends RefCounted
## Accumulated vehicle damage.

## Emitted after each impact.
##
## Both vectors are vehicle-local. The velocity change is in m/s above the impact threshold.
signal impacted(hit: Vector3, velocity_change: Vector3)
signal level_changed(value: float)
signal repaired
signal destroyed

# Clockwise from the front left, with the vehicle facing +Z.
const ANCHORS: Array[Vector2] = [
	Vector2(-1, 1),
	Vector2(0, 1),
	Vector2(1, 1),
	Vector2(1, 0),
	Vector2(1, -1),
	Vector2(0, -1),
	Vector2(-1, -1),
	Vector2(-1, 0),
]
const MAX_DENT := 0.55
const DESTRUCTION_DELAY := 5.0

## Overall damage from 0 to 1.
##
## After [constant DESTRUCTION_DELAY] seconds at full damage,
## the vehicle is destroyed and can no longer be repaired.
var level: float:
	set(value):
		if is_destroyed():
			return

		value = clampf(value, 0.0, 1.0)
		if level != value:
			level = value
			_check_destruction()
			level_changed.emit(level)

## Deformation offsets per [constant ANCHORS] in meters.
var dents: PackedVector2Array

## Combined undeformed hull bounds.
var bounds: AABB

var front_arch := WheelArch.new()
var rear_arch := WheelArch.new()

var _destroyed: bool
var _destruction_timer: SceneTreeTimer


func _init() -> void:
	dents.resize(ANCHORS.size())


func is_destroyed() -> bool:
	return _destroyed


func _check_destruction() -> void:
	if level == 1.0:
		var tree := Engine.get_main_loop() as SceneTree
		_destruction_timer = tree.create_timer(DESTRUCTION_DELAY, false, true)
		_destruction_timer.timeout.connect(_destroy)
	elif _destruction_timer:
		_destruction_timer.timeout.disconnect(_destroy)
		_destruction_timer = null


func _destroy() -> void:
	_destruction_timer = null
	_destroyed = true
	destroyed.emit()


## Expands the deformation bounds to include the hull.
##
## All hulls should be registered before registering wheels or applying impacts.
func register_hull(rest_bounds: AABB) -> void:
	# Merging with an empty AABB would also include the vehicle origin.
	bounds = bounds.merge(rest_bounds) if bounds.has_volume() else rest_bounds


## Limits deformation so the corners don't fold into the tires.
##
## The vehicle origin should be between the front and rear wheels.
func register_wheel(z: float, radius: float) -> void:
	const ADDITIONAL_MARGIN := 0.13
	var margin := radius + ADDITIONAL_MARGIN
	var arch := front_arch if z > 0.0 else rear_arch

	if absf(z) > absf(arch.z):
		arch.z = z
		arch.radius = radius

	var distance := bounds.end.z - z if z > 0.0 else z - bounds.position.z
	arch.clearance = clampf(distance - margin, 0.0, arch.clearance)


func apply_impact(hit: Vector3, velocity_change: Vector3) -> void:
	const FULL_DAMAGE := 80.0 # Cumulative velocity change above the impact threshold in m/s.
	_apply_damage(hit, velocity_change, velocity_change.length() / FULL_DAMAGE)


func apply_blast(origin: Vector3, amount: float) -> void:
	if is_destroyed():
		return

	# Blasts cause less local deform than collisions for the same overall damage.
	const IMPACT_SPEED := 9.0
	var hit := origin.clamp(bounds.position, bounds.end)
	var direction := origin.direction_to(bounds.get_center())
	_apply_damage(hit, direction * IMPACT_SPEED * amount, amount)


func _apply_damage(hit: Vector3, velocity_change: Vector3, amount: float) -> void:
	if bounds.has_volume():
		_apply_dents(hit, velocity_change)

	level += amount
	impacted.emit(hit, velocity_change)


func _apply_dents(hit: Vector3, velocity_change: Vector3) -> void:
	const DENT_PER_SPEED := 0.04 # Meters per m/s above the impact threshold.
	var center := bounds.get_center()
	var half_size := Vector2(bounds.size.x, bounds.size.z) * 0.5
	var contact := Vector2(hit.x - center.x, hit.z - center.z)
	var dent := Vector2(velocity_change.x, velocity_change.z) * DENT_PER_SPEED
	for i in dents.size():
		var anchor := ANCHORS[i]
		var point := anchor * half_size + dents[i]
		var weight := 1.0 - smoothstep(0.25, 1.65, point.distance_to(contact))
		dents[i] = _limit_dent(anchor, dents[i] + dent * weight)


func repair() -> void:
	if is_destroyed():
		return

	dents.fill(Vector2.ZERO)
	level = 0.0
	repaired.emit()


## Returns the deformed position of a vehicle point.
##
## Should be in sync with [code]deform_vertex[/code] in the deformation shader.
func deform_point(point: Vector3) -> Vector3:
	var relative := (point - bounds.get_center()) / bounds.size
	var height := relative.y + 0.5

	var uv := Vector2(relative.x, relative.z) * 2.0
	uv = uv.clampf(-1.0, 1.0)
	var xz_shift := _panel_shift(uv)

	# Reduce deformation toward the roof and around the tires.
	const ROOF_STIFFNESS := 0.7
	xz_shift *= 1.0 - ROOF_STIFFNESS * smoothstep(0.52, 0.97, height)
	var arch := maxf(front_arch.mask(point.z), rear_arch.mask(point.z))
	xz_shift *= 1.0 - smoothstep(0.33, 0.8, absf(uv.x)) * arch

	# Inward compression buckles the upper panels behind the impact, leaving the floor flat.
	const FOLD_POSITION := 0.75
	const FOLD_WIDTH := 0.16
	const FOLD_STRENGTH := 0.72
	var compression := (-xz_shift * uv).max(Vector2.ZERO)
	var fold := 1.0 - smoothstep(0.0, FOLD_WIDTH, absf(absf(uv.y) - FOLD_POSITION))
	var lift := compression.dot(Vector2(0.12, 0.06 + FOLD_STRENGTH * fold))
	lift *= smoothstep(0.09, 0.53, height)
	return point + Vector3(xz_shift.x, lift, xz_shift.y)


# Calculate the deformation at a UV coordinate by interpolating nearby anchor dents.
func _panel_shift(uv: Vector2) -> Vector2:
	var front := uv.y > 0.0
	var right := uv.x > 0.0
	var left_corner := dents[0 if front else 6]
	var right_corner := dents[2 if front else 4]
	var corner := right_corner if right else left_corner
	var end := dents[1 if front else 5]
	var side := dents[3 if right else 7]

	const SIDE_REACH := 0.65
	var abs_x := absf(uv.x)
	var abs_y := absf(uv.y)
	var side_weight := abs_x * (1.0 - smoothstep(0.0, SIDE_REACH, abs_y))
	var end_shift := end.lerp(corner, abs_x)
	return (side * side_weight).lerp(end_shift, abs_y * abs_y)


func _limit_dent(anchor: Vector2, dent: Vector2) -> Vector2:
	var is_corner := anchor.x != 0.0 and anchor.y != 0.0
	if not is_corner:
		return dent.limit_length(MAX_DENT)

	# Corners have less room to fold than the middle of a bumper.
	const SIDE_CLEARANCE := 0.18
	var limit := Vector2(
		SIDE_CLEARANCE,
		front_arch.clearance if anchor.y > 0.0 else rear_arch.clearance,
	)
	return dent.clamp(-limit, limit)


class WheelArch:
	var z: float
	var radius: float
	var clearance := MAX_DENT


	## Returns how strongly the wheel arch suppresses deformation at this Z position.
	func mask(point_z: float) -> float:
		if radius == 0.0:
			return 0.0

		const TIRE_MARGIN := 0.04
		const ARCH_REACH := 0.4
		var tire_distance := absf(point_z - z) - radius
		return 1.0 - smoothstep(TIRE_MARGIN, ARCH_REACH, tire_distance)
