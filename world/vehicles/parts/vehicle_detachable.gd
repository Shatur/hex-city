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

	# A hit at either end of a wide bumper should count as a direct hit.
	var local_hit := to_local(_vehicle.to_global(hit))
	var bounds := get_aabb()
	var closest := local_hit.clamp(bounds.position, bounds.end)
	var distance := local_hit.distance_to(closest)
	var falloff := 1.0 - smoothstep(0.15, 0.85, distance)
	_damage += velocity_change.length() * falloff
	if _damage >= detach_threshold:
		# Let descendants deform or shatter before debris copies the visible meshes.
		_detach.call_deferred()


func _detach() -> void:
	if not _vehicle or not is_visible_in_tree() or _damage < detach_threshold:
		return

	_vehicle.get_parent().add_child(VehicleDebris.new(self, _vehicle))
	hide()


func _repair() -> void:
	super()
	_damage = 0.0
	show()
