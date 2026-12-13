@tool
class_name Character
extends CharacterBody3D

@export var model: PackedScene:
	set(value):
		model = value
		if is_node_ready():
			_update_model()

@export var skin: Texture2D:
	set(value):
		skin = value
		_material.albedo_texture = skin

var _model_instance: Node3D
var _material := StandardMaterial3D.new()

@onready var _animator: CharacterAnimator = $Animator


func _ready() -> void:
	_update_model()


func _update_model() -> void:
	if _model_instance:
		_animator.stop(true)
		_animator.root_node = ".."
		remove_child(_model_instance)
		_model_instance.queue_free()
		_model_instance = null

	if not model or not model.can_instantiate():
		return

	_model_instance = model.instantiate() as Node3D
	if not _model_instance:
		_model_instance.free()
		_model_instance = null
		Log.warn("unable to instanticate %s", model)
		return

	var meshes := _model_instance.find_children("*", "MeshInstance3D")
	if not meshes.is_empty():
		var mesh := meshes[0] as MeshInstance3D
		mesh.material_override = _material

	add_child(_model_instance, false, INTERNAL_MODE_BACK)

	_animator.root_node = _animator.get_path_to(_model_instance)
	_animator.current_animation = CharacterAnimator.IDLE


func _update_animation() -> void:
	if not _model_instance:
		return

	var movement := get_real_velocity().slide(Vector3.UP)
	var moving := not movement.is_zero_approx()
	if moving:
		_model_instance.look_at(_model_instance.global_position + movement, Vector3.UP, true)

	if not is_on_floor():
		_animator.current_animation = CharacterAnimator.JUMP
	elif moving:
		_animator.current_animation = CharacterAnimator.RUN
	else:
		_animator.current_animation = CharacterAnimator.IDLE
