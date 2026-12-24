@tool
class_name VehicleHull
extends CollisionShape3D
## Vehicle collision shape.

var _undamaged_points: PackedVector3Array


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

	_undamaged_points = convex_shape.points
	# Each vehicle needs its own shape so dents don't affect other instances.
	shape = convex_shape.duplicate()


## Returns the undeformed hull's bounds in vehicle-local coordinates.
func get_rest_bounds() -> AABB:
	if _undamaged_points.is_empty():
		return AABB()

	var points := transform * _undamaged_points
	var bounds := AABB(points[0], Vector3.ZERO)
	for i in range(1, points.size()):
		bounds = bounds.expand(points[i])

	return bounds


func deform(damage: VehicleDamage) -> void:
	if not damage.bounds.has_volume():
		return

	# Dents are cumulative, so always start from the original shape.
	var points := transform * _undamaged_points
	for i in points.size():
		points[i] = damage.deform_point(points[i])

	var convex_shape := shape as ConvexPolygonShape3D
	convex_shape.points = transform.affine_inverse() * points


func repair() -> void:
	if not _undamaged_points.is_empty():
		var convex_shape := shape as ConvexPolygonShape3D
		convex_shape.points = _undamaged_points
