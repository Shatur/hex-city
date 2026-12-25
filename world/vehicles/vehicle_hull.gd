@tool
class_name VehicleHull
extends CollisionShape3D
## Vehicle collision shape.

@onready var _convex_shape := shape as ConvexPolygonShape3D

var _undamaged_points: PackedVector3Array


func _get_configuration_warnings() -> PackedStringArray:
	var warnings: PackedStringArray
	if get_parent() is not Vehicle:
		warnings.append("The hull must be a direct child of a Vehicle to collide and deform.")

	if shape:
		if shape is not ConvexPolygonShape3D:
			warnings.append("The hull requires a ConvexPolygonShape3D shape to deform.")
		if not shape.resource_local_to_scene:
			warnings.append(
				"Enable 'Local to Scene' on the shape so dents don't affect other vehicles."
			)

	return warnings


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	var vehicle := get_parent() as Vehicle
	if not vehicle or not _convex_shape:
		return

	var bounds := _get_bounds()
	if not bounds.has_volume():
		return

	_undamaged_points = _convex_shape.points

	# Hulls register in _ready() before the vehicle calculates wheel clearances.
	var damage := vehicle.damage
	damage.register_hull(bounds)
	damage.impacted.connect(_deform.bind(damage).unbind(2))
	damage.repaired.connect(_repair)


## Returns the hull's bounds in vehicle-local coordinates.
func _get_bounds() -> AABB:
	var points := transform * _convex_shape.points
	if points.is_empty():
		return AABB()

	var bounds := AABB(points[0], Vector3.ZERO)
	for i in range(1, points.size()):
		bounds = bounds.expand(points[i])

	return bounds


func _deform(damage: VehicleDamage) -> void:
	# Dents are cumulative, so always start from the original shape.
	var points := transform * _undamaged_points
	for i in points.size():
		points[i] = damage.deform_point(points[i])

	_convex_shape.points = transform.affine_inverse() * points


func _repair() -> void:
	_convex_shape.points = _undamaged_points
