@tool
class_name VehiclePart
extends MeshInstance3D
## A vehicle mesh.


func apply_paint(color: Color) -> void:
	# Instance shader parameters bypass _validate_property().
	# Set the tint directly on the rendering server to avoid serializing it.
	RenderingServer.instance_geometry_set_shader_parameter(get_instance(), "tint", color)


## Updates the deformation shader from the vehicle's accumulated dents.
##
## Both impact vectors are vehicle-local. The velocity change is in m/s
## above the impact threshold.
func apply_impact(_vehicle: Vehicle, _hit: Vector3, _velocity_change: Vector3) -> void:
	pass


func repair() -> void:
	pass
