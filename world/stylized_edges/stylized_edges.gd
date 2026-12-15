@tool
class_name StylizedEdges
extends CompositorEffect
## Adds dark outlines and edge highlighting to meshes.

@export_group("Outlines")
@export_color_no_alpha var outline_color := Color("20172e")
@export_range(0.0, 1.0) var outline_strength := 0.95
## Minimum separation between surfaces in world units.
@export_range(0.01, 1.0, 0.01, "or_greater") var depth_threshold := 0.12

@export_group("Highlights")
@export_color_no_alpha var highlight_color := Color("fffaf0")
@export_range(0.0, 1.0) var highlight_strength := 0.35
## Minimum angle between adjoining faces.
@export_range(0.0, 180.0, 1.0, "degrees") var crease_angle := 70.0

var _rd := RenderingServer.get_rendering_device()
var _shader: RID
var _pipeline: RID


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	needs_normal_roughness = true
	access_resolved_color = true
	access_resolved_depth = true


func _validate_property(property: Dictionary) -> void:
	# Required by the shader.
	match property.name:
		"effect_callback_type", "needs_normal_roughness", "access_resolved_color", "access_resolved_depth":
			property.usage &= ~PROPERTY_USAGE_STORAGE
			property.usage |= PROPERTY_USAGE_READ_ONLY


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _shader.is_valid():
		_rd.free_rid(_shader) # Also frees the dependent pipeline and uniform sets.


func _render_callback(_callback_type: int, render_data: RenderData) -> void:
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers or not buffers.has_texture("forward_clustered", "normal_roughness"):
		return

	if not _shader.is_valid():
		const SHADER := preload("res://world/stylized_edges/stylized_edges.glsl")
		_shader = _rd.shader_create_from_spirv(SHADER.get_spirv(), "StylizedEdges")
		_pipeline = _rd.compute_pipeline_create(_shader)

	var size := buffers.get_internal_size()
	var scene := render_data.get_render_scene_data()
	for view in buffers.get_view_count():
		var parameters := _parameters(scene.get_view_projection(view).inverse())
		var normals := buffers.get_texture_slice(
			"forward_clustered",
			"normal_roughness",
			view,
			0,
			1,
			1,
		)
		var uniforms := UniformSetCacheRD.get_cache(
			_shader,
			0,
			[
				_uniform(0, RenderingDevice.UNIFORM_TYPE_IMAGE, buffers.get_color_layer(view)),
				_uniform(1, RenderingDevice.UNIFORM_TYPE_TEXTURE, buffers.get_depth_layer(view)),
				_uniform(2, RenderingDevice.UNIFORM_TYPE_TEXTURE, normals),
			],
		)
		var list := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(list, _pipeline)
		_rd.compute_list_bind_uniform_set(list, uniforms, 0)
		_rd.compute_list_set_push_constant(list, parameters, parameters.size())
		_rd.compute_list_dispatch(list, ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
		_rd.compute_list_end()


func _parameters(inverse: Projection) -> PackedByteArray:
	var outline := outline_color.srgb_to_linear()
	var highlight := highlight_color.srgb_to_linear()
	var data := PackedVector4Array([inverse.x, inverse.y, inverse.z, inverse.w])
	data.append(Vector4(outline.r, outline.g, outline.b, outline_strength))
	data.append(Vector4(highlight.r, highlight.g, highlight.b, highlight_strength))
	data.append(Vector4(depth_threshold, 1.0 - cos(deg_to_rad(crease_angle)), 0.0, 0.0))
	return data.to_byte_array()


static func _uniform(binding: int, type: RenderingDevice.UniformType, texture: RID) -> RDUniform:
	var uniform := RDUniform.new()
	uniform.binding = binding
	uniform.uniform_type = type
	uniform.add_id(texture)
	return uniform
