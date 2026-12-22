@tool
class_name VehicleHull
extends CollisionShape3D
## Vehicle collision and deformation.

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

var _bounds: AABB
var _front_clearance := MAX_DENT
var _rear_clearance := MAX_DENT
var _dents: PackedVector2Array


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if get_parent() is not Vehicle:
		warnings.append("The hull must be a direct child of a Vehicle to collide and deform.")
	if shape and shape is not ConvexPolygonShape3D:
		warnings.append("The hull requires a ConvexPolygonShape3D shape to deform.")
	return warnings


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	var convex_shape := shape as ConvexPolygonShape3D
	if not convex_shape:
		return

	var points := transform * convex_shape.points
	if points.is_empty():
		return

	_bounds = AABB(points[0], Vector3.ZERO)
	for i in range(1, points.size()):
		_bounds = _bounds.expand(points[i])

	if _bounds.has_volume():
		_dents.resize(ANCHORS.size())


## Adds wheel to limit the deformation.
##
## Denting beyoing wheels doesn't look nice.
func register_wheel(wheel: VehicleWheel3D) -> void:
	const ADDITIONAL_MARGIN := 0.13
	var margin := wheel.wheel_radius + ADDITIONAL_MARGIN
	var front := _bounds.end.z - wheel.position.z - margin
	var rear := wheel.position.z - _bounds.position.z - margin
	_front_clearance = clampf(front, 0.0, _front_clearance)
	_rear_clearance = clampf(rear, 0.0, _rear_clearance)


func apply_impact(hit: Vector3, velocity_change: Vector3) -> void:
	const DENT_PER_SPEED := 0.04 # Meters per m/s above the impact threshold.
	var center := _bounds.get_center()
	var half_size := Vector2(_bounds.size.x, _bounds.size.z) * 0.5
	var contact := Vector2(hit.x - center.x, hit.z - center.z)
	var dent := Vector2(velocity_change.x, velocity_change.z) * DENT_PER_SPEED
	for i in _dents.size():
		var anchor := ANCHORS[i]
		var point := anchor * half_size + _dents[i]
		var weight := 1.0 - smoothstep(0.25, 1.65, point.distance_to(contact))
		_dents[i] = _limit_dent(anchor, _dents[i] + dent * weight)


func repair() -> void:
	_dents.fill(Vector2.ZERO)


func _limit_dent(anchor: Vector2, dent: Vector2) -> Vector2:
	var is_corner := anchor.x != 0.0 and anchor.y != 0.0
	if not is_corner:
		return dent.limit_length(MAX_DENT)

	# Corners have less room to fold than the middle of a bumper.
	const SIDE_CLEARANCE := 0.18
	var limit := Vector2(SIDE_CLEARANCE, _front_clearance if anchor.y > 0.0 else _rear_clearance)
	return dent.clamp(-limit, limit)
