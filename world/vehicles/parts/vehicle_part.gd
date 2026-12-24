@tool
class_name VehiclePart
extends MeshInstance3D
## A vehicle mesh.
##
## Rotation and scale should be applied to the mesh before export.
## The deformation shader assumes that parts are only translated
## relative to the vehicle.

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
	set_instance_shader_parameter(
		"rest_origin_weight",
		Vector4(origin.x, origin.y, origin.z, deformation_weight),
	)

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

	# Godot limits us to 16 instance uniforms. Pack 2 dents per uniform
	# to leave enough room for glass cracking.
	var dents := vehicle.damage.dents
	set_instance_shader_parameter("front_corners", _pair(dents[0], dents[2]))
	set_instance_shader_parameter("rear_corners", _pair(dents[6], dents[4]))
	set_instance_shader_parameter("end_dents", _pair(dents[1], dents[5]))
	set_instance_shader_parameter("side_dents", _pair(dents[7], dents[3]))


static func _pair(a: Vector2, b: Vector2) -> Vector4:
	return Vector4(a.x, a.y, b.x, b.y)


func repair() -> void:
	set_instance_shader_parameter("front_corners", Vector4.ZERO)
	set_instance_shader_parameter("rear_corners", Vector4.ZERO)
	set_instance_shader_parameter("end_dents", Vector4.ZERO)
	set_instance_shader_parameter("side_dents", Vector4.ZERO)
