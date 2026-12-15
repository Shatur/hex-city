@tool
extends DirectionalLight3D

## Horizontal direction toward the sun at noon.
##
## Measured from world +Z toward +X.
## Exclude +-90 because sunrise would be parallel to the shadow map's up vector.
@export_range(-89.0, 89.0, 0.01, "radians_as_degrees") var noon_azimuth := deg_to_rad(38.280965):
	set(value):
		noon_azimuth = value
		_update_orbit()

## Height of the sun above the horizon at noon.
##
## At 0 the sun is on the horizon, at 90 it's directly overhead.
@export_range(20.0, 90.0, 0.01, "radians_as_degrees") var noon_elevation := deg_to_rad(53.234322):
	set(value):
		noon_elevation = value
		_update_orbit()

## Position on the orbit.
##
## Sunrise at 0, noon at 90, sunset at 180.
@export_range(-90.0, 270.0, 0.01, "radians_as_degrees") var orbit_angle := deg_to_rad(90.0):
	set(value):
		orbit_angle = value
		_update_direction()

var _noon_direction: Vector3
var _sunrise_direction: Vector3
var _last_light_angle := NAN


func _validate_property(property: Dictionary) -> void:
	# The transform is computed from the orbit.
	match property.name:
		"position", "transform", "rotation", "quaternion", "basis", "scale":
			property.usage &= ~PROPERTY_USAGE_STORAGE
			property.usage |= PROPERTY_USAGE_READ_ONLY


func _ready() -> void:
	_update_orbit()


func _update_orbit() -> void:
	var orbit := Basis.from_euler(Vector3(-noon_elevation, noon_azimuth, 0.0))
	_noon_direction = orbit.z
	_sunrise_direction = orbit.x
	_last_light_angle = NAN
	_update_direction()


func _update_direction() -> void:
	if not is_node_ready():
		return

	# Repeat the arc for moonlight and step the direction to reduce shadow shimmer.
	const ROTATION_STEP := deg_to_rad(0.5)
	var light_angle := snappedf(fposmod(orbit_angle, PI), ROTATION_STEP)
	if light_angle == _last_light_angle:
		return

	_last_light_angle = light_angle
	var to_light := _sunrise_direction * cos(light_angle) + _noon_direction * sin(light_angle)

	# Rotate the shadow map. Normally, a diagonal shadow edge gets converted
	# into a staircase twice: first by the shadow map, then by the game camera.
	# By aligning the shadow map with world Z, edges along that axis become
	# vertical in its pixel grid. This produces an even staircase pattern.
	# This doesn't change the sunlight direction.
	global_basis = Basis.looking_at(-to_light, Vector3.BACK)
