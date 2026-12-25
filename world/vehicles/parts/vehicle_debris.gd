class_name VehicleDebris
extends RigidBody3D
## Visual representation of a detached [class VehicleDetachable].


func _init(vehicle: Vehicle, part: VehicleDetachable) -> void:
	top_level = true
	transform = part.global_transform
	collision_layer = 0 # Keep debris out of wheel raycasts.
	add_collision_exception_with(vehicle)

	var points: PackedVector3Array
	_add_part(part, vehicle.damage, points)
	for child: VehiclePart in part.find_children("", "VehiclePart", true, false):
		if child.is_visible_in_tree():
			_add_part(child, vehicle.damage, points)

	var hull := ConvexPolygonShape3D.new()
	hull.points = points

	var collider := CollisionShape3D.new()
	collider.shape = hull
	add_child(collider)


func _add_part(part: VehiclePart, damage: VehicleDamage, points: PackedVector3Array) -> void:
	var visual := MeshInstance3D.new()
	visual.name = part.name
	visual.transform = transform.affine_inverse() * part.global_transform
	visual.mesh = part.mesh
	visual.material_override = part.material_override
	visual.extra_cull_margin = part.extra_cull_margin
	for param in RenderingServer.instance_geometry_get_shader_parameter_list(part.get_instance()):
		visual.set_instance_shader_parameter(
			param.name,
			part.get_instance_shader_parameter(param.name),
		)
	add_child(visual)

	# Apply the deformation from the shader.
	for surface in part.mesh.get_surface_count():
		var arrays := part.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if part.deformation_weight > 0.0 and damage.bounds.has_volume():
			_deform_vertices(vertices, part, damage)
		points.append_array(visual.transform * vertices)


static func _deform_vertices(
	vertices: PackedVector3Array,
	part: VehiclePart,
	damage: VehicleDamage,
) -> void:
	var origin: Vector3 = part.get_instance_shader_parameter("rest_origin")
	for i in vertices.size():
		var vehicle_point := vertices[i] + origin
		var displacement := damage.deform_point(vehicle_point) - vehicle_point
		vertices[i] += displacement * part.deformation_weight
