@tool
class_name VehicleHinged
extends VehicleDetachable
## A part that can swing around its mesh origin before breaking off.

## Accumulated velocity change needed to release the latch.
##
## Should be lower than [member VehicleDetachable.detach_threshold].
@export_range(0.1, 30.0, 0.1, "or_greater", "suffix:m/s") var release_threshold := 5.0

## Local axis of rotation through the mesh origin.
@export var hinge_axis: Vector3.Axis = Vector3.AXIS_X

## How far the part can swing from its closed position.
##
## The sign determines the opening direction.
@export_range(-180.0, 180.0, 1.0, "radians_as_degrees") var open_angle := deg_to_rad(-65.0)

var _fragment: VehicleFragment
var _hinge: HingeJoint3D


func _apply_impact(hit: Vector3, velocity_change: Vector3) -> void:
	if _fragment:
		_apply_damage(_get_impact_damage(hit, velocity_change))
		return

	super(hit, velocity_change)
	if is_visible_in_tree() and _damage >= release_threshold:
		_unhinge()


func _unhinge() -> void:
	_fragment = _replace_with_fragment()
	_fragment.impacted.connect(_apply_damage)

	var axis := Basis.IDENTITY[hinge_axis]
	_hinge = HingeJoint3D.new()
	_hinge.quaternion = Quaternion(Vector3.BACK, axis)
	_hinge.node_a = ".."
	_hinge.node_b = _vehicle.get_path()
	_hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	_hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, minf(0.0, open_angle))
	_hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, maxf(0.0, open_angle))
	_fragment.add_child(_hinge)

	const OPENING_SPEED := 5.5
	_fragment.swing(global_basis[hinge_axis] * signf(open_angle) * OPENING_SPEED)


func _apply_damage(strength: float) -> void:
	_damage += strength
	if _damage >= detach_threshold:
		_detach()


func _detach() -> void:
	_hinge.free()
	_hinge = null
	# Godot removes collision exceptions between the connected bodies
	# when freeing a joint, so we need to bring back our added exception for the vehicle.
	_fragment.add_collision_exception_with(_vehicle)
	_fragment.impacted.disconnect(_apply_damage)
	_fragment.detach()
	_fragment = null


func _on_destroyed() -> void:
	if not _fragment:
		super()
		return

	_fragment.set_burnt()
	_detach()


func _repair() -> void:
	super()
	if _fragment:
		_fragment.queue_free()
		_fragment = null
		_hinge = null # Freed with the fragment since it's a child.
