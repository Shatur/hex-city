@tool
class_name VehicleDetachable
extends VehiclePart
## A part that can break off.

## Accumulated velocity change needed to detach this part.
@export_range(0.1, 30.0, 0.1, "or_greater", "suffix:m/s") var detach_threshold := 10.0

var _damage: float


func _apply_impact(hit: Vector3, velocity_change: Vector3) -> void:
	super(hit, velocity_change)
	if not is_visible_in_tree():
		return

	_damage += _get_impact_damage(hit, velocity_change)
	if _damage >= detach_threshold:
		_replace_with_fragment().detach()


func _on_destroyed() -> void:
	if not is_visible_in_tree():
		return

	super()
	_replace_with_fragment().detach()


func _get_impact_damage(hit: Vector3, velocity_change: Vector3) -> float:
	# A hit at either end of a wide bumper should count as a direct hit.
	var local_hit := to_local(_vehicle.to_global(hit))
	var bounds := get_aabb()
	var closest := local_hit.clamp(bounds.position, bounds.end)
	var distance := local_hit.distance_to(closest)
	var falloff := 1.0 - smoothstep(0.15, 0.85, distance)
	return velocity_change.length() * falloff


func _replace_with_fragment() -> VehicleFragment:
	var fragment := VehicleFragment.new(self, _vehicle)
	_vehicle.add_child(fragment)
	hide()
	return fragment


func _repair() -> void:
	super()
	_damage = 0.0
	show()
