class_name VehicleQuery
extends CollisionShape3D

var query_params: PhysicsShapeQueryParameters3D:
	get:
		if not query_params:
			const VEHICLE_LAYER := 1 << 1 # Layer 2
			query_params = PhysicsShapeQueryParameters3D.new()
			query_params.shape = shape
			query_params.collision_mask = VEHICLE_LAYER
		return query_params


## Returns the closest drivable vehicle overlapping this shape, or null if there is none.
func find_nearest_vehicle() -> Vehicle:
	var params := query_params
	params.transform = global_transform

	var nearest: Vehicle
	var nearest_distance := INF
	for result in get_world_3d().direct_space_state.intersect_shape(params):
		var vehicle := result.collider as Vehicle
		if not vehicle or vehicle.damage.is_destroyed():
			continue

		var distance := global_position.distance_squared_to(vehicle.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = vehicle

	return nearest
