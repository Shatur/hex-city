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


func _ready() -> void:
	material_override = preload("res://world/vehicles/parts/part.tres")


func _validate_property(property: Dictionary) -> void:
	if property.name == "material_override":
		property.usage |= PROPERTY_USAGE_READ_ONLY
		property.usage &= ~PROPERTY_USAGE_STORAGE


func setup(vehicle: Vehicle) -> void:
	if deformation_weight == 0.0:
		return

	# Godot's visibility checks don't account for vertex shader displacement.
	extra_cull_margin = maxf(extra_cull_margin, VehicleDamage.MAX_DENT)

	# Store the initial position relative to the vehicle so dents stay attached
	# to moving parts, including those nested under a door.
	var origin := vehicle.to_local(global_position)
	set_instance_shader_parameter("rest_origin", origin)

	var damage := vehicle.damage
	set_instance_shader_parameter("hull_center", damage.bounds.get_center())
	set_instance_shader_parameter("hull_size", damage.bounds.size)

	var front := damage.front_arch
	var rear := damage.rear_arch
	set_instance_shader_parameter("front_arch", Vector2(front.z, front.radius))
	set_instance_shader_parameter("rear_arch", Vector2(rear.z, rear.radius))


func apply_paint(color: Color) -> void:
	# Instance shader parameters bypass _validate_property().
	# Set the tint directly on the rendering server to avoid serializing it.
	RenderingServer.instance_geometry_set_shader_parameter(get_instance(), "tint", color)


## Updates the deformation shader from the vehicle's accumulated dents.
##
## Both impact vectors are vehicle-local. The velocity change is in m/s
## above the impact threshold.
func apply_impact(vehicle: Vehicle, _hit: Vector3, _velocity_change: Vector3) -> void:
	if deformation_weight == 0.0:
		return

	var dents := vehicle.damage.dents
	for i in dents.size():
		set_instance_shader_parameter(DENT_PARAMS[i], dents[i] * deformation_weight)


func repair() -> void:
	for param in DENT_PARAMS:
		set_instance_shader_parameter(param, null)
