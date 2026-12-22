@tool
class_name VehicleHull
extends CollisionShape3D
## Vehicle collision shape.


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if get_parent() is not Vehicle:
		warnings.append("The hull must be a direct child of a Vehicle to collide and deform.")
	if shape and shape is not ConvexPolygonShape3D:
		warnings.append("The hull requires a ConvexPolygonShape3D shape to deform.")
	return warnings


func get_bounds() -> AABB:
	var convex_shape := shape as ConvexPolygonShape3D
	if not convex_shape:
		return AABB()

	var points := transform * convex_shape.points
	if points.is_empty():
		return AABB()

	var bounds := AABB(points[0], Vector3.ZERO)
	for i in range(1, points.size()):
		bounds = bounds.expand(points[i])

	return bounds
