@tool
extends Character

const SPEED = 5.0
const JUMP_VELOCITY = 4.5

## Camera rig that follows the player.
##
## Both nodes must be ready before assignment.
var camera_rig: Node3D:
	set(value):
		camera_rig = value
		_camera_remote.remote_path = value.get_path()
		set_physics_process(true)

@onready var _camera_remote: RemoteTransform3D = $CameraRemote


func _ready() -> void:
	super._ready()
	set_physics_process(false)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return

	if event.is_action_pressed("use_vehicle"):
		if _vehicle:
			_exit_vehicle()
		else:
			_enter_vehicle()
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var direction := _movement_dir()
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED

	move_and_slide()
	_update_animation()


func _movement_dir() -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var direction := camera_rig.global_basis * Vector3(input.x, 0, input.y)
	direction.y = 0.0
	return direction.normalized()
