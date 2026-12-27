class_name VehicleFragment
extends RigidBody3D
## Physical copy of a vehicle part and its visible children.

## Velocity change in m/s above the impact threshold while swinging.
signal impacted(strength: float)

var _vehicle: Vehicle
var _hull := ConvexPolygonShape3D.new()
var _glass_panes: Array[MeshInstance3D]
var _solid_point_count: int


func _init(part: VehiclePart, vehicle: Vehicle) -> void:
	_vehicle = vehicle
	top_level = true
	transform = part.global_transform
	collision_layer = 0 # Keep debris out of wheel raycasts.
	add_collision_exception_with(_vehicle)

	var points: PackedVector3Array
	var glass_points: PackedVector3Array
	_add_part(part, _vehicle.damage, points)
	for child: VehiclePart in part.find_children("", "VehiclePart", true, false):
		if not child.is_visible_in_tree():
			continue

		if child is VehicleGlass:
			_glass_panes.append(_add_part(child, _vehicle.damage, glass_points))
		else:
			_add_part(child, _vehicle.damage, points)

	# Keep glass last to easily remove on shatter.
	_solid_point_count = points.size()
	points.append_array(glass_points)
	_hull.points = points

	var collider := CollisionShape3D.new()
	collider.shape = _hull
	add_child(collider)


func _ready() -> void:
	linear_velocity = _vehicle.get_velocity_at_position(_get_center_of_mass())
	angular_velocity = _vehicle.angular_velocity


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not state.get_contact_count():
		return

	# A single hit can span several contacts. Ignore friction along the surface.
	var impulse := 0.0
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		impulse += state.get_contact_impulse(i).dot(normal)

	var strength := impulse / mass
	if strength > Vehicle.MIN_IMPACT:
		impacted.emit(strength - Vehicle.MIN_IMPACT)


func _add_part(
	part: VehiclePart,
	damage: VehicleDamage,
	points: PackedVector3Array,
) -> MeshInstance3D:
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

	return visual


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


## Starts the fragment rotating around its hinge.
func swing(spin: Vector3) -> void:
	max_contacts_reported = 4

	# Angular velocity alone would rotate the fragment around its center of mass.
	# Add linear velocity to cancel the resulting motion at the hinge (which is the mesh origin).
	linear_velocity += spin.cross(_get_center_of_mass() - global_position)
	angular_velocity += spin


func set_burnt() -> void:
	for visual: MeshInstance3D in find_children("", "MeshInstance3D", false, false):
		visual.set_instance_shader_parameter("burnt", true)


## Kicks the fragment away from the vehicle, preserving its current motion.
func detach() -> void:
	max_contacts_reported = 0
	_shatter_glass()

	var vehicle_center := _vehicle.to_global(_vehicle.damage.bounds.get_center())
	var outward := vehicle_center.direction_to(_get_center_of_mass())

	const OUTWARD_SPEED := 2.5
	const UPWARD_SPEED := 2.5
	const TUMBLE_SPEED := 4.0
	linear_velocity += outward * OUTWARD_SPEED + Vector3.UP * UPWARD_SPEED
	angular_velocity += Vector3.UP.cross(outward) * TUMBLE_SPEED

	const LIFETIME := 10.0
	get_tree().create_timer(LIFETIME, false).timeout.connect(queue_free)
	_vehicle = null


func _shatter_glass() -> void:
	if _glass_panes.is_empty():
		return

	const SHATTER := preload("res://world/vfx/glass_shatter.tscn")
	for pane in _glass_panes:
		var center := pane.to_global(pane.get_aabb().get_center())
		var shatter: GlassShatter = SHATTER.instantiate()
		shatter.setup(pane, get_velocity_at_position(center))
		_vehicle.add_child(shatter)
		pane.free()

	_glass_panes.clear()
	_hull.points = _hull.points.slice(0, _solid_point_count)


func _get_center_of_mass() -> Vector3:
	var state := PhysicsServer3D.body_get_direct_state(get_rid())
	return global_position + state.center_of_mass
