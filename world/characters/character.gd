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

## The vehicle currently being driven, or null when on foot.
var _vehicle: Vehicle

@onready var _animator: CharacterAnimator = $Animator
@onready var _collision: CollisionShape3D = $Collision
@onready var _vehicle_query: VehicleQuery = $VehicleQuery


func _ready() -> void:
	_update_model()


func _enter_vehicle() -> void:
	var vehicle := _vehicle_query.find_nearest_vehicle()
	if not vehicle:
		return
	assert(
		vehicle.get_parent() == get_parent(),
		"Exit returns the character to the vehicle's parent",
	)

	_vehicle = vehicle
	reparent(vehicle)
	if vehicle.driver_seat:
		global_transform = vehicle.driver_seat.global_transform

	set_physics_process(false)
	_collision.disabled = true
	if _model_instance:
		_model_instance.visible = false
	vehicle.set_driven(true)


func _exit_vehicle() -> void:
	var vehicle := _vehicle
	_vehicle = null
	vehicle.set_driven(false)

	reparent(vehicle.get_parent())
	global_position = vehicle.to_global(Vector3(1.6, 0.0, 0.0))
	global_position.y = 0.1
	global_rotation = Vector3.ZERO

	set_physics_process(true)
	_collision.disabled = false
	if _model_instance:
		_model_instance.visible = true

		# Face the vehicle's direction.
		var heading := vehicle.global_basis.z
		heading.y = 0.0
		if not heading.is_zero_approx():
			_model_instance.look_at(_model_instance.global_position + heading, Vector3.UP, true)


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

	var meshes := _model_instance.find_children("", "MeshInstance3D")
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
