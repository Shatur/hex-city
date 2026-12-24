class_name VehicleDamage
extends RefCounted
## Accumulated collision damage.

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

## Deformation offsets per [constant ANCHORS] in meters.
var dents: PackedVector2Array

## Hull bounds.
##
## Should be assigned before registering wheels or applying impacts.
var bounds: AABB

var front_arch := WheelArch.new()
var rear_arch := WheelArch.new()


func _init() -> void:
	dents.resize(ANCHORS.size())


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
	if not bounds.has_volume():
		return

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
	dents.fill(Vector2.ZERO)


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
