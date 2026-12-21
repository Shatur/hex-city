@tool
class_name VehiclePart
extends MeshInstance3D
## A vehicle mesh.


func apply_paint(color: Color) -> void:
	# Instance shader parameters bypass _validate_property().
	# Set the tint directly on the rendering server to avoid serializing it.
	RenderingServer.instance_geometry_set_shader_parameter(get_instance(), "tint", color)
