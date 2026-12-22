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

var _front_clearance := MAX_DENT
var _rear_clearance := MAX_DENT


func _init() -> void:
	dents.resize(ANCHORS.size())


## Adds wheel to limit the deformation.
##
## Denting beyond wheels doesn't look nice.
func register_wheel(z: float, radius: float) -> void:
	const ADDITIONAL_MARGIN := 0.13
	var margin := radius + ADDITIONAL_MARGIN
	var front := bounds.end.z - z - margin
	var rear := z - bounds.position.z - margin
	_front_clearance = clampf(front, 0.0, _front_clearance)
	_rear_clearance = clampf(rear, 0.0, _rear_clearance)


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
	var limit := Vector2(SIDE_CLEARANCE, _front_clearance if anchor.y > 0.0 else _rear_clearance)
	return dent.clamp(-limit, limit)
