class_name Blast
extends Resource

@export_range(0.1, 100.0, 0.1, "or_greater", "suffix:m") var radius := 1.0:
	set(value):
		radius = value
		_query = null

## Peak velocity change at the center of the blast.
@export_range(0.1, 50.0, 0.1, "or_greater", "suffix:m/s") var speed := 1.0

## Peak change in angular velocity around a random axis.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:rad/s") var spin: float

## Tilts the push upward without changing its strength.
@export_range(0.0, 10.0, 0.1, "or_greater", "suffix:m") var lift: float

## Damage at the center of the blast. A value of 1 sets an intact vehicle on fire.
@export_range(0.0, 2.0, 0.05, "or_greater") var damage: float

var _query: PhysicsShapeQueryParameters3D


## Simulates a blast at the given point.
##
## Bodies can implement [code]apply_blast_damage(origin: Vector3, amount: float)[/code]
## to receive damage.
func apply_impulse(world: World3D, origin: Vector3) -> void:
	if not _query:
		var sphere := SphereShape3D.new()
		sphere.radius = radius
		_query = PhysicsShapeQueryParameters3D.new()
		_query.shape = sphere

	_query.transform.origin = origin

	# A body with multiple collision shapes should only receive one impulse.
	var affected: Dictionary[RigidBody3D, bool]
	for hit in world.direct_space_state.intersect_shape(_query, 128):
		var body := hit.collider as RigidBody3D
		if not body or body.freeze or body in affected:
			continue

		affected[body] = true
		var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
		var offset := body.global_position + state.center_of_mass - origin
		var falloff := 1.0 - smoothstep(0.0, radius, offset.length())
		if falloff == 0.0:
			continue

		var direction := (offset + Vector3.UP * lift).normalized()
		body.apply_central_impulse(direction * speed * falloff * body.mass)
		if spin > 0.0:
			# Scale by the body's response to a unit torque impulse along this axis.
			var axis := Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1)).normalized()
			var response := (state.inverse_inertia_tensor * axis).length()
			if response > 0.0:
				body.apply_torque_impulse(axis * (spin * falloff / response))

		if damage > 0.0 and body.has_method("apply_blast_damage"):
			body.apply_blast_damage(origin, damage * falloff)
