@tool
class_name WheelPart
extends VehiclePart
## A wheel mesh mounted under a [VehicleWheel3D].

# Original values needed for repair.
var _suspension_max_force: float
var _wheel_friction_slip: float


func _init() -> void:
	deformation_weight = 0.0


func _validate_property(property: Dictionary) -> void:
	super(property)
	if property.name == "deformation_weight":
		property.usage |= PROPERTY_USAGE_READ_ONLY
		property.usage &= ~PROPERTY_USAGE_STORAGE


func _get_configuration_warnings() -> PackedStringArray:
	if get_parent() is not VehicleWheel3D:
		return ["The wheel must be a direct child of a VehicleWheel3D to work as a wheel."]

	return []


func _ready() -> void:
	super()

	# Godot uses the wheel's initial position as the suspension attachment point
	# and rotates the entire node during simulation. Center the mesh to prevent
	# wobbling, keeping its original offset only for model previews.
	if not Engine.is_editor_hint():
		position = Vector3.ZERO


func _on_destroyed() -> void:
	super()

	var parent := get_parent() as VehicleWheel3D
	if not parent:
		return

	const DETACH_CHANCE := 0.5
	if randf() >= DETACH_CHANCE:
		return

	_suspension_max_force = parent.suspension_max_force
	_wheel_friction_slip = parent.wheel_friction_slip

	# Simulate a missing wheel.
	parent.suspension_max_force = 0.0
	parent.wheel_friction_slip = 0.0

	const EXTRA_SPIN := 10.0
	var fragment := _replace_with_fragment()
	var rads_per_sec := parent.get_rpm() * TAU / 60.0
	fragment.angular_velocity += parent.global_basis.x * (rads_per_sec + EXTRA_SPIN)
	fragment.detach()


func _repair() -> void:
	super()

	var parent := get_parent() as VehicleWheel3D
	if parent and parent.suspension_max_force == 0.0 and parent.wheel_friction_slip == 0.0:
		# The wheel was detached.
		parent.suspension_max_force = _suspension_max_force
		parent.wheel_friction_slip = _wheel_friction_slip
		show()
