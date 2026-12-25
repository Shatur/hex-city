@tool
class_name VehiclePart
extends MeshInstance3D
## A vehicle mesh.
##
## Rotation and scale should be applied to the mesh before export.
## The deformation shader assumes that parts are only translated
## relative to the vehicle.

## Shader parameter names in the same order as [constant VehicleDamage.ANCHORS].
const DENT_PARAMS: Array[StringName] = [
	"front_left_dent",
	"front_dent",
	"front_right_dent",
	"right_dent",
	"rear_right_dent",
	"rear_dent",
	"rear_left_dent",
	"left_dent",
]

## How much this part deforms in response to damage.
##
## Zero keeps it rigid.
@export_range(0.0, 1.0, 0.01) var deformation_weight := 1.0

var _vehicle: Vehicle


func _enter_tree() -> void:
	material_override = _get_material()
	_vehicle = _find_vehicle()
	if not _vehicle:
		return

	_vehicle.paint_changed.connect(_apply_paint)
	_apply_paint(_vehicle.paint)

	if not Engine.is_editor_hint():
		_vehicle.impacted.connect(_apply_impact)
		_vehicle.repaired.connect(_repair)
		_vehicle.ready.connect(_setup_deformation)
		if _vehicle.is_node_ready():
			_setup_deformation()


func _exit_tree() -> void:
	if not _vehicle:
		return

	_vehicle.paint_changed.disconnect(_apply_paint)
	if not Engine.is_editor_hint():
		_vehicle.impacted.disconnect(_apply_impact)
		_vehicle.repaired.disconnect(_repair)
		_vehicle.ready.disconnect(_setup_deformation)

	_vehicle = null


func _find_vehicle() -> Vehicle:
	var ancestor := get_parent()
	while ancestor:
		if ancestor is Vehicle:
			return ancestor
		ancestor = ancestor.get_parent()

	return null


func _get_material() -> Material:
	return preload("res://world/vehicles/parts/part.tres")


func _validate_property(property: Dictionary) -> void:
	if property.name == "material_override":
		property.usage |= PROPERTY_USAGE_READ_ONLY
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _setup_deformation() -> void:
	var damage := _vehicle.damage
	if deformation_weight == 0.0 or not damage.bounds.has_volume():
		set_instance_shader_parameter("hull_size", null)
		return

	# Godot's visibility checks don't account for vertex shader displacement.
	extra_cull_margin = maxf(extra_cull_margin, VehicleDamage.MAX_DENT)

	# Store the initial position relative to the vehicle so dents stay attached
	# to moving parts, including those nested under a door.
	var origin := _vehicle.to_local(global_position)
	set_instance_shader_parameter("rest_origin", origin)

	set_instance_shader_parameter("hull_center", damage.bounds.get_center())
	set_instance_shader_parameter("hull_size", damage.bounds.size)

	var front := damage.front_arch
	var rear := damage.rear_arch
	set_instance_shader_parameter("front_arch", Vector2(front.z, front.radius))
	set_instance_shader_parameter("rear_arch", Vector2(rear.z, rear.radius))
	_update_deformation()


func _apply_paint(color: Color) -> void:
	# Instance shader parameters bypass _validate_property().
	# Set the tint directly on the rendering server to avoid serializing it.
	RenderingServer.instance_geometry_set_shader_parameter(get_instance(), "tint", color)


func _apply_impact(_hit: Vector3, _velocity_change: Vector3) -> void:
	if is_visible_in_tree() and deformation_weight != 0.0:
		_update_deformation()


func _update_deformation() -> void:
	var dents := _vehicle.damage.dents
	for i in dents.size():
		set_instance_shader_parameter(DENT_PARAMS[i], dents[i] * deformation_weight)


func _repair() -> void:
	for param in DENT_PARAMS:
		set_instance_shader_parameter(param, null)
